import 'package:flutter/material.dart';

class MapUiButton extends StatelessWidget {
  final Function() onTap;

  final IconData icon;

  final String heroTag;

  const MapUiButton({
    super.key,
    required this.onTap,
    required this.icon,
    required this.heroTag,
  });

  /// screen width from which the button is drawn at its full size.
  /// on narrower screens it shrinks proportionally, so a row of buttons never overflows.
  static const double _fullSizeScreenWidth = 500;

  /// how much the button is scaled down on the current screen (1.0 = full size).
  static double scaleOf(BuildContext context) =>
      (MediaQuery.sizeOf(context).width / _fullSizeScreenWidth).clamp(0.5, 1.0);

  /// width and height taken up by one button (padding included) on the current screen.
  static double extentOf(BuildContext context) => 100 * scaleOf(context);

  @override
  Widget build(BuildContext context) {
    final scale = scaleOf(context);
    return Padding(
      padding: EdgeInsets.all(10.0 * scale),
      child: SizedBox(
        width: 80 * scale,
        height: 80 * scale,
        child: FloatingActionButton(
          heroTag: heroTag,
          backgroundColor: Colors.deepPurple,
          onPressed: onTap,
          child: Icon(icon, color: Colors.white, size: 65 * scale),
        ),
      ),
    );
  }
}
