import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 电池优化白名单（Doze allowlist）管理：查看、移出、为应用加入白名单。
class BatteryManageToolPage extends StatefulWidget {
  const BatteryManageToolPage({super.key});

  @override
  State<BatteryManageToolPage> createState() => _BatteryManageToolPageState();
}

class _BatteryManageToolPageState extends State<BatteryManageToolPage> {
  List<String> _whitelist = [];
  List<Map<Object?, Object?>> _apps = [];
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
    final wl = await nativeBridge.getBatteryWhitelist();
    final apps = await nativeBridge.getInstalledApps();
    apps.sort((a, b) => '${a['appName']}'.toLowerCase().compareTo('${b['appName']}'.toLowerCase()));
    if (!mounted) return;
    setState(() {
      _whitelist = wl;
      _apps = apps;
      _loading = false;
    });
  }

  Future<void> _set(String pkg, bool allow) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await nativeBridge.setBatteryWhitelist(pkg, allow);
    if (!mounted) return;
    setState(() => _busy = false);
    toolToast(context, ok ? (allow ? '已加入白名单' : '已移出白名单') : '操作失败（需要 root / Shizuku）');
    if (ok) await _load();
  }

  String _appName(String pkg) {
    for (final a in _apps) {
      if ('${a['packageName']}' == pkg) return '${a['appName']}';
    }
    return pkg;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _query.toLowerCase();
    final candidates = _apps
        .where((a) => !_whitelist.contains('${a['packageName']}'))
        .where((a) => q.isEmpty || '${a['appName']}'.toLowerCase().contains(q) || '${a['packageName']}'.toLowerCase().contains(q))
        .take(60)
        .toList();
    return ToolScaffold(
      title: '电池优化白名单',
      actions: [IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading || _busy ? null : _load)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (_busy) const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                  child: Text(
                    '白名单（Doze allowlist）中的应用不受电池优化限制，后台更不容易被系统休眠/杀死。列表通过 dumpsys deviceidle whitelist 读取，需要 root 或 Shizuku。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                SectionLabel('已在白名单（${_whitelist.length}）'),
                if (_whitelist.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: Text('（未读取到白名单，可能缺少 root / Shizuku 权限）', style: TextStyle(color: cs.onSurfaceVariant)),
                  )
                else
                  for (final pkg in _whitelist)
                    Card(
                      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                      child: ListTile(
                        dense: true,
                        leading: Icon(Icons.battery_charging_full, color: cs.primary, size: 20),
                        title: Text(_appName(pkg), maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(pkg, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                        trailing: IconButton(
                          tooltip: '移出白名单',
                          icon: Icon(Icons.remove_circle_outline, color: cs.error),
                          onPressed: () => _set(pkg, false),
                        ),
                      ),
                    ),
                const SizedBox(height: 8),
                const SectionLabel('添加到白名单'),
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
                if (candidates.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                    child: Text('没有可添加的应用', style: TextStyle(color: cs.onSurfaceVariant)),
                  )
                else
                  for (final a in candidates)
                    ListTile(
                      dense: true,
                      leading: Icon(Icons.apps_outlined, size: 20, color: cs.onSurfaceVariant),
                      title: Text('${a['appName']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${a['packageName']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                      trailing: IconButton(
                        tooltip: '加入白名单',
                        icon: Icon(Icons.add_circle_outline, color: cs.primary),
                        onPressed: () => _set('${a['packageName']}', true),
                      ),
                    ),
              ],
            ),
    );
  }
}
