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
    final Widget mark = Container(
      width: iconSize,
      height: iconSize,
      decoration: BoxDecoration(
        color: Color(0xFF0B6B10),
        borderRadius: BorderRadius.circular(iconSize * 0.28),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepTeal.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/icon/app_icon.png',
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      ),
    );

    if (!showText) return mark;

    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            mark,
            SizedBox(width: iconSize * 0.24),
            Text(
              'MediTree',
              style: TextStyle(
                color: AppColors.darkNavy,
                fontSize: titleSize,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.9,
              ),
            ),
          ],
        ),
        if (showTagline)
          const SizedBox(height: 7),
        if (showTagline)
          const Text(
            'Your Health, Our Priority',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.25,
            ),
          ),
      ],
    );
  }
}

