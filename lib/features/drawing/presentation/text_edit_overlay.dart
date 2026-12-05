import 'package:flutter/material.dart';
import 'package:frontend/features/drawing/domain/entities/canvas_text.dart';

/// full-screen editor for a text object: darkens everything else and shows a text field
/// styled like the text on the canvas (same style, alignment and line wrapping, at a readable size).
/// tapping the darkened background finishes editing.
class TextEditOverlay extends StatefulWidget {
  final String initialText;
  final Color color;
  final TextAlign align;
  final ValueChanged<String> onChanged;
  final VoidCallback onDone;

  const TextEditOverlay({
    super.key,
    required this.initialText,
    required this.color,
    required this.align,
    required this.onChanged,
    required this.onDone,
  });

  @override
  State<TextEditOverlay> createState() => _TextEditOverlayState();
}

class _TextEditOverlayState extends State<TextEditOverlay> {
  static const _fontSize = 32.0;

  late final _controller = TextEditingController(text: widget.initialText)
    // the untouched placeholder is selected entirely, so typing replaces it.
    ..selection = widget.initialText == CanvasText.placeholder
        ? TextSelection(baseOffset: 0, extentOffset: widget.initialText.length)
        : TextSelection.collapsed(offset: widget.initialText.length);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.color.computeLuminance() < 0.4;
    final style = CanvasText.styleFor(widget.color, _fontSize).copyWith(
      // dark text is hard to read on the darkened background: give it a light glow.
      shadows: isDark
          ? const [
              Shadow(color: Colors.white, blurRadius: 4),
              Shadow(color: Colors.white70, blurRadius: 12),
            ]
          : null,
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onDone,
      child: ColoredBox(
        color: Colors.black54,
        child: Padding(
          // keep the field above the keyboard (the screen itself doesn't resize for it).
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              // same wrap width (in ems) as on the canvas, so lines break in the same places.
              constraints: const BoxConstraints(
                maxWidth: CanvasText.wrapWidthEm * _fontSize,
              ),
              // the field shrinks to its longest line and stays centered, like the text box on the
              // canvas: alignment only lines the lines up with each other, it doesn't move the text.
              child: IntrinsicWidth(
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  textAlign: widget.align,
                  style: style,
                  cursorColor: isDark ? Colors.white : widget.color,
                  decoration: const InputDecoration.collapsed(hintText: ''),
                  onChanged: widget.onChanged,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
