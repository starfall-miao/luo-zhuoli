import 'package:flutter/material.dart';

import '../service_locator.dart';
import '../theme/app_theme.dart';
import '../tools/env_check_tool.dart';
import '../tools/file_tools.dart';
import '../tools/magisk_tools.dart';
import '../tools/scene_tools.dart';
import 'pages/apps_page.dart';
import 'pages/device_admin_page.dart';
import 'pages/device_info_page.dart';
import 'pages/more_page.dart';
import 'pages/settings_page.dart';
import 'pages/shizuku_settings_page.dart';
import 'pages/terminal_page.dart';
import 'pages/tool_search_page.dart';
import 'pages/tools_page.dart';
import 'widgets/app_ui.dart';

/// 主外壳：工具优先的五标签导航（工具 / 应用 / 终端 / 设备 / 更多）。
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  static const _titles = ['工具箱', '应用管理', '终端', '设备信息', '更多'];

  static const _destinations = <AppDockDestination>[
    AppDockDestination(Icons.handyman_outlined, Icons.handyman_rounded, '工具'),
    AppDockDestination(Icons.apps_outlined, Icons.apps_rounded, '应用'),
    AppDockDestination(Icons.terminal_outlined, Icons.terminal_rounded, '终端'),
    AppDockDestination(Icons.phone_android_outlined, Icons.phone_android_rounded, '设备'),
    AppDockDestination(Icons.more_horiz_outlined, Icons.more_horiz_rounded, '更多'),
  ];

  /// 首次访问才创建页面，之后由 IndexedStack 保留状态（不丢失输入与滚动位置）。
  final List<Widget?> _built = List<Widget?>.filled(5, null);

  @override
  void initState() {
    super.initState();
    privilegeEngine.refresh();
  }

  Widget _page(int i) {
    return _built[i] ??= switch (i) {
      0 => const ToolsPage(),
      1 => const AppsPage(),
      2 => const TerminalPage(),
      3 => const DeviceInfoPage(),
      _ => const MorePage(),
    };
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (ctx) => IconButton(
            tooltip: '菜单',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            tooltip: '搜索全部工具',
            onPressed: () => _push(const ToolSearchPage()),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: '设置',
            onPressed: () => _push(const SettingsPage()),
          ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: _buildDrawer(context),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: SizedBox.expand(
            child: IndexedStack(
              sizing: StackFit.expand,
              index: _index,
              children: [
                for (var i = 0; i < _destinations.length; i++)
                  (i == _index || _built[i] != null) ? _page(i) : const SizedBox.shrink(),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: AppDock(
            destinations: _destinations,
            selectedIndex: _index,
            onSelected: (i) => setState(() => _index = i),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final entries = <(String, IconData, Widget)>[
      ('文件管理器', Icons.folder_outlined, const FileManagerPage()),
      ('情景模式', Icons.auto_awesome_outlined, const SceneToolPage()),
      ('环境检测', Icons.travel_explore_outlined, const EnvCheckToolPage()),
      ('Shizuku 策略', Icons.api_outlined, Scaffold(
        appBar: AppBar(title: const Text('Shizuku 策略')),
        body: const ShizukuSettingsPage(),
      )),
      ('设备管理员', Icons.admin_panel_settings_outlined, const DeviceAdminPage()),
      ('Magisk 模块', Icons.extension_outlined, const MagiskModulesPage()),
      ('logcat 日志', Icons.receipt_long_outlined, const LogcatPage()),
      ('设置', Icons.settings_outlined, const SettingsPage()),
    ];
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(Icons.handyman_rounded, color: cs.primary, size: 26),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '落·卓理',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text('安卓高级权限管理器', style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(
                '快捷入口',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(e.$2, size: 18, color: cs.primary),
                  ),
                  title: Text(e.$1, style: const TextStyle(fontWeight: FontWeight.w600)),
                  trailing: Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
                  onTap: () {
                    Navigator.of(context).pop();
                    _push(e.$3);
                  },
                ),
              ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Divider(color: AppSurface.border(cs)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Text(
                '落·卓理 · 开源 GPL-3.0',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
