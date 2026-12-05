import 'dart:async';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:frontend/core/widgets/confirmation_dialog.dart';
import 'package:frontend/features/map/presentation/author_relation.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:frontend/features/posts/domain/entities/drawing.dart';
import 'package:frontend/features/posts/domain/entities/post.dart';
import 'package:frontend/features/posts/presentation/drawing_view_node.dart';
import 'package:frontend/features/posts/presentation/post_creation_flow.dart';
import 'package:graphview/GraphView.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

/// class for displaying a post and its child drawings in a tree (using GraphView).
/// stateful so that it can properly update existing nodes (to make them move over when a new drawing appears)
class PostViewTree extends StatefulWidget {
  const PostViewTree(this._postCreationFlow, {super.key});

  /// class containing control flow methods for post (and drawing) creation.
  final PostCreationFlow _postCreationFlow;

  @override
  State<PostViewTree> createState() => _PostViewTreeState();
}

class _PostViewTreeState extends State<PostViewTree> {
  /// GraphView nodes
  final _nodes = <int, Node>{};

  /// ID of currently viewed post
  int? _nodesPostId;

  /// relations version of currently built tree
  int? _nodesRelationsVersion;

  /// aspect ratio of image on post.
  Future<double>? _aspectRatio;

  final _graphController = GraphViewController();

  Node _node(int drawingId) =>
      _nodes.putIfAbsent(drawingId, () => Node.Id(drawingId));

  @override
  Widget build(BuildContext context) {
    return Selector<MapModel, (Post?, List<Drawing>?, int)>(
      selector: (_, map) =>
          (map.postToView, map.drawingsOnPostToView, map.relationsVersion),
      builder: (context, data, _) {
        final (post, drawings, relationsVersion) = data;
        if (post == null) return const SizedBox.shrink();
        if (_nodesPostId != post.id ||
            _nodesRelationsVersion != relationsVersion) {
          _nodesPostId = post.id;
          _nodesRelationsVersion = relationsVersion;
          _nodes.clear();
          _aspectRatio = _imageAspectRatio(post.imageUrl);
        }
        final map = context.read<MapModel>();

        /// pin offset with coordinates converted for initial zoom animation
        final pinOffset = map.mapController.camera.latLngToScreenOffset(
          LatLng(post.latitude, post.longitude),
        );

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) map.clearPostToView();
          },
          child: FutureBuilder<double>(
            future: _aspectRatio,
            builder: (context, aspectRatio) => aspectRatio.hasData
                // grow animation.
                // overlaps built-in animation but it looks good enough.
                ? TweenAnimationBuilder<double>(
                    key: ValueKey(post.id),
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOut,
                    builder: (_, progress, tree) => ColoredBox(
                      color: Colors.black87.withValues(
                        alpha: Colors.black87.a * progress,
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Transform.scale(
                              scale: progress,
                              alignment: Alignment.topLeft,
                              origin: pinOffset,
                              child: tree,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: SafeArea(
                              child: IconButton(
                                tooltip: 'Close',
                                onPressed: map.clearPostToView,
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    child: _buildTree(
                      context,
                      map,
                      post,
                      drawings ?? const [],
                      aspectRatio.data!,
                    ),
                  )
                : const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildTree(
    BuildContext context,
    MapModel map,
    Post post,
    List<Drawing> drawings,
    double aspectRatio,
  ) {
    final children = <int, List<Drawing>>{};
    for (final drawing in drawings) {
      if (drawing.id == null) continue;
      children.putIfAbsent(drawing.parent_id, () => []).add(drawing);
    }
    for (final siblings in children.values) {
      siblings.sort(_byAge);
    }

    final roots = children[-1];
    if (roots == null || roots.isEmpty) {
      return const Center(
        child: Icon(Icons.broken_image, color: Colors.white, size: 48),
      );
    }
    final root = roots.first;

    final graph = Graph()..isTree = true;
    final nodeDrawings = <int, Drawing>{};
    final nodeLayers = <int, List<ImageProvider>>{};

    // layers by blocked/disabled users are skipped, both on their own node and on all descendants.
    void addSubtree(Drawing drawing, List<ImageProvider> parentLayers) {
      final imageUrl = drawing.imageUrl;
      nodeDrawings[drawing.id!] = drawing;
      nodeLayers[drawing.id!] = [
        ...parentLayers,
        if (imageUrl != null &&
            drawing.active &&
            map.hiddenReasonOf(drawing.username) == null)
          CachedNetworkImageProvider(imageUrl),
      ];
      for (final child in (children[drawing.id!] ?? const []).reversed) {
        graph.addEdge(_node(drawing.id!), _node(child.id!));
        addSubtree(child, nodeLayers[drawing.id!]!);
      }
    }

    final postImageUrl = post.imageUrl;
    graph.addNode(_node(root.id!));
    addSubtree(root, [
      if (postImageUrl != null && map.hiddenReasonOf(post.username) == null)
        CachedNetworkImageProvider(postImageUrl),
    ]);

    final configuration = BuchheimWalkerConfiguration()
      ..orientation = BuchheimWalkerConfiguration.ORIENTATION_LEFT_RIGHT
      ..siblingSeparation = 40
      ..levelSeparation = 80
      ..subtreeSeparation = 40;

    return GraphView.builder(
      key: ValueKey((post.id, map.relationsVersion)),
      graph: graph,
      controller: _graphController,
      animated: false,
      panAnimationDuration: const Duration(milliseconds: 0),
      algorithm: BuchheimWalkerAlgorithm(
        configuration,
        TreeEdgeRenderer(configuration),
      ),
      paint: Paint()
        ..color = Colors.grey
        ..strokeWidth = 10
        ..style = PaintingStyle.stroke,
      autoZoomToFit: true,
      builder: (node) {
        final id = node.key!.value as int;
        final drawing = nodeDrawings[id]!;
        final layers = nodeLayers[id]!;
        final relation = map.authorRelationOf(drawing.username);
        final isOwn = relation == AuthorRelation.self;
        final hiddenReason = map.hiddenReasonOf(drawing.username);
        return DrawingViewNode(
          drawing: drawing,
          layers: layers,
          aspectRatio: aspectRatio,
          authorRelation: relation,
          hiddenReason: hiddenReason,
          // no drawing on top of content the user can't see.
          onDraw: drawing.active && hiddenReason == null
              ? () async {
                  if (await widget._postCreationFlow.drawOn(
                    context,
                    drawing,
                    layers,
                  )) {
                    map.requestPostView(post);
                  }
                }
              : null,
          onImageTap: () => _fitToScreen(node),
          onDelete: isOwn && drawing.active
              ? () => _delete(map, drawing)
              : null,
        );
      },
    );
  }

  Future<void> _delete(MapModel map, Drawing drawing) async {
    final confirmed = await ConfirmationDialog.show(
      context: context,
      title: 'Delete drawing',
      content: drawing.parent_id == -1
          ? 'This will delete the whole post.'
          : 'This drawing will be deleted.',
      confirmText: 'Delete',
      isDestructive: true,
    );
    if (!confirmed) return;
    try {
      await map.deleteDrawing(drawing);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to delete: $error')));
      }
    }
  }

  // zoom in on a node (kinda-fullscreen)
  void _fitToScreen(Node node) {
    final screen = MediaQuery.sizeOf(context);
    final scale =
        0.95 * min(screen.width / node.width, screen.height / node.height);
    final offset =
        screen.center(Offset.zero) - (node.position & node.size).center * scale;
    _graphController.animateToMatrix(
      Matrix4.diagonal3Values(scale, scale, 1)
        ..setTranslationRaw(offset.dx, offset.dy, 0),
    );
  }

  static Future<double> _imageAspectRatio(String? url) {
    if (url == null) return Future.value(1);
    final completer = Completer<double>();
    final stream = CachedNetworkImageProvider(url)
        .resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!completer.isCompleted) {
          completer.complete(info.image.width / info.image.height);
        }
        info.dispose();
        stream.removeListener(listener);
      },
      onError: (error, _) {
        debugPrint('Failed to load post background $url: $error');
        if (!completer.isCompleted) completer.complete(1);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    return completer.future;
  }

  static int _byAge(Drawing a, Drawing b) {
    final aPostedAt = a.postedAt;
    final bPostedAt = b.postedAt;
    if (aPostedAt != null && bPostedAt != null) {
      return aPostedAt.compareTo(bPostedAt);
    }
    return a.id!.compareTo(b.id!);
  }
}
