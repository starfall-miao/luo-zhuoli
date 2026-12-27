import 'package:flutter/material.dart';

import '../service_locator.dart';
import '../tools/env_check_tool.dart';
import '../tools/file_tools.dart';
import '../tools/magisk_tools.dart';
import '../tools/scene_tools.dart';
import 'pages/apps_page.dart';
import 'pages/device_admin_page.dart';
import 'pages/device_info_page.dart';
import 'pages/home_page.dart';
import 'pages/settings_page.dart';
import 'pages/shizuku_settings_page.dart';
import 'pages/terminal_page.dart';
import 'pages/tools_page.dart';

/// 主外壳：底部导航 + 侧边抽屉。
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  static const _titles = ['概览', '应用管理', '终端', '设备信息', '工具箱'];

  @override
  void initState() {
    super.initState();
    privilegeEngine.refresh();
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const HomePage(),
      const AppsPage(),
      const TerminalPage(),
      const DeviceInfoPage(),
      const ToolsPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: 'logcat 日志',
            onPressed: () => _push(const LogcatPage()),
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
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: KeyedSubtree(key: ValueKey(_index), child: pages[_index]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: '概览'),
          NavigationDestination(icon: Icon(Icons.apps_outlined), selectedIcon: Icon(Icons.apps), label: '应用'),
          NavigationDestination(icon: Icon(Icons.terminal_outlined), selectedIcon: Icon(Icons.terminal), label: '终端'),
          NavigationDestination(icon: Icon(Icons.phone_android_outlined), selectedIcon: Icon(Icons.phone_android), label: '设备'),
          NavigationDestination(icon: Icon(Icons.handyman_outlined), selectedIcon: Icon(Icons.handyman), label: '工具'),
        ],
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final entries = <(String, IconData, Widget)>[
      ('文件管理器', Icons.folder_outlined, const FileManagerPage()),
      ('情景模式', Icons.auto_awesome_outlined, const SceneToolPage()),
      ('环境检测', Icons.travel_explore_outlined, const EnvCheckToolPage()),
      ('Shizuku', Icons.api_outlined, const ShizukuSettingsPage()),
      ('设备管理员', Icons.admin_panel_settings_outlined, const DeviceAdminPage()),
      ('Magisk 模块', Icons.extension_outlined, const MagiskModulesPage()),
      ('logcat 日志', Icons.receipt_long_outlined, const LogcatPage()),
      ('设置', Icons.settings_outlined, const SettingsPage()),
    ];
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('落·卓理', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('安卓高级权限管理器', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            const Divider(),
            ...entries.map((e) => ListTile(
                  leading: Icon(e.$2),
                  title: Text(e.$1),
                  onTap: () {
                    Navigator.of(context).pop();
                    _push(e.$3);
                  },
                )),
          ],
        ),
      ),
    );
  }
}
