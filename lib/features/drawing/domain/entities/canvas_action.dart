import 'package:frontend/features/drawing/domain/entities/canvas_text.dart';
import 'package:frontend/features/drawing/domain/entities/drawn_line.dart';

/// one undoable step on the canvas.
sealed class CanvasAction {
  const CanvasAction();
}

/// a finished stroke was added on top of all previous strokes.
final class StrokeAction extends CanvasAction {
  const StrokeAction(this.line);

  final DrawnLine line;
}

/// a text object changed.
/// [before] is null if the text was created; [after] is null if it was deleted.
final class TextAction extends CanvasAction {
  const TextAction(this.id, {required this.before, required this.after});

  final int id;
  final CanvasText? before;
  final CanvasText? after;
}
