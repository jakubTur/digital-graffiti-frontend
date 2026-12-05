import 'package:flutter/material.dart';

class CustomButton extends StatelessWidget {
  const CustomButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
    this.backgroundColor = const Color(0xFF6750A4),
    this.textColor = Colors.white,
    this.height = 54.0,
    this.width,
    this.fontSize = 16.0,
    this.fontWeight,
    this.padding = const EdgeInsets.symmetric(horizontal: 12.0, vertical: 12.0),
  });

  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Color backgroundColor;
  final Color textColor;
  final double height;
  final double? width;
  final double fontSize;
  final FontWeight? fontWeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        minimumSize: Size(width ?? 0, height),
        fixedSize: width != null ? Size(width!, height) : null,
        padding: padding,
        backgroundColor: backgroundColor,
        disabledBackgroundColor: isLoading
            ? backgroundColor.withValues(alpha: 0.6)
            : null,
        disabledForegroundColor: isLoading ? textColor : null,
      ),
      onPressed: isLoading ? null : onPressed,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: isLoading ? 0.0 : 1.0,
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: fontSize,
                color: textColor,
                fontWeight: fontWeight,
              ),
            ),
          ),
          if (isLoading)
            SizedBox(
              width: fontSize * 1.3,
              height: fontSize * 1.3,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(textColor),
              ),
            ),
        ],
      ),
    );
  }
}
