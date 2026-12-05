import 'dart:math' as math;

import 'package:flutter/material.dart';

/// a piece of text placed on the canvas.
/// immutable: every change creates a new instance, so the undo history can store plain before/after snapshots.
/// all positions and sizes are in scene (canvas pixel) units.
class CanvasText {
  /// text of a freshly spawned text object.
  static const placeholder = 'Tap to write';

  /// line wrap width, in multiples of the font size.
  /// shared with the text editor, so lines break in the same places there and on the canvas.
  static const wrapWidthEm = 10.0;

  /// style used both on the canvas and in the text editor.
  static TextStyle styleFor(Color color, double fontSize) => TextStyle(
    color: color,
    fontSize: fontSize,
    fontWeight: FontWeight.bold,
    height: 1.2,
  );

  CanvasText({
    required this.id,
    required this.text,
    required this.center,
    required this.fontSize,
    required this.color,
    this.scale = 1,
    this.rotation = 0,
    this.align = TextAlign.center,
  });

  final int id;
  final String text;

  /// center of the text box.
  final Offset center;

  /// base font size. the visible size is fontSize * scale.
  final double fontSize;
  final double scale;

  /// rotation around [center], in radians.
  final double rotation;
  final Color color;
  final TextAlign align;

  /// laid out once per instance (instances never change).
  late final TextPainter _painter = _layout();

  TextPainter _layout() {
    final painter = TextPainter(
      text: TextSpan(text: text, style: styleFor(color, fontSize)),
      textAlign: align,
      textDirection: TextDirection.ltr,
      // the canvas is a picture, not UI: the system font scale must not affect it.
      textScaler: TextScaler.noScaling,
      textWidthBasis: TextWidthBasis.longestLine,
    )..layout(maxWidth: fontSize * wrapWidthEm);
    // second pass: shrink the box to the longest line, so alignment is relative to it.
    final width = painter.width.ceilToDouble();
    return painter..layout(minWidth: width, maxWidth: width);
  }

  /// size of the text box before scaling and rotation.
  Size get size => _painter.size;

  void paint(Canvas canvas) {
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(rotation)
      ..scale(scale);
    _painter.paint(canvas, -size.center(Offset.zero));
    canvas.restore();
  }

  /// whether [point] lies within the (scaled, rotated) text box, extended by [tolerance].
  bool contains(Offset point, {double tolerance = 0}) {
    final local = _rotate(point - center, -rotation);
    return local.dx.abs() <= size.width * scale / 2 + tolerance &&
        local.dy.abs() <= size.height * scale / 2 + tolerance;
  }

  /// corners of the (scaled, rotated) text box, extended by [padding]. clockwise from the top left.
  List<Offset> corners({double padding = 0}) {
    final halfWidth = size.width * scale / 2 + padding;
    final halfHeight = size.height * scale / 2 + padding;
    return [
      Offset(-halfWidth, -halfHeight),
      Offset(halfWidth, -halfHeight),
      Offset(halfWidth, halfHeight),
      Offset(-halfWidth, halfHeight),
    ].map((corner) => center + _rotate(corner, rotation)).toList();
  }

  /// moves, scales and rotates the text as if it was pinned to fingers whose focal point
  /// moved from [from] to [to], spreading by [scaleFactor] and twisting by [rotationDelta].
  CanvasText transformed(
    Offset from,
    Offset to,
    double scaleFactor,
    double rotationDelta,
  ) => copyWith(
    center: to + _rotate(center - from, rotationDelta) * scaleFactor,
    scale: scale * scaleFactor,
    rotation: rotation + rotationDelta,
  );

  CanvasText copyWith({
    String? text,
    Offset? center,
    double? scale,
    double? rotation,
    Color? color,
    TextAlign? align,
  }) => CanvasText(
    id: id,
    text: text ?? this.text,
    center: center ?? this.center,
    fontSize: fontSize,
    scale: scale ?? this.scale,
    rotation: rotation ?? this.rotation,
    color: color ?? this.color,
    align: align ?? this.align,
  );

  static Offset _rotate(Offset vector, double angle) {
    final cos = math.cos(angle);
    final sin = math.sin(angle);
    return Offset(
      vector.dx * cos - vector.dy * sin,
      vector.dx * sin + vector.dy * cos,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CanvasText &&
      other.id == id &&
      other.text == text &&
      other.center == center &&
      other.fontSize == fontSize &&
      other.scale == scale &&
      other.rotation == rotation &&
      other.color == color &&
      other.align == align;

  @override
  int get hashCode =>
      Object.hash(id, text, center, fontSize, scale, rotation, color, align);
}
