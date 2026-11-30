import 'package:flutter/material.dart';
import 'package:frontend/core/widgets/form_main_text.dart';
import 'package:frontend/core/widgets/form_secondary_text.dart';
import 'package:go_router/go_router.dart';

class SuccessScreen extends StatelessWidget {
  const SuccessScreen(
    this._primaryMessage,
    this._secondaryMessage, {
    super.key,
    this.onClose,
  });

  final String _primaryMessage;

  final String? _secondaryMessage;

  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                iconSize: 50,
                onPressed: () {
                  if (onClose != null) {
                    onClose!();
                  } else {
                    context.go("/");
                  }
                },
                icon: Icon(Icons.close),
              ),
            ),
            Align(
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24.0,
                  vertical: 16.0,
                ),
                child: Column(
                  children: [
                    FormMainText(_primaryMessage),
                    if (_secondaryMessage != null) ...[
                      const SizedBox(height: 8.0),
                      FormSecondaryText(_secondaryMessage),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
