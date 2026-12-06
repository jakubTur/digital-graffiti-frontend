import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:frontend/features/map/presentation/post_pin.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:frontend/features/posts/domain/entities/post.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:frontend/features/map/presentation/post_selection.dart';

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

  bool _wasFetching = false;

  @override
  void initState() {
    super.initState();

    final mapModel = Provider.of<MapModel>(context, listen: false);
    mapModel.vsync = this;
    mapModel.startUserLocationUpdates();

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
    _expandController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Marker createMarkerFromData(LatLng location, IconData icon, Color color) {
    return Marker(
      point: location,
      width: 80,
      height: 80,
      child: Icon(icon, color: color, size: 24, semanticLabel: 'Marker'),
    );
  }

  // Creates only post markers, without the user's location.
  List<Marker> buildMarkers(
    List<Post> posts,
    ValueChanged<Post> onViewPost,
    bool Function(Post) isPostRead,
    bool Function(Post) isPostSelected,
  ) {
    final markers = <Marker>[];

    for (final post in posts) {
      final isSelected = isPostSelected(post);
      final isRead = isPostRead(post);
      final pin = PostPin(
        post: post,
        onViewPost: onViewPost,
        isSelected: isSelected,
      );

      markers.add(
        Marker(
          key: ValueKey<Post>(post),
          point: LatLng(post.latitude, post.longitude),
          width: 80,
          height: 80,
          child: (isRead && !isSelected)
              ? Opacity(
                  opacity: 0.5,
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.matrix([
                      0.2126,
                      0.7152,
                      0.0722,
                      0,
                      0,
                      0.2126,
                      0.7152,
                      0.0722,
                      0,
                      0,
                      0.2126,
                      0.7152,
                      0.0722,
                      0,
                      0,
                      0,
                      0,
                      0,
                      1,
                      0,
                    ]),
                    child: pin,
                  ),
                )
              : pin,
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
          onScaleUpdate: (details) {
            if (details.pointerCount == 1) {
              final delta = details.focalPointDelta.dx;

              if (delta != 0) {
                final controller = mapModel.mapController;

                controller.rotate(controller.camera.rotation - delta * 0.5);
              }
            }
          },
          child: FlutterMap(
            mapController: mapModel.mapController,
                options: MapOptions(
                  minZoom: minZoom,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all &
                        ~InteractiveFlag.drag &
                        ~InteractiveFlag.pinchMove,
                  ),
                  onPositionChanged: (camera, hasGesture) {
                    final target = map.currentFocusLocation;

                    if (camera.center.latitude != target.latitude ||
                        camera.center.longitude != target.longitude) {
                      mapModel.mapController.moveAndRotate(
                        target,
                        camera.zoom,
                        camera.rotation,
                      );
                    }
                  },
                ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'digital-graffiti',
              ),

              if (map.walkingRoute.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: map.walkingRoute,
                      color: Colors.blueAccent,
                      strokeWidth: 6,
                    ),
                  ],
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
                                                onTap: () async {
                                                  Navigator.of(sheetContext).pop();

                                                  await handlePostSelection(
                                                    context,
                                                    map,
                                                    post,
                                                    map.requestPostView,
                                                  );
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
              MarkerLayer(
                markers: [
                  createMarkerFromData(
                    map.userLocation,
                    Icons.man,
                    Colors.blue,
                  ),
                ],
                rotate: true,
              ),
            ],
          ),
        );
      },
    );
  }
}
