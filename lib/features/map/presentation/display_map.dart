import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:frontend/features/map/presentation/author_relation.dart';
import 'package:frontend/features/map/presentation/hidden_reason.dart';
import 'package:frontend/features/map/presentation/post_pin.dart';
import 'package:frontend/features/map/presentation/state/camera_animator.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:frontend/features/posts/domain/entities/post.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

class DisplayMap extends StatefulWidget {
  const DisplayMap({super.key});

  @override
  State<DisplayMap> createState() => _DisplayMapState();
}

class _DisplayMapState extends State<DisplayMap> with TickerProviderStateMixin {
  late final AnimationController _expandController;
  late final AnimationController _fadeController;
  late final Animation<double> _expandAnimation;
  late final Animation<double> _fadeAnimation;

  MapModel? _mapModel;
  bool _wasFetching = false;
  Offset? _lastFocalPoint;
  double _lastScale = 1.0;
  int _lastPointerCount = 0;

  @override
  void initState() {
    super.initState();

    _mapModel = Provider.of<MapModel>(context, listen: false);
    _mapModel?.cameraAnimator.attach(this);

    _expandController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _expandAnimation = CurvedAnimation(
      parent: _expandController,
      curve: Curves.easeOutCubic,
    );

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _mapModel?.cameraAnimator.detach();
    _mapModel = null;
    _expandController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Marker createMarkerFromData(LatLng location, IconData icon, Color color) {
    return Marker(
      point: location,
      width: 80,
      height: 80,
      child: IgnorePointer(
        child: Icon(icon, color: color, size: 24, semanticLabel: 'Marker'),
      ),
    );
  }

  // Creates only post markers, without the user's location.
  List<Marker> buildMarkers(
    List<Post> posts,
    ValueChanged<Post> onViewPost,
    bool Function(Post) isPostRead,
    bool Function(Post) isPostSelected,
    AuthorRelation Function(String) authorRelationOf,
    HiddenReason? Function(String) hiddenReasonOf,
  ) {
    final markers = <Marker>[];

    for (final post in posts) {
      final isSelected = isPostSelected(post);

      markers.add(
        Marker(
          key: ValueKey<Post>(post),
          point: LatLng(post.latitude, post.longitude),
          width: 80,
          height: 80,
          child: PostPin(
            post: post,
            onViewPost: onViewPost,
            authorRelation: authorRelationOf(post.username),
            isSelected: isSelected,
            isDimmed: isPostRead(post),
            hideAvatar: hiddenReasonOf(post.username) != null,
          ),
        ),
      );
    }

    return markers;
  }

  // Keep the new zoom restriction from dev.
  double _calculateMinZoom(LatLng focusLocation, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return 18.0;
    }

    final latRad = focusLocation.latitude * (math.pi / 180.0);
    final latCos = math.cos(latRad);
    final validLatCos = latCos > 0.01 ? latCos : 1.0;

    const earthCircumference = 40075016.686;

    final metersPerPixelAtZoom0 = (earthCircumference * validLatCos) / 256.0;

    final screenRadiusPx = math.min(size.width, size.height) / 2.0;

    final scale =
        (screenRadiusPx * metersPerPixelAtZoom0) / MapModel.postSearchRadius;

    return math.log(scale) / math.ln2;
  }

  @override
  Widget build(BuildContext context) {
    final mapModel = Provider.of<MapModel>(context, listen: false);
    final size = MediaQuery.sizeOf(context);

    return Consumer<MapModel>(
      builder: (context, map, child) {
        final focusLocation = map.currentFocusLocation;
        final minZoom = _calculateMinZoom(focusLocation, size);

        // Keep the fetching animation from dev.
        if (map.isFetchingPosts != _wasFetching) {
          _wasFetching = map.isFetchingPosts;

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;

            if (_wasFetching) {
              _expandController.forward(from: 0.0);
              _fadeController.forward(from: 0.0);
            } else {
              _expandController.forward();
              _fadeController.reverse();
            }
          });
        }

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onScaleStart: (details) {
            _lastFocalPoint = details.focalPoint;
            _lastScale = 1.0;
            _lastPointerCount = details.pointerCount;
          },
          onScaleUpdate: (details) {
            if (_lastPointerCount != details.pointerCount) {
              _lastPointerCount = details.pointerCount;
              _lastFocalPoint = details.focalPoint;
              _lastScale = details.scale;
              return;
            }

            final controller = mapModel.cameraAnimator.mapController;

            if (_lastFocalPoint != null) {
              final center = Offset(size.width / 2, size.height / 2);
              final prevAngle = math.atan2(
                _lastFocalPoint!.dy - center.dy,
                _lastFocalPoint!.dx - center.dx,
              );
              final currentAngle = math.atan2(
                details.focalPoint.dy - center.dy,
                details.focalPoint.dx - center.dx,
              );
              var deltaAngle = currentAngle - prevAngle;
              if (deltaAngle > math.pi) deltaAngle -= 2 * math.pi;
              if (deltaAngle < -math.pi) deltaAngle += 2 * math.pi;

              final deltaDegrees = deltaAngle * (180.0 / math.pi);
              if (deltaDegrees != 0) {
                controller.rotate(controller.camera.rotation + deltaDegrees);
              }
            }

            if (details.pointerCount >= 2 &&
                _lastScale > 0 &&
                details.scale > 0) {
              final scaleDelta = details.scale / _lastScale;
              if (scaleDelta != 1.0) {
                final zoomDelta = math.log(scaleDelta) / math.ln2;
                final newZoom = math.max(
                  minZoom,
                  controller.camera.zoom + zoomDelta,
                );
                controller.move(focusLocation, newZoom);
              }
            }

            _lastFocalPoint = details.focalPoint;
            _lastScale = details.scale;
          },
          onScaleEnd: (_) {
            _lastFocalPoint = null;
            _lastScale = 1.0;
            _lastPointerCount = 0;
          },
          child: FlutterMap(
            mapController: mapModel.cameraAnimator.mapController,
            options: MapOptions(
              minZoom: minZoom,
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture) {
                  final latDiff =
                      (camera.center.latitude - focusLocation.latitude).abs();
                  final lngDiff =
                      (camera.center.longitude - focusLocation.longitude).abs();
                  if (latDiff > 1e-6 || lngDiff > 1e-6) {
                    mapModel.cameraAnimator.mapController.move(
                      focusLocation,
                      camera.zoom,
                    );
                  }
                }
              },
              interactionOptions: const InteractionOptions(
                flags:
                    InteractiveFlag.all &
                    ~InteractiveFlag.drag &
                    ~InteractiveFlag.pinchMove,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'digital-graffiti',
              ),

              // Keep the search-radius animation from dev.
              AnimatedBuilder(
                animation: Listenable.merge([_expandAnimation, _fadeAnimation]),
                builder: (context, _) {
                  final fadeValue = _fadeAnimation.value;
                  final expandValue = _expandAnimation.value;

                  if (fadeValue <= 0.0 && !map.isFetchingPosts) {
                    return const SizedBox.shrink();
                  }

                  return CircleLayer(
                    circles: [
                      CircleMarker(
                        point: map.userLocation,
                        radius: MapModel.postSearchRadius * expandValue,
                        useRadiusInMeter: true,
                        color: Colors.blue.withValues(alpha: 0.15 * fadeValue),
                        borderColor: Colors.blue.withValues(
                          alpha: 0.5 * fadeValue,
                        ),
                        borderStrokeWidth: 2 * fadeValue,
                      ),
                    ],
                  );
                },
              ),

              // SCRUM-80: Cluster nearby post markers.
              MarkerClusterLayerWidget(
                options: MarkerClusterLayerOptions(
                  markers: buildMarkers(
                    map.visiblePosts,
                    map.requestPostView,
                    map.isPostRead,
                    map.isPostSelected,
                    map.authorRelationOf,
                    map.hiddenReasonOf,
                  ),
                  maxClusterRadius: 60,
                  size: const Size(48, 48),
                  padding: const EdgeInsets.all(50),
                  maxZoom: 18,
                  rotate: true,
                  zoomToBoundsOnClick: false,
                  spiderfyCluster: false,

                  // SCRUM-109: Show the posts in a cluster.
                  onClusterTap: (cluster) {
                    final clusterPosts = cluster.mapMarkers
                        .map((marker) => marker.key)
                        .whereType<ValueKey<Post>>()
                        .map((key) => key.value)
                        .toList();

                    if (clusterPosts.isEmpty) return;

                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (sheetContext) {
                        return SafeArea(
                          child: SizedBox(
                            height:
                                MediaQuery.sizeOf(sheetContext).height * 0.6,
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(
                                    '${clusterPosts.length} posts nearby',
                                    style: Theme.of(sheetContext)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                ),
                                Expanded(
                                  child: ListView.builder(
                                    itemCount: clusterPosts.length,
                                    itemBuilder: (context, index) {
                                      final post = clusterPosts[index];

                                      return ListTile(
                                        leading: const Icon(
                                          Icons.article_outlined,
                                        ),
                                        title: Text('Post #${post.id}'),
                                        subtitle: Text('By ${post.username}'),
                                        onTap: () {
                                          Navigator.of(sheetContext).pop();
                                          map.requestPostView(post);
                                        },
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },

                  builder: (context, clusteredMarkers) {
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.deepPurple,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${clusteredMarkers.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    );
                  },
                ),
              ),

              // The user's location is NOT clustered.
              if (!map.isFirstLocation)
                TweenAnimationBuilder<LatLng>(
                  tween: LatLngTween(
                    begin: map.userLocation,
                    end: map.userLocation,
                  ),
                  duration: CameraAnimator.followDuration,
                  builder: (context, location, _) => MarkerLayer(
                    markers: [
                      createMarkerFromData(
                        location,
                        Icons.man,
                        AuthorRelation.self.color,
                      ),
                    ],
                    rotate: true,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
