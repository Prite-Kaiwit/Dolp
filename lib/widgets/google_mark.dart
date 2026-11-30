import 'package:flutter/material.dart';

/// Google's "G" mark, used on every Google sign-in control.
class GoogleMark extends StatelessWidget {
  const GoogleMark({super.key, this.size = 22});

  final double size;

  static const assetPath = 'assets/brand/google_logo.png';

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: size,
      height: size,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => Text(
        'G',
        style: TextStyle(
          fontSize: size * 0.9,
          fontWeight: FontWeight.bold,
          color: const Color(0xFF4285F4),
        ),
      ),
    );
  }
}
