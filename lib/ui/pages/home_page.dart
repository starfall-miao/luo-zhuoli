import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../service_locator.dart';
import 'widgets/perm_card.dart';

/// 概览页：展示各类高级权限状态与快捷操作。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    await privilegeEngine.refresh();
    if (mounted) setState(() => _loading = false);
  }

  /// 在异步操作后安全弹出提示：先捕获 messenger，再检查 mounted。
  void _toast(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final s = privilegeEngine.status;
    final cs = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 4, bottom: 24),
        children: [
          _buildHeader(context, cs),
          const SizedBox(height: 8),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('权限状态', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 4),
          PermCard(
            title: 'Root (su)',
            subtitle: s.rootAvailable ? '已获取 root 权限' : '未检测到 root / 未授权',
            granted: s.rootAvailable,
            icon: Icons.shield_outlined,
            actionLabel: s.rootAvailable ? '测试' : '授权',
            onAction: () async {
              if (!s.rootAvailable) {
                await privilegeEngine.requestRoot();
              } else {
                final r = await privilegeEngine.exec('id');
                _toast(r.stdout.trim().isEmpty ? r.stderr : r.stdout.trim());
              }
              _refresh();
            },
          ),
          PermCard(
            title: 'Shizuku',
            subtitle: !s.shizukuInstalled
                ? '未安装 / 未运行'
                : (!s.shizukuBinderAlive
                    ? 'Binder 未连接'
                    : (s.shizukuGranted ? '已授权（自定义 API）' : '已连接，等待授权')),
            granted: s.shizukuGranted,
            icon: Icons.api_outlined,
            actionLabel: s.shizukuGranted ? '测试' : '授权',
            onAction: () async {
              if (!s.shizukuGranted) {
                await privilegeEngine.requestShizuku();
              } else {
                final r = await privilegeEngine.exec('id', mode: PrivilegeMode.shizuku);
                _toast(r.stdout.trim().isEmpty ? r.stderr : r.stdout.trim());
              }
              _refresh();
            },
          ),
          PermCard(
            title: '设备管理员',
            subtitle: s.adminActive ? '已激活' : '未激活',
            granted: s.adminActive,
            icon: Icons.admin_panel_settings_outlined,
            actionLabel: s.adminActive ? '状态' : '激活',
            onAction: () async {
              if (!s.adminActive) {
                await privilegeEngine.requestAdmin();
              }
              _refresh();
            },
          ),
          PermCard(
            title: '悬浮窗权限',
            subtitle: s.overlayGranted ? '已授予' : '未授予',
            granted: s.overlayGranted,
            icon: Icons.picture_in_picture_alt_outlined,
            actionLabel: s.overlayGranted ? null : '授予',
            onAction: s.overlayGranted ? null : () async {
              await privilegeEngine.requestOverlayPermission();
              _refresh();
            },
          ),
          PermCard(
            title: '无障碍服务',
            subtitle: s.accessibilityEnabled ? '已启用' : '未启用',
            granted: s.accessibilityEnabled,
            icon: Icons.accessibility_new_outlined,
            actionLabel: s.accessibilityEnabled ? null : '开启',
            onAction: s.accessibilityEnabled ? null : () async {
              await privilegeEngine.openAccessibilitySettings();
            },
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('快捷操作', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 4),
          _buildQuickActions(context, cs),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ColorScheme cs) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: [cs.primary, cs.primary.withValues(alpha: 0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '落·卓理',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  '当前通道：${_modeLabel(privilegeEngine.preferredMode)}',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          Icon(Icons.verified_user_outlined, color: Colors.white.withValues(alpha: 0.9), size: 44),
        ],
      ),
    );
  }

  String _modeLabel(PrivilegeMode m) {
    switch (m) {
      case PrivilegeMode.root:
        return 'Root';
      case PrivilegeMode.shizuku:
        return 'Shizuku';
      case PrivilegeMode.shell:
        return 'Shell';
    }
  }
  Widget _buildQuickActions(BuildContext context, ColorScheme cs) {
    final actions = <(String, IconData, VoidCallback)>[
      ('重启', Icons.restart_alt, () => _run('reboot')),
      ('软重启', Icons.refresh, () => _run('setprop ctl.restart zygote')),
      ('锁屏', Icons.lock_outline, () async {
        final ok = await privilegeEngine.exec('input keyevent 26');
        _toast(ok.isSuccess ? '已发送锁屏指令' : '失败：${ok.stderr}');
      }),
      ('截图', Icons.screenshot_outlined, () => _run('screencap -p /sdcard/luo_screen.png')),
      ('查看 selinux', Icons.gpp_good_outlined, () => _run('getenforce')),
      ('内存信息', Icons.memory_outlined, () => _run('cat /proc/meminfo | head -3')),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.25,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: actions
          .map((a) => _QuickAction(label: a.$1, icon: a.$2, onTap: a.$3))
          .toList(),
    );
  }

  Future<void> _run(String cmd) async {
    final r = await privilegeEngine.exec(cmd);
    _toast(r.isSuccess ? '已执行：$cmd' : '失败：${r.stderr.trim()}');
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.primary.withValues(alpha: 0.18)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: cs.primary),
            const SizedBox(height: 6),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
