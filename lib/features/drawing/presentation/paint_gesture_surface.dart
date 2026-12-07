import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';

/// moves/scales/rotates a text object. [from] and [to] are the gesture's focal point
/// before and after the update, in scene coordinates.
typedef TextTransformCallback = void Function(
  Offset from,
  Offset to,
  double scale,
  double rotation,
);

// who handles the current gesture. decided when the first finger touches the screen.
enum _GestureOwner { canvas, text }

// detects gestures and triggers appropriate functionalities:
// panning/zooming (two-finger gestures) or painting (one-finger),
// or moving/scaling/rotating a text object (one or two fingers).
// NOTE: this widget is big for its purpose but sadly necessary.
// normally, a GestureDetector for painting and an InteractiveViewer for camera control would be enough.
// HOWEVER, InteractiveViewer intercepts one-finger drags as panning, which is also the gesture we're using for painting.
// so, to solve that issue, this widget detects strokes and triggers the correct behaviour manually.
class PaintGestureSurface extends StatefulWidget {
  // scene properties and callbacks.
  final Size sceneSize;

  /// pan/zoom of the scene. owned by the caller, so it can convert screen positions to the scene too.
  final TransformationController transformationController;
  final Widget child;
  final ValueChanged<Offset> onStrokeStart;
  final ValueChanged<Offset> onStrokeUpdate;
  final VoidCallback onStrokeEnd;
  final VoidCallback onStrokeCancel;

  // text objects.
  // a gesture starting on a text, or any gesture while a text is selected, goes to the text
  // instead of drawing or panning/zooming the canvas.
  final bool isTextSelected;

  /// returns the id of the text at a scene point (within a scene-unit tolerance), or null.
  final int? Function(Offset scenePoint, double tolerance) hitTestText;

  /// a tap: the id of the tapped text, or null for empty space.
  final ValueChanged<int?> onTextTap;

  /// a drag/pinch started: the id of the text under the first finger, if any.
  final ValueChanged<int?> onTextGestureStart;
  final TextTransformCallback onTextTransform;
  final VoidCallback onTextGestureEnd;

  const PaintGestureSurface({
    super.key,
    required this.sceneSize,
    required this.transformationController,
    required this.child,
    required this.onStrokeStart,
    required this.onStrokeUpdate,
    required this.onStrokeEnd,
    required this.onStrokeCancel,
    required this.isTextSelected,
    required this.hitTestText,
    required this.onTextTap,
    required this.onTextGestureStart,
    required this.onTextTransform,
    required this.onTextGestureEnd,
  });

  @override
  State<PaintGestureSurface> createState() => _PaintGestureSurfaceState();
}

class _PaintGestureSurfaceState extends State<PaintGestureSurface> {
  final _pointers =
      <int, Offset>{}; // fingers currently touching the screen, and where
  Size? _lastSceneSize;
  Size? _lastViewportSize;
  int? _paintPointer;
  _GestureOwner? _owner;

  // for preventing accidental strokes being created if the user actually wants to zoom/pan
  Stopwatch? _strokeTimer;

  bool _multiPointerGesture = false;
  bool _panEnabled = false;

  // text gesture state.
  int? _textUnderFinger; // text hit by the first finger, if any
  Offset? _tapStart; // where the first finger went down, while the gesture can still be a tap
  bool _textGestureActive = false;

  // if user adds a second finger within this timeframe,
  // the gesture is changed to a pan and the stroke is canceled.
  static const _accidentalStrokeWindow = Duration(milliseconds: 250);

  // how far outside a text a touch still hits it, in screen pixels.
  static const _textHitTolerance = 12.0;

  TransformationController get _transform => widget.transformationController;

  double get _viewScale => _transform.value.getMaxScaleOnAxis();

  Rect get _sceneBounds => Offset.zero & widget.sceneSize;

  // while true, the InteractiveViewer must not pan or zoom.
  bool get _textOwnsGestures =>
      _owner == _GestureOwner.text || widget.isTextSelected;

  /// centers the canvas in the center of the screen.
  void _fitScene(Size sceneSize, Size viewportSize) {
    final scale = (viewportSize.width / sceneSize.width)
        .clamp(0.0, viewportSize.height / sceneSize.height)
        .toDouble();
    _transform.value = Matrix4.identity()
      ..translate(
        (viewportSize.width - sceneSize.width * scale) / 2,
        (viewportSize.height - sceneSize.height * scale) / 2,
      )
      ..scale(scale);
  }

  void _startStroke(Offset position) {
    final point = _transform.toScene(position);
    if (!_sceneBounds.contains(point)) return;
    widget.onStrokeStart(point);
    _paintPointer = _pointers.keys.first;
    _strokeTimer = Stopwatch()..start();
  }

  void _finishStroke() {
    if (_paintPointer == null) return;
    widget.onStrokeEnd();
    _paintPointer = null;
    _strokeTimer = null;
  }

  void _cancelStroke() {
    if (_paintPointer == null) return;
    widget.onStrokeCancel();
    _paintPointer = null;
    _strokeTimer = null;
  }

  // pan needs to be set explicitly to avoid
  void _setPanEnabled(bool enabled, {required bool rebuild}) {
    if (!rebuild && _panEnabled == enabled) return;
    setState(() => _panEnabled = enabled);
  }

  void _startTextGesture() {
    _tapStart = null;
    if (_textGestureActive) return;
    _textGestureActive = true;
    widget.onTextGestureStart(_textUnderFinger);
  }

  void _finishTextGesture({required bool canBeTap}) {
    if (_textGestureActive) {
      widget.onTextGestureEnd();
    } else if (canBeTap && _tapStart != null) {
      widget.onTextTap(_textUnderFinger);
    }
    _textGestureActive = false;
    _tapStart = null;
    _textUnderFinger = null;
    setState(() => _owner = null);
  }

  // turns the movement of one finger into a text transform.
  // with one finger it's a plain move; with more, the moved finger is measured against another one
  // to also get the change in spread (scale) and angle (rotation).
  void _moveText(int pointer, Offset previous, Offset current) {
    final tapStart = _tapStart;
    if (tapStart != null) {
      if ((current - tapStart).distance <= kTouchSlop) return;
      // not a tap: start moving, including the distance covered within the slop.
      _startTextGesture();
      previous = tapStart;
    }

    final anchor = _pointers.entries
        .where((entry) => entry.key != pointer)
        .firstOrNull
        ?.value;
    if (anchor == null) {
      widget.onTextTransform(
        _transform.toScene(previous),
        _transform.toScene(current),
        1,
        0,
      );
      return;
    }

    final before = previous - anchor;
    final after = current - anchor;
    if (before.distance == 0) return;
    var rotation = after.direction - before.direction;
    // keep within (-pi, pi], in case the angle crosses the -pi/pi boundary.
    if (rotation > math.pi) rotation -= 2 * math.pi;
    if (rotation <= -math.pi) rotation += 2 * math.pi;
    widget.onTextTransform(
      _transform.toScene((previous + anchor) / 2),
      _transform.toScene((current + anchor) / 2),
      after.distance / before.distance,
      rotation,
    );
  }

  void _onPointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.localPosition;
    if (_pointers.length == 1) {
      final hit = widget.hitTestText(
        _transform.toScene(event.localPosition),
        _textHitTolerance / _viewScale,
      );
      if (widget.isTextSelected || hit != null) {
        // rebuilds with the viewer's pan/zoom disabled.
        setState(() => _owner = _GestureOwner.text);
        _textUnderFinger = hit;
        _tapStart = event.localPosition;
        return;
      }
      _owner = _GestureOwner.canvas;
      _startStroke(event.localPosition);
      _setPanEnabled(false, rebuild: true);
    } else if (_owner == _GestureOwner.text) {
      _startTextGesture();
    } else {
      _multiPointerGesture = true;
      if (_strokeTimer != null &&
          _strokeTimer!.elapsed <= _accidentalStrokeWindow) {
        _cancelStroke();
      }
      _setPanEnabled(true, rebuild: true);
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    final previous = _pointers[event.pointer];
    if (previous == null) return;
    _pointers[event.pointer] = event.localPosition;

    if (_owner == _GestureOwner.text) {
      _moveText(event.pointer, previous, event.localPosition);
      return;
    }

    if (_pointers.length != 1 ||
        _multiPointerGesture ||
        _paintPointer != event.pointer) {
      return;
    }

    final point = _transform.toScene(event.localPosition);
    if (_sceneBounds.contains(point)) {
      widget.onStrokeUpdate(point);
    } else {
      _finishStroke();
    }
  }

  void _onPointerUp(PointerEvent event) {
    _pointers.remove(event.pointer);

    if (_owner == _GestureOwner.text) {
      // a cancelled pointer is never a tap.
      if (_pointers.isEmpty) {
        _finishTextGesture(canBeTap: event is PointerUpEvent);
      }
      return;
    }

    if (_paintPointer == event.pointer) _finishStroke();
    if (_pointers.isEmpty) {
      _multiPointerGesture = false;
      _owner = null;
      _setPanEnabled(false, rebuild: true);
    } else if (_multiPointerGesture &&
        _paintPointer != null &&
        _pointers.containsKey(_paintPointer)) {
      _multiPointerGesture = false;
      _setPanEnabled(false, rebuild: true);
    } else if (_multiPointerGesture) {
      _setPanEnabled(true, rebuild: true);
    }
  }

  void _onInteractionUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount > 1) {
      _multiPointerGesture = true;
    }
  }

  @override
  void dispose() {
    _finishStroke();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.center,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final viewportSize = constraints.biggest;
        final sceneSize = widget.sceneSize;

        if (_lastSceneSize != sceneSize || _lastViewportSize != viewportSize) {
          _lastSceneSize = sceneSize;
          _lastViewportSize = viewportSize;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                _lastSceneSize == sceneSize &&
                _lastViewportSize == viewportSize &&
                sceneSize.width > 0 &&
                sceneSize.height > 0 &&
                viewportSize.width > 0 &&
                viewportSize.height > 0) {
              _fitScene(sceneSize, viewportSize);
            }
          });
        }

        return SizedBox.fromSize(
          size: viewportSize,
          child: Listener(
            onPointerDown: _onPointerDown,
            onPointerMove: _onPointerMove,
            onPointerUp: _onPointerUp,
            onPointerCancel: _onPointerUp,
            child: InteractiveViewer(
              transformationController: _transform,
              constrained: false,
              boundaryMargin: const EdgeInsets.all(double.infinity),
              minScale: 0.001,
              panEnabled: _panEnabled && !_textOwnsGestures,
              scaleEnabled: !_textOwnsGestures,
              onInteractionUpdate: _onInteractionUpdate,
              child: SizedBox.fromSize(
                size: widget.sceneSize,
                child: widget.child,
              ),
            ),
          ),
        );
      },
    ),
  );
}
