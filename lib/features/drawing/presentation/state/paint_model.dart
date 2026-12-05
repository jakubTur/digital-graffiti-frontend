import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:frontend/features/drawing/domain/entities/canvas_action.dart';
import 'package:frontend/features/drawing/domain/entities/canvas_text.dart';
import 'package:frontend/features/drawing/presentation/state/brush_settings.dart';
import 'package:frontend/features/drawing/presentation/canvas_exporter.dart';
import 'package:frontend/features/drawing/domain/entities/drawn_line.dart';
import 'package:frontend/features/drawing/presentation/stroke_raster_cache.dart';

// main class for managing canvas state and making it accessible to child widgets.
// stores basically all state related to the painting itself (strokes, texts, undo history),
// and exposes methods for safely managing said state.
// in order to use this in a widget, use a Consumer.
class PaintModel extends ChangeNotifier {
  PaintModel({
    required this.brushSettings,
    required this.exporter,
    this.backgroundLayers = const [],
  });

  // settings of currently used brush.
  final BrushSettings brushSettings;
  final CanvasExporter exporter;

  // list of uneditable layers as background (leaving a comment renders child drawings here too)
  final List<ImageProvider> backgroundLayers;

  bool _isExporting = false;
  bool get isExporting => _isExporting;

  Size _canvasSize = const Size(800, 800); // overridden by background image size; otherwise this value is used as default
  Size get canvasSize => _canvasSize;

  ui.Image? _backgroundImage;

  void setBackgroundImage(ui.Image image) {
    _backgroundImage = image;
    final size = Size(image.width.toDouble(), image.height.toDouble());
    if (_canvasSize == size) return;
    _canvasSize = size;
    _cache.rebuild(_lines, size);
    notifyListeners();
  }

  // already-drawn lines, oldest first.
  final List<DrawnLine> _lines = [];
  final StrokeRasterCache _cache = StrokeRasterCache();
  ui.Image? get finishedStrokes => _cache.image;

  // currently-drawn line is stored separately so as not to trigger unnecessary updates.
  // nullable because it's null when no line is being drawn.
  DrawnLine? _currentLine;
  DrawnLine? get currentLine => _currentLine;

  // change notifier. used to update the canvas.
  final ChangeNotifier _canvasRepaint = ChangeNotifier();
  Listenable get canvasRepaint => _canvasRepaint;

  // undo history (oldest first) and redo stack (most recently undone last).
  // covers both strokes and text changes. a new action clears the redo stack.
  final List<CanvasAction> _history = [];
  final List<CanvasAction> _redoStack = [];

  bool get canUndo => _history.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  bool get hasContent =>
      _lines.isNotEmpty || _texts.isNotEmpty || _currentLine != null;
  bool get canClear => hasContent || canUndo || canRedo;

  // ---------------------------------------------------------------------------
  // strokes

  // call based on gestures
  void beginStroke(Offset point) {
    _currentLine = DrawnLine(
      brush: brushSettings.brush,
      color: brushSettings.color,
      width: brushSettings.width,
      erases: brushSettings.isErasing,
      start: point,
    );
    _notifyAll();
  }

  // call based on gestures
  void extendStroke(Offset point) {
    final line = _currentLine;
    if (line == null) return;
    line.addPoint(point);
    _canvasRepaint.notifyListeners();
  }

  // call based on gestures
  void finishStroke() {
    final line = _currentLine;
    if (line == null) return;
    _lines.add(line);
    _cache.add(line, _canvasSize);
    _currentLine = null;
    _push(StrokeAction(line));
    _notifyAll();
  }

  // call based on gestures
  void cancelStroke() {
    if (_currentLine == null) return;
    _currentLine = null;
    _notifyAll();
  }

  // ---------------------------------------------------------------------------
  // texts

  // text objects by id. insertion order is the stacking order (later ones on top).
  final Map<int, CanvasText> _texts = {};
  int _nextTextId = 0;

  int? _selectedTextId;
  int? _editingTextId;

  // text being typed in the editor; committed by finishTextEdit.
  String _editDraft = '';

  // state of the selected text when the current move/scale/rotate gesture started.
  // the whole gesture becomes a single undo step.
  CanvasText? _gestureOrigin;

  Iterable<CanvasText> get texts => _texts.values;
  CanvasText? get selectedText => _texts[_selectedTextId];
  int? get editingTextId => _editingTextId;
  bool get isEditingText => _editingTextId != null;
  String get editDraft => _editDraft;

  /// spawns a placeholder text at [center] (clamped to the canvas) and selects it.
  void addText({required Offset center, required double fontSize}) {
    final text = CanvasText(
      id: _nextTextId++,
      text: CanvasText.placeholder,
      center: _clampToCanvas(center),
      fontSize: fontSize,
      color: brushSettings.color,
    );
    _commitText(text.id, before: null, after: text);
    _selectedTextId = text.id;
    _notifyAll();
  }

  /// returns the id of the topmost text at [point], or null.
  int? hitTestText(Offset point, double tolerance) {
    for (final text in _texts.values.toList().reversed) {
      if (text.contains(point, tolerance: tolerance)) return text.id;
    }
    return null;
  }

  void selectText(int? id) {
    if (_selectedTextId == id) return;
    _selectedTextId = id;
    _notifyAll();
  }

  void deselectText() => selectText(null);

  /// tapping the selected text edits it, tapping another text selects it,
  /// tapping anywhere else ([hitId] == null) deselects.
  void handleTextTap(int? hitId) {
    if (hitId != null && hitId == _selectedTextId) {
      startTextEdit();
    } else {
      selectText(hitId);
    }
  }

  /// starts moving the text under the finger ([hitId]), or the selected text if there's none.
  void beginTextGesture(int? hitId) {
    final id = hitId ?? _selectedTextId;
    if (id == null) return;
    selectText(id);
    _gestureOrigin = _texts[id];
  }

  /// moves/scales/rotates the selected text during a gesture (scene coordinates).
  /// see [CanvasText.transformed]. only repaints the canvas, the UI doesn't need to rebuild.
  void transformText(Offset from, Offset to, double scale, double rotation) {
    final text = selectedText;
    if (_gestureOrigin == null || text == null) return;
    final minScale = _canvasSize.shortestSide * 0.01 / text.fontSize;
    final maxScale = _canvasSize.shortestSide * 1.5 / text.fontSize;
    final factor = (text.scale * scale).clamp(minScale, maxScale) / text.scale;
    final moved = text.transformed(from, to, factor, rotation);
    _texts[text.id] = moved.copyWith(center: _clampToCanvas(moved.center));
    _canvasRepaint.notifyListeners();
  }

  void endTextGesture() {
    final origin = _gestureOrigin;
    _gestureOrigin = null;
    if (origin == null) return;
    final current = _texts[origin.id];
    if (current == null || current == origin) return;
    _push(TextAction(origin.id, before: origin, after: current));
    notifyListeners();
  }

  void setSelectedTextColor(Color color) =>
      _updateSelectedText((text) => text.copyWith(color: color));

  void setSelectedTextAlign(TextAlign align) =>
      _updateSelectedText((text) => text.copyWith(align: align));

  void startTextEdit() {
    final text = selectedText;
    if (text == null) return;
    _editingTextId = text.id;
    _editDraft = text.text;
    _notifyAll();
  }

  /// called on every keystroke in the editor; doesn't notify.
  void updateTextDraft(String draft) => _editDraft = draft;

  /// commits the editor's text. an empty text is deleted.
  void finishTextEdit() {
    final id = _editingTextId;
    if (id == null) return;
    _editingTextId = null;
    final before = _texts[id];
    if (before != null) {
      if (_editDraft.trim().isEmpty) {
        _commitText(id, before: before, after: null);
        _selectedTextId = null;
      } else if (_editDraft != before.text) {
        _commitText(
          id,
          before: before,
          after: before.copyWith(text: _editDraft),
        );
      }
    }
    _notifyAll();
  }

  void _updateSelectedText(CanvasText Function(CanvasText) update) {
    final text = selectedText;
    if (text == null) return;
    final updated = update(text);
    if (updated == text) return;
    _commitText(text.id, before: text, after: updated);
    _notifyAll();
  }

  void _commitText(
    int id, {
    required CanvasText? before,
    required CanvasText? after,
  }) {
    _setText(id, after);
    _push(TextAction(id, before: before, after: after));
  }

  void _setText(int id, CanvasText? text) {
    if (text == null) {
      _texts.remove(id);
    } else {
      _texts[id] = text;
    }
  }

  Offset _clampToCanvas(Offset point) => Offset(
    point.dx.clamp(0.0, _canvasSize.width),
    point.dy.clamp(0.0, _canvasSize.height),
  );

  // ---------------------------------------------------------------------------
  // history

  void _push(CanvasAction action) {
    _history.add(action);
    _redoStack.clear();
  }

  // reverts the last action (NOT the current stroke).
  void undo() {
    if (!canUndo) return;
    final action = _history.removeLast();
    _redoStack.add(action);
    switch (action) {
      // strokes are only ever added on top, so the undone stroke is always the last one.
      case StrokeAction():
        _lines.removeLast();
        _cache.rebuild(_lines, _canvasSize);
      case TextAction(:final id, :final before):
        _setText(id, before);
    }
    _dropMissingSelection();
    _notifyAll();
  }

  // re-applies the most recently undone action.
  void redo() {
    if (!canRedo) return;
    final action = _redoStack.removeLast();
    _history.add(action);
    switch (action) {
      case StrokeAction(:final line):
        _lines.add(line);
        _cache.add(line, _canvasSize);
      case TextAction(:final id, :final after):
        _setText(id, after);
    }
    _dropMissingSelection();
    _notifyAll();
  }

  void _dropMissingSelection() {
    if (!_texts.containsKey(_selectedTextId)) _selectedTextId = null;
  }

  // clears canvas ("start over"): strokes, texts and the undo/redo history. not undoable.
  void clear() {
    if (!canClear) return;
    _lines.clear();
    _texts.clear();
    _history.clear();
    _redoStack.clear();
    _currentLine = null;
    _selectedTextId = null;
    _editingTextId = null;
    _gestureOrigin = null;
    _cache.rebuild(_lines, _canvasSize);
    _notifyAll();
  }

  // ---------------------------------------------------------------------------

  // exports the image as a future containing raw bytes using PictureRecorder.
  // TODO: decide if this is really the correct export format.
  Future<Uint8List> exportImage({bool includeBackground = false}) async {
    if (_isExporting) throw StateError('Image export is already in progress.');
    _isExporting = true;
    notifyListeners();
    try {
      finishStroke();
      finishTextEdit();
      return await exporter.export(
        size: _canvasSize,
        strokes: _cache.image,
        background: includeBackground ? _backgroundImage : null,
        texts: List.of(_texts.values),
      );
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }

  // notifies both the canvas painters and UI listeners.
  void _notifyAll() {
    _canvasRepaint.notifyListeners();
    notifyListeners();
  }

  @override
  void dispose() {
    _cache.dispose();
    _canvasRepaint.dispose();
    super.dispose();
  }
}
