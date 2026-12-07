import 'package:flutter/material.dart';
import 'package:frontend/features/map/presentation/author_relation.dart';
import 'package:frontend/features/map/presentation/hidden_reason.dart';
import 'package:frontend/features/posts/domain/entities/drawing.dart';
import 'package:go_router/go_router.dart';

/// node that displays a drawing, all of its ancestors, and the post background in order from front to back.
/// used in the post tree.
class DrawingViewNode extends StatelessWidget {
  const DrawingViewNode({
    super.key,
    required this.drawing,
    required this.layers,
    required this.aspectRatio,
    required this.authorRelation,
    this.hiddenReason,
    this.onDraw,
    required this.onImageTap,
    this.onDelete,
  });

  /// the currently previewed drawing object. get parents or post recursively.
  final Drawing drawing;

  /// images to render. from front to back: own drawing image, parent drawing images, post background.
  final List<ImageProvider> layers;

  /// aspect ratio. loaded from constructor so that this remains stateless.
  final double aspectRatio;

  /// decides the border color, so the user can tell own, friends' and others' drawings apart.
  final AuthorRelation authorRelation;

  /// if set, the author is blocked/disabled: a placeholder is shown instead of the canvas.
  final HiddenReason? hiddenReason;

  /// callback for the draw (comment) button.
  final VoidCallback? onDraw;

  /// callback for when image is tapped (fullscreen)
  final VoidCallback onImageTap;

  final VoidCallback? onDelete;

  /// width size of node to display. combine with AspectRatio. image is scaled to fit.
  static const double _imageWidth = 300;

  /// style properties:
  static const double _borderWidth = 10;
  static const Radius _tabRadius = Radius.circular(0);
  static const double iconSize = 60;
  static const double textSize = 20;

  @override
  Widget build(BuildContext context) {
    final color = authorRelation.color;
    return SizedBox(
      width: _imageWidth + 2 * _borderWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              constraints: const BoxConstraints(maxWidth: _imageWidth),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.vertical(top: _tabRadius),
              ),
              child: InkWell(
                onTap: hiddenReason == HiddenReason.disabled
                    ? null
                    : () {
                        context.pushNamed(
                          '/profile',
                          pathParameters: {'nickname': drawing.username},
                          queryParameters: {'fromPostView': 'true'},
                        );
                      },
                child: Text(
                  drawing.username,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: Colors.black, fontSize: textSize),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: color, width: _borderWidth),
            ),
            child: SizedBox(
              width: _imageWidth,
              child: GestureDetector(
                onTap: onImageTap,
                child: AspectRatio(aspectRatio: aspectRatio, child: _canvas()),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.vertical(bottom: _tabRadius),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onDelete != null)
                    _tabButton('Delete', Icons.delete, onDelete!),
                  if (onDraw != null)
                    _tabButton('Draw', Icons.edit_square, onDraw!),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _canvas() {
    final placeholder = !drawing.active ? 'deleted' : hiddenReason?.label;
    if (placeholder != null) {
      return Center(
        child: Text(
          placeholder,
          style: const TextStyle(
            color: Colors.grey,
            fontStyle: FontStyle.italic,
            fontSize: textSize,
          ),
        ),
      );
    }
    if (layers.isEmpty) return const Center(child: Icon(Icons.broken_image));
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final layer in layers)
          Image(
            image: layer,
            fit: BoxFit.fill,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
      ],
    );
  }

  Widget _tabButton(String tooltip, IconData icon, VoidCallback onPressed) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: Colors.black, size: iconSize),
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
      constraints: const BoxConstraints(),
      visualDensity: VisualDensity.compact,
    );
  }
}
