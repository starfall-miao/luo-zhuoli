import 'package:flutter/material.dart';

import '../../tools/app_permission_tool.dart';
import '../../tools/env_check_tool.dart';
import '../../tools/file_tools.dart';
import '../../tools/magisk_tools.dart';
import '../../tools/permission_status_tool.dart';
import '../../tools/scene_tools.dart';
import '../widgets/app_ui.dart';
import 'device_admin_page.dart';
import 'settings_page.dart';
import 'shizuku_settings_page.dart';
import 'terminal_page.dart';

/// 「更多」页：把权限与提权、系统工具、设置入口收拢在一处，不再抢占首屏。
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(top: 2, bottom: 28),
      children: [
        const AppSectionTitle('权限与提权'),
        _tile(
          context,
          '权限状态总览',
          'Root / Shizuku / Stellar / Dhizuku / 管理员 / 无障碍 / 悬浮窗',
          Icons.shield_outlined,
          () => _push(context, const PermissionStatusToolPage()),
        ),
        _tile(
          context,
          '权限管理',
          '按应用授予或撤销权限',
          Icons.verified_user_outlined,
          () => _push(context, const AppPermissionToolPage()),
        ),
        _tile(
          context,
          'Shizuku / Stellar 策略',
          '自定义 API 与请求拦截层',
          Icons.api_outlined,
          () => _push(
            context,
            Scaffold(
              appBar: AppBar(title: const Text('Shizuku / Stellar 策略')),
              body: const ShizukuSettingsPage(),
            ),
          ),
        ),
        _tile(
          context,
          '设备管理员',
          '激活 / 锁屏 / 清除数据',
          Icons.admin_panel_settings_outlined,
          () => _push(context, const DeviceAdminPage()),
        ),
        const AppSectionTitle('应用与系统'),
        _tile(
          context,
          '文件管理器',
          '浏览 /system 与内部存储',
          Icons.folder_outlined,
          () => _push(context, const FileManagerPage()),
        ),
        _tile(
          context,
          '情景模式',
          '预置与自定义指令集',
          Icons.auto_awesome_outlined,
          () => _push(context, const SceneToolPage()),
        ),
        _tile(
          context,
          'Magisk 模块',
          '查看 / 开关 / 移除模块',
          Icons.extension_outlined,
          () => _push(context, const MagiskModulesPage()),
        ),
        _tile(
          context,
          'logcat 日志',
          '查看 / 过滤 / 清空日志',
          Icons.receipt_long_outlined,
          () => _push(context, const LogcatPage()),
        ),
        _tile(
          context,
          '终端',
          '多通道 shell',
          Icons.terminal_outlined,
          () => _push(
            context,
            Scaffold(
              appBar: AppBar(title: const Text('终端')),
              body: const TerminalPage(),
            ),
          ),
        ),
        _tile(
          context,
          '环境检测',
          'root / Magisk / Xposed / 模拟器',
          Icons.travel_explore_outlined,
          () => _push(context, const EnvCheckToolPage()),
        ),
        const AppSectionTitle('设置与关于'),
        _tile(
          context,
          '设置',
          '外观 / 权限通道 / 关于',
          Icons.settings_outlined,
          () => _push(context, const SettingsPage()),
        ),
        AppCard(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.handyman_rounded, color: cs.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('落·卓理', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(
                      'v1.5.0+8 · 开源 GPL-3.0 · 安卓高级权限管理器',
                      style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, String title, String subtitle, IconData icon, VoidCallback onTap) {
    final cs = Theme.of(context).colorScheme;
    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      radius: 18,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: cs.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 2),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        ],
      ),
    );
  }
}
