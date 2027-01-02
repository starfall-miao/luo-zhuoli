import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 应用守护：通过 Doze 白名单 + 待机分组 + 后台运行 AppOps 保持应用常驻。
class AppGuardToolPage extends StatefulWidget {
  const AppGuardToolPage({super.key});

  @override
  State<AppGuardToolPage> createState() => _AppGuardToolPageState();
}

class _AppGuardToolPageState extends State<AppGuardToolPage> {
  static const _prefsKey = 'luo_guarded_apps';

  List<Map<Object?, Object?>> _apps = [];
  final Set<String> _guarded = {};
  bool _loading = true;
  bool _busy = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final apps = await nativeBridge.getInstalledApps();
    apps.sort((a, b) => '${a['appName']}'.toLowerCase().compareTo('${b['appName']}'.toLowerCase()));
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        _guarded.addAll((jsonDecode(raw) as List<Object?>).map((e) => e.toString()));
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(_guarded.toList()));
    } catch (_) {}
  }

  Future<void> _apply(String pkg, bool guard) async {
    final cmd = guard
        ? 'cmd deviceidle whitelist +$pkg; am set-standby-bucket $pkg active; '
            'cmd appops set $pkg RUN_IN_BACKGROUND allow; cmd appops set $pkg RUN_ANY_BACKGROUND allow'
        : 'cmd deviceidle whitelist -$pkg; '
            'cmd appops set $pkg RUN_IN_BACKGROUND default; cmd appops set $pkg RUN_ANY_BACKGROUND default';
    final r = await nativeBridge.runShell(cmd, useRoot: true);
    final ok = (r['exitCode'] ?? '-1') == '0';
    if (!mounted) return;
    toolToast(context, ok ? (guard ? '已开启守护' : '已取消守护') : '操作失败（需要 root / Shizuku）');
    if (ok) {
      setState(() {
        if (guard) {
          _guarded.add(pkg);
        } else {
          _guarded.remove(pkg);
        }
      });
      await _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _query.toLowerCase();
    final list = _apps
        .where((a) => q.isEmpty || '${a['appName']}'.toLowerCase().contains(q) || '${a['packageName']}'.toLowerCase().contains(q))
        .toList();
    final guardedApps = _apps.where((a) => _guarded.contains('${a['packageName']}')).toList();
    return ToolScaffold(
      title: '应用守护（${_guarded.length}）',
      actions: [IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Text('守护 = 加入 Doze 白名单 + 待机分组 active + 允许后台运行（AppOps），降低被系统冻结/杀死的概率。需要 root 或 Shizuku。'),
                ),
                if (guardedApps.isNotEmpty) ...[
                  const SectionLabel('已守护'),
                  for (final a in guardedApps)
                    Card(
                      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: ListTile(
                        dense: true,
                        leading: Icon(Icons.shield_rounded, color: cs.primary),
                        title: Text('${a['appName']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${a['packageName']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                        trailing: TextButton(
                          onPressed: _busy ? null : () => _apply('${a['packageName']}', false),
                          child: const Text('解除'),
                        ),
                      ),
                    ),
                ],
                const SectionLabel('选择要守护的应用'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: '搜索应用',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                for (final a in list.take(120))
                  SwitchListTile(
                    dense: true,
                    value: _guarded.contains('${a['packageName']}'),
                    onChanged: _busy
                        ? null
                        : (v) async {
                            setState(() => _busy = true);
                            await _apply('${a['packageName']}', v);
                            if (mounted) setState(() => _busy = false);
                          },
                    title: Text('${a['appName']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${a['packageName']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                  ),
              ],
            ),
    );
  }
}
