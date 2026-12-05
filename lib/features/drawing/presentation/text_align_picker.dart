import 'package:flutter/material.dart';
import 'package:frontend/core/icons/phosphor_icons.dart';

/// widget for picking the alignment of the selected text.
class TextAlignPicker extends StatelessWidget {
  static const _options = [
    (TextAlign.left, 'Align left', PhosphorIconsRegular.textAlignLeft),
    (TextAlign.center, 'Align center', PhosphorIconsRegular.textAlignCenter),
    (TextAlign.right, 'Align right', PhosphorIconsRegular.textAlignRight),
  ];

  final TextAlign selectedAlign;
  final ValueChanged<TextAlign> onAlignSelected;

  const TextAlignPicker({
    super.key,
    required this.selectedAlign,
    required this.onAlignSelected,
  });

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final (align, tooltip, icon) in _options)
        IconButton(
          tooltip: tooltip,
          icon: Icon(icon),
          isSelected: align == selectedAlign,
          onPressed: () => onAlignSelected(align),
        ),
    ],
  );
}
