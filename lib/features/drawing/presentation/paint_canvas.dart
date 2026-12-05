import 'package:flutter/material.dart';
import 'package:frontend/features/drawing/presentation/state/paint_model.dart';
import 'package:frontend/features/drawing/presentation/graffiti_painter.dart';

// paint canvas.
// displays strokes and texts, plus the border around the selected text.
class PaintCanvas extends StatelessWidget {
  final PaintModel paintModel;
  final Size size;

  /// current pan/zoom of the canvas. used to keep the selection border the same thickness on screen.
  final TransformationController viewTransform;

  const PaintCanvas({
    super.key,
    required this.paintModel,
    required this.size,
    required this.viewTransform,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black, width: 2),
      ),
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(painter: GraffitiPainter(paintModel)),
            ),
            // separate layer: it repaints on every pan/zoom, the drawing itself doesn't need to.
            RepaintBoundary(
              child: CustomPaint(
                painter: _TextSelectionPainter(paintModel, viewTransform),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// draws a rectangle around the selected text. on-screen only, never exported.
class _TextSelectionPainter extends CustomPainter {
  _TextSelectionPainter(this.paintModel, this.viewTransform)
    : super(
        repaint: Listenable.merge([paintModel.canvasRepaint, viewTransform]),
      );

  final PaintModel paintModel;
  final TransformationController viewTransform;

  // sizes in screen pixels.
  static const _padding = 8.0;
  static const _strokeWidth = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final text = paintModel.selectedText;
    if (text == null || text.id == paintModel.editingTextId) return;
    final viewScale = viewTransform.value.getMaxScaleOnAxis();
    final border = Path()
      ..addPolygon(text.corners(padding: _padding / viewScale), true);
    // white outline underneath, so the border stays visible on dark backgrounds.
    for (final (color, width) in [
      (Colors.white, _strokeWidth * 2),
      (Colors.deepPurple, _strokeWidth),
    ]) {
      canvas.drawPath(
        border,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width / viewScale,
      );
    }
  }

  @override
  bool shouldRepaint(_TextSelectionPainter oldDelegate) =>
      !identical(oldDelegate.paintModel, paintModel) ||
      !identical(oldDelegate.viewTransform, viewTransform);
}
