import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/models.dart';
import '../../service_locator.dart';
import '../../services/settings_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_skins.dart';
import '../widgets/app_ui.dart';

/// 设置页：外观（主题模式 / 皮肤 / 自定义主色 / 字体缩放）、权限通道、关于。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const String appVersion = '1.4.1+7';

  static const _customColors = <int>[
    0xFFEF4444, 0xFFF97316, 0xFFEAB308, 0xFF22C55E, 0xFF14B8A6, 0xFF0EA5E9,
    0xFF6366F1, 0xFF8B5CF6, 0xFFD946EF, 0xFFEC4899, 0xFF64748B, 0xFF0F172A,
  ];

  ThemeMode _themeMode = gThemeMode.value;
  String _skinId = gSkinId.value;
  int? _customSeed = gCustomSeed.value;
  double _textScale = gTextScale.value;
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
    setState(() {
      _skinId = id;
      _customSeed = null;
    });
    gSkinId.value = id;
    gCustomSeed.value = null;
    _persist((s) async {
      await s.setSkinId(id);
      await s.setCustomSeed(null);
    });
  }

  void _setCustomSeed(int? color) {
    setState(() => _customSeed = color);
    gCustomSeed.value = color;
    _persist((s) => s.setCustomSeed(color));
  }

  void _setTextScale(double v) {
    setState(() => _textScale = v);
    gTextScale.value = v;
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
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const AppSectionTitle('外观'),
          AppCard(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('主题模式', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('跟随系统'), icon: Icon(Icons.brightness_auto_outlined)),
                      ButtonSegment(value: ThemeMode.light, label: Text('浅色'), icon: Icon(Icons.light_mode_outlined)),
                      ButtonSegment(value: ThemeMode.dark, label: Text('深色'), icon: Icon(Icons.dark_mode_outlined)),
                    ],
                    selected: {_themeMode},
                    onSelectionChanged: (s) => _setThemeMode(s.first),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('主题皮肤', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final skin in themeSkins)
                      _SkinSwatch(
                        name: skin.name,
                        color: skin.seed,
                        selected: _customSeed == null && _skinId == skin.id,
                        onTap: () => _setSkin(skin.id),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Text('自定义主色', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    const Spacer(),
                    if (_customSeed != null)
                      TextButton(
                        onPressed: () => _setCustomSeed(null),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('恢复皮肤色', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final color in _customColors)
                      InkWell(
                        borderRadius: BorderRadius.circular(30),
                        onTap: () => _setCustomSeed(color),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Color(color),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _customSeed == color ? cs.onSurface : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: _customSeed == color
                              ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                              : null,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Text('字体缩放', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    const Spacer(),
                    Text('${(_textScale * 100).round()}%', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
                  ],
                ),
                Slider(
                  value: _textScale,
                  min: 0.85,
                  max: 1.2,
                  divisions: 7,
                  label: '${(_textScale * 100).round()}%',
                  onChanged: _setTextScale,
                  onChangeEnd: (v) => _persist((s) => s.setTextScale(v)),
                ),
              ],
            ),
          ),
          const AppSectionTitle('权限通道'),
          AppCard(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<PrivilegeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: PrivilegeMode.root, label: Text('Root'), icon: Icon(Icons.admin_panel_settings_outlined)),
                      ButtonSegment(value: PrivilegeMode.shizuku, label: Text('Shizuku'), icon: Icon(Icons.api_outlined)),
                      ButtonSegment(value: PrivilegeMode.shell, label: Text('Shell'), icon: Icon(Icons.terminal_outlined)),
                    ],
                    selected: {_privilegeMode},
                    onSelectionChanged: (s) => _setPrivilegeMode(s.first),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '应用管理、模块、系统工具等特权操作优先走所选通道；不可用时自动回退。具体 Shizuku 策略可在侧栏「Shizuku」页调整。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const AppSectionTitle('关于'),
          AppCard(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(Icons.handyman_rounded, color: cs.primary),
                  ),
                  title: const Text('落·卓理', style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('专业安卓高级权限管理器'),
                  trailing: Text(appVersion, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, fontSize: 12)),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.balance_outlined),
                  title: Text('开源许可'),
                  subtitle: Text('GPL-3.0 License'),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('版本变更记录'),
                  subtitle: Text('见仓库 CHANGELOG.md（GitHub Releases 同步附带）'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              '落·卓理 · 为玩机而生',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _SkinSwatch extends StatelessWidget {
  const _SkinSwatch({required this.name, required this.color, required this.selected, required this.onTap});

  final String name;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        width: 72,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: selected ? cs.primary.withValues(alpha: 0.08) : null,
          border: Border.all(
            color: selected ? cs.primary : AppSurface.border(cs),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: selected ? const Icon(Icons.check_rounded, color: Colors.white, size: 20) : null,
            ),
            const SizedBox(height: 6),
            Text(name, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
