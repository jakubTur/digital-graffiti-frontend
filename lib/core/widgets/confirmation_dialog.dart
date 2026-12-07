import 'package:flutter/material.dart';

import 'custom_button.dart';

class ConfirmationDialog extends StatelessWidget {
  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.content,
    this.cancelText = 'Cancel',
    this.confirmText = 'Confirm',
    this.isDestructive = false,
  });

  final String title;
  final String content;
  final String cancelText;
  final String confirmText;
  final bool isDestructive;

  static Future<bool> show({
    required BuildContext context,
    required String title,
    required String content,
    String cancelText = 'Cancel',
    String confirmText = 'Confirm',
    bool isDestructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmationDialog(
        title: title,
        content: content,
        cancelText: cancelText,
        confirmText: confirmText,
        isDestructive: isDestructive,
      ),
    );
    return result ?? false;
  }

  /// shared prompt for leaving a screen with unsaved changes (e.g. edit profile, drawing).
  static Future<bool> showDiscardChanges(BuildContext context) => show(
    context: context,
    title: 'Discard changes?',
    content: 'You have unsaved changes. Are you sure you want to discard them?',
    confirmText: 'Discard',
    isDestructive: true,
  );

  /// prompt for starting over / clearing the canvas on the drawing screen.
  static Future<bool> showStartOver(BuildContext context) => show(
    context: context,
    title: 'Start over?',
    content: 'Are you sure you want to clear the canvas? All strokes and text will be deleted.',
    confirmText: 'Clear',
    isDestructive: true,
  );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.bold,
          color: Colors.black,
          fontFamily: 'Inter',
        ),
      ),
      content: Text(
        content,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, color: Colors.black87),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      actions: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: CustomButton(
                text: cancelText,
                onPressed: () => Navigator.of(context).pop(false),
                backgroundColor: Colors.deepPurple,
              ),
            ),
            Expanded(
              child: CustomButton(
                text: confirmText,
                onPressed: () => Navigator.of(context).pop(true),
                backgroundColor: isDestructive ? Colors.red : Colors.deepPurple,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
