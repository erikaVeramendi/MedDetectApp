import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';

enum ClinicalBadgeType {
  urgent,
  warning,
  success,
  info,
  neutral,
}

class ClinicalBadge extends StatelessWidget {
  final String label;
  final ClinicalBadgeType type;
  final IconData? icon;

  const ClinicalBadge({
    super.key,
    required this.label,
    this.type = ClinicalBadgeType.neutral,
    this.icon,
  });

  Color _getBgColor() {
    switch (type) {
      case ClinicalBadgeType.urgent:
        return AppColors.criticalSubtle;
      case ClinicalBadgeType.warning:
        return AppColors.warningSubtle;
      case ClinicalBadgeType.success:
        return AppColors.successSubtle;
      case ClinicalBadgeType.info:
        return AppColors.infoSubtle;
      case ClinicalBadgeType.neutral:
        return AppColors.borderLight;
    }
  }

  Color _getTextColor() {
    switch (type) {
      case ClinicalBadgeType.urgent:
        return AppColors.critical;
      case ClinicalBadgeType.warning:
        return AppColors.warning;
      case ClinicalBadgeType.success:
        return AppColors.success;
      case ClinicalBadgeType.info:
        return AppColors.info;
      case ClinicalBadgeType.neutral:
        return AppColors.textSecondaryLight;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = _getTextColor();
    final bg = _getBgColor();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
