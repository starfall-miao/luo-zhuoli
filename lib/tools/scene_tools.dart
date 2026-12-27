import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 情景模式：一组预置 + 用户自定义的 shell 指令集，一键切换设备状态。
class SceneToolPage extends StatefulWidget {
  const SceneToolPage({super.key});

  @override
  State<SceneToolPage> createState() => _SceneToolPageState();
}

class _SceneToolPageState extends State<SceneToolPage> {
  static const _prefsKey = 'luo_custom_scenes';

  final List<_Scene> _custom = [];
  bool _loading = true;
  String _applying = '';

  static const _presets = <_Scene>[
    _Scene(
      '标准模式',
      '恢复动画与默认省电设置',
      Icons.restore,
      [
        'settings put global low_power 0',
        'settings put global animator_duration_scale 1.0',
        'settings put global transition_animation_scale 1.0',
        'settings put global window_animation_scale 1.0',
      ],
    ),
    _Scene(
      '省电模式',
      '开启低电量模式，缩短息屏时间',
      Icons.battery_saver,
      [
        'settings put global low_power 1',
        'settings put system screen_off_timeout 30000',
      ],
    ),
    _Scene(
      '游戏模式',
      '关闭动画、高性能调度（需 root）',
      Icons.sports_esports,
      [
        'settings put global low_power 0',
        'settings put global animator_duration_scale 0',
        'settings put global transition_animation_scale 0',
        'settings put global window_animation_scale 0',
        'cmd game mode performance',
      ],
    ),
    _Scene(
      '睡眠模式',
      '开启勿扰、延长息屏时间',
      Icons.bedtime,
      [
        'settings put global low_power 1',
        'settings put global zen_mode 1',
        'settings put system screen_off_timeout 60000',
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadCustom();
  }

  Future<void> _loadCustom() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<Object?>;
        _custom
          ..clear()
          ..addAll(list.whereType<Map<Object?, Object?>>().map((m) => _Scene(
                '${m['name'] ?? '自定义'}',
                '${m['desc'] ?? ''}',
                Icons.tune,
                (m['commands'] is List)
                    ? (m['commands'] as List).map((e) => e.toString()).toList()
                    : <String>[],
              )));
      }
    } catch (_) {
      // 忽略损坏的本地数据
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveCustom() async {
    final prefs = await SharedPreferences.getInstance();
    final data = [
      for (final s in _custom) {'name': s.name, 'desc': s.desc, 'commands': s.commands},
    ];
    await prefs.setString(_prefsKey, jsonEncode(data));
  }

  Future<void> _apply(_Scene scene) async {
    if (_applying.isNotEmpty) return;
    setState(() => _applying = scene.name);
    var ok = 0;
    final failures = <String>[];
    for (final cmd in scene.commands) {
      final r = await nativeBridge.runShell(cmd, useRoot: true);
      if (r['exitCode'] == '0') {
        ok++;
      } else {
        failures.add('${r['stderr'] ?? ''}'.trim());
      }
    }
    if (!mounted) return;
    setState(() => _applying = '');
    toolToast(context, '已应用 ${scene.name}：$ok/${scene.commands.length} 条成功${failures.isNotEmpty ? '，部分失败' : ''}');
  }

  Future<void> _addCustom() async {
    final name = TextEditingController();
    final desc = TextEditingController();
    final commands = TextEditingController(text: 'settings put global animator_duration_scale 1.0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建情景模式'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: '名称')),
              TextField(controller: desc, decoration: const InputDecoration(labelText: '描述（可选）')),
              TextField(
                controller: commands,
                maxLines: 5,
                decoration: const InputDecoration(labelText: '指令（每行一条）', alignLabelWithHint: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('保存')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final cmds = commands.text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (cmds.isEmpty) {
      if (mounted) toolToast(context, '至少填写一条指令');
      return;
    }
    setState(() => _custom.add(_Scene(name.text.trim(), desc.text.trim(), Icons.tune, cmds)));
    await _saveCustom();
  }

  Future<void> _deleteCustom(_Scene s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除「${s.name}」？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _custom.remove(s));
    await _saveCustom();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '情景模式',
      fab: FloatingActionButton.extended(
        onPressed: _addCustom,
        icon: const Icon(Icons.add),
        label: const Text('新建'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                const SectionLabel('预置模式'),
                for (final s in _presets) _sceneCard(context, s, cs, deletable: false),
                if (_custom.isNotEmpty) const SectionLabel('自定义模式'),
                for (final s in _custom) _sceneCard(context, s, cs, deletable: true),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Text('应用情景会以 root 依次执行对应指令；部分设置可能需要 root 权限。'),
                ),
              ],
            ),
    );
  }

  Widget _sceneCard(BuildContext context, _Scene s, ColorScheme cs, {required bool deletable}) {
    final busy = _applying == s.name;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(s.icon, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (s.desc.isNotEmpty)
                        Text(s.desc, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                if (deletable)
                  IconButton(
                    tooltip: '删除',
                    icon: Icon(Icons.delete_outline, color: cs.error),
                    onPressed: () => _deleteCustom(s),
                  ),
                FilledButton.tonal(
                  onPressed: busy ? null : () => _apply(s),
                  child: busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('应用'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 6),
                title: Text('指令 ×${s.commands.length}', style: Theme.of(context).textTheme.bodySmall),
                children: [
                  for (final cmd in s.commands)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: SelectableText(
                        cmd,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Scene {
  const _Scene(this.name, this.desc, this.icon, this.commands);

  final String name;
  final String desc;
  final IconData icon;
  final List<String> commands;
}
