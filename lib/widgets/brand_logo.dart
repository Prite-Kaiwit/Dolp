import 'package:flutter/material.dart';

import '../constants/app_info.dart';
import '../theme/app_theme.dart';

class BrandLogo extends StatelessWidget {
  final double size;
  final Widget? logoImage;

  const BrandLogo({super.key, this.size = 64, this.logoImage});

  static const assetPath = 'assets/brand/dolp_logo.png';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: appName,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: Container(
          width: size,
          height: size,
          color: AppColors.oceanBlue,
          alignment: Alignment.center,
          child:
              logoImage ??
              Image.asset(
                assetPath,
                width: size,
                height: size,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                // Text fallback if the asset cannot be loaded.
                errorBuilder: (_, _, _) => Text(
                  appName,
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: size * 0.31,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
        ),
      ),
    );
  }
}
