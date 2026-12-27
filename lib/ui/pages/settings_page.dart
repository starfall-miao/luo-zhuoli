import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/models.dart';
import '../../service_locator.dart';
import '../../services/settings_service.dart';
import '../../theme/theme_skins.dart';

/// 设置页：外观（主题模式 / 皮肤）、权限通道、关于。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const String appVersion = '1.3.0+5';

  ThemeMode _themeMode = gThemeMode.value;
  String _skinId = gSkinId.value;
  PrivilegeMode _privilegeMode = privilegeEngine.preferredMode;

  Future<void> _persist(Future<void> Function(SettingsService s) action) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await action(SettingsService(prefs));
    } catch (_) {
      // 测试环境无 SharedPreferences：忽略持久化失败
    }
  }

  void _setThemeMode(ThemeMode m) {
    setState(() => _themeMode = m);
    gThemeMode.value = m;
    _persist((s) => s.setThemeMode(m));
  }

  void _setSkin(String id) {
    setState(() => _skinId = id);
    gSkinId.value = id;
    _persist((s) => s.setSkinId(id));
  }

  void _setPrivilegeMode(PrivilegeMode m) {
    setState(() => _privilegeMode = m);
    privilegeEngine.preferredMode = m;
    gPreferredMode = m;
    _persist((s) => s.setPreferredMode(m));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _sectionTitle(context, '外观'),
          Card(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('主题模式', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(value: ThemeMode.system, label: Text('跟随系统'), icon: Icon(Icons.brightness_auto_outlined)),
                        ButtonSegment(value: ThemeMode.light, label: Text('浅色'), icon: Icon(Icons.light_mode_outlined)),
                        ButtonSegment(value: ThemeMode.dark, label: Text('深色'), icon: Icon(Icons.dark_mode_outlined)),
                      ],
                      selected: {_themeMode},
                      onSelectionChanged: (s) => _setThemeMode(s.first),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('主题皮肤', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final skin in themeSkins)
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _setSkin(skin.id),
                          child: Container(
                            width: 74,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _skinId == skin.id ? cs.primary : cs.outlineVariant,
                                width: _skinId == skin.id ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(color: skin.seed, shape: BoxShape.circle),
                                  child: _skinId == skin.id
                                      ? const Icon(Icons.check, color: Colors.white, size: 20)
                                      : null,
                                ),
                                const SizedBox(height: 6),
                                Text(skin.name, style: const TextStyle(fontSize: 11.5), textAlign: TextAlign.center),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('选择皮肤后整个界面的 Material 3 配色会立即变化。', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
          _sectionTitle(context, '权限通道'),
          Card(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<PrivilegeMode>(
                      segments: const [
                        ButtonSegment(value: PrivilegeMode.root, label: Text('Root'), icon: Icon(Icons.admin_panel_settings_outlined)),
                        ButtonSegment(value: PrivilegeMode.shizuku, label: Text('Shizuku'), icon: Icon(Icons.api_outlined)),
                        ButtonSegment(value: PrivilegeMode.shell, label: Text('Shell'), icon: Icon(Icons.terminal_outlined)),
                      ],
                      selected: {_privilegeMode},
                      onSelectionChanged: (s) => _setPrivilegeMode(s.first),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '应用管理、模块、系统工具等特权操作优先走所选通道；不可用时自动回退。具体 Shizuku 策略可在侧栏「Shizuku」页调整。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          _sectionTitle(context, '关于'),
          Card(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.handyman_outlined, color: cs.primary),
                  title: const Text('落·卓理'),
                  subtitle: const Text('专业安卓高级权限管理器'),
                  trailing: const Text(appVersion, style: TextStyle(fontFamily: 'monospace')),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.code_outlined, color: cs.primary),
                  title: const Text('开源许可'),
                  subtitle: const Text('GPL-3.0 License'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.info_outline, color: cs.primary),
                  title: const Text('版本变更记录'),
                  subtitle: const Text('见仓库 CHANGELOG.md（GitHub Releases 同步附带）'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}
