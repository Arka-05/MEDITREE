import 'package:flutter/material.dart';

import '../../core/app_theme.dart';

class MediTreeLogo extends StatelessWidget {
  const MediTreeLogo({
    super.key,
    this.showText = true,
    this.iconSize = 46,
    this.titleSize = 26,
    this.showTagline = true,
  });

  final bool showText;
  final double iconSize;
  final double titleSize;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    final Widget mark = Image.asset(
      'assets/images/meditree_logo.png',
      width: iconSize,
      height: iconSize,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );

    if (!showText) return mark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(height: iconSize * 0.04),
        Text(
          'MediTree',
          style: TextStyle(
            color: const Color(0xFF0D8C70),
            fontSize: titleSize,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.1,
          ),
        ),
        if (showTagline) const SizedBox(height: 4),
        if (showTagline)
          const Text(
            'Your Health, Our Priority',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.15,
            ),
          ),
      ],
    );
  }
}
