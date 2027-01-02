import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../widgets/app_ui.dart';

/// 权限状态卡片：左侧状态图标，右侧可选操作按钮（FlClash 风格圆润卡片）。
class PermCard extends StatelessWidget {
  const PermCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final bool granted;
  final IconData icon;
  final String? actionLabel;
  final Future<void> Function()? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final statusColor = granted ? AppColors.ok(cs) : cs.error;
    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      radius: 18,
      onTap: onAction,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: statusColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (actionLabel != null && onAction != null)
            FilledButton.tonal(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
              child: Text(actionLabel!),
            )
          else
            Icon(granted ? Icons.check_circle_rounded : Icons.cancel_outlined, color: statusColor, size: 22),
        ],
      ),
    );
  }
}
