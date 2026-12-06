import 'package:flutter/material.dart';

/// 权限状态卡片：左侧状态图标，右侧可选操作按钮。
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
    final statusColor = granted ? Colors.green.shade400 : cs.error;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: statusColor.withValues(alpha: 0.14),
          child: Icon(icon, color: statusColor),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: statusColor, fontSize: 12.5),
        ),
        trailing: (actionLabel != null && onAction != null)
            ? FilledButton.tonal(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  minimumSize: Size.zero,
                ),
                child: Text(actionLabel!),
              )
            : Icon(
                granted ? Icons.check_circle : Icons.cancel_outlined,
                color: statusColor,
              ),
        onTap: onAction,
      ),
    );
  }
}
