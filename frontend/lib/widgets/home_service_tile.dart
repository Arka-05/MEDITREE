import 'package:flutter/material.dart';

import '../core/app_models.dart';
import '../core/app_theme.dart';
import 'service_icon_badge.dart';

/// Compact horizontal pastel service card used in the 2 x 2 grid.
class HomeServiceTile extends StatelessWidget {
  const HomeServiceTile({
    super.key,
    required this.type,
    required this.title,
    required this.description,
    required this.onTap,
    this.compact = false,
  });

  final ServiceType type;
  final String title;
  final String description;
  final VoidCallback onTap;
  final bool compact;

  static const double radius = 16;

  @override
  Widget build(BuildContext context) {
    final palette = servicePaletteFor(type);
    final iconSize = compact ? 36.0 : 44.0;
    final paddingH = compact ? 9.0 : 12.0;
    final paddingV = compact ? 12.0 : 14.0;
    final iconGap = compact ? 7.0 : 9.0;
    final chevronSize = compact ? 16.0 : 18.0;

    return Container(
      decoration: BoxDecoration(
        color: palette.cardFill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: palette.cardBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.0,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: paddingH,
                vertical: paddingV,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ServiceIconBadge(type: type, size: iconSize, radius: 12),
                  SizedBox(width: iconGap),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: compact ? 12 : 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.25,
                              height: 1.15,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          description,
                          maxLines: 2,
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: compact ? 9.5 : 10,
                            fontWeight: FontWeight.w500,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right,
                    color: AppColors.subtle.withValues(alpha: 0.85),
                    size: chevronSize,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
