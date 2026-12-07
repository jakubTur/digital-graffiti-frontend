import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:frontend/features/drawing/domain/entities/canvas_text.dart';

// export code from PaintModel isolated into its own class to keep the model clean.
class CanvasExporter {
  Future<Uint8List> export({
    required Size size,
    ui.Image? strokes,
    ui.Image? background,
    Iterable<CanvasText> texts = const [],
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    for (final layer in [background, strokes].nonNulls) {
      canvas.drawImage(layer, Offset.zero, Paint());
    }
    // texts go on top of strokes, painted by the same code as on screen.
    for (final text in texts) {
      text.paint(canvas);
    }

    final image = await recorder.endRecording().toImage(
      size.width.ceil(),
      size.height.ceil(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) throw StateError('Could not encode the canvas image.');
    return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  }
}
