import 'package:flutter/material.dart';

import '../../service_locator.dart';

/// 工具箱页：系统优化、文件管理、Magisk 模块、日志等入口。
class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  static const _tools = <(String, String, IconData)>[
    ('系统优化', 'CPU/渲染/后台/电池', Icons.tune_outlined),
    ('文件管理器', '浏览 /system 等目录', Icons.folder_outlined),
    ('build.prop 编辑', '修改系统属性', Icons.edit_note_outlined),
    ('Magisk 模块', '查看与开关模块', Icons.extension_outlined),
    ('logcat 日志', '实时查看系统日志', Icons.receipt_long_outlined),
    ('权限管理', '授予/撤销应用权限', Icons.verified_user_outlined),
    ('SELinux', '查看/切换 Enforcing', Icons.gpp_good_outlined),
    ('内存清理', '释放后台与缓存', Icons.cleaning_services_outlined),
    ('重启菜单', '重启/软重启/恢复', Icons.restart_alt_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 1.35,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: _tools.length,
      itemBuilder: (_, i) {
        final t = _tools[i];
        final cs = Theme.of(context).colorScheme;
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _open(context, t.$1),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cs.primary.withValues(alpha: 0.15)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(t.$3, color: cs.primary, size: 30),
                const Spacer(),
                Text(t.$1, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(t.$2, style: Theme.of(context).textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        );
      },
    );
  }

  void _open(BuildContext context, String title) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.construction_outlined, size: 56, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              Text('$title · 建设中', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text('当前默认通道：${privilegeEngine.preferredMode.name}', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    ));
  }
}
