import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 应用权限管理：查看某应用已请求的权限及其授予状态，可授予 / 撤销。
class AppPermissionToolPage extends StatefulWidget {
  const AppPermissionToolPage({super.key});

  @override
  State<AppPermissionToolPage> createState() => _AppPermissionToolPageState();
}

class _AppPermissionToolPageState extends State<AppPermissionToolPage> {
  List<Map<Object?, Object?>> _apps = [];
  bool _loading = true;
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
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final list = _apps
        .where((a) => q.isEmpty || '${a['appName']}'.toLowerCase().contains(q) || '${a['packageName']}'.toLowerCase().contains(q))
        .toList();
    return ToolScaffold(
      title: '权限管理',
      actions: [IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load)],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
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
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final a = list[i];
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.verified_user_outlined),
                    title: Text('${a['appName']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${a['packageName']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _AppPermissionDetailPage(
                        packageName: '${a['packageName']}',
                        appName: '${a['appName']}',
                      ),
                    )),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _AppPermissionDetailPage extends StatefulWidget {
  const _AppPermissionDetailPage({required this.packageName, required this.appName});

  final String packageName;
  final String appName;

  @override
  State<_AppPermissionDetailPage> createState() => _AppPermissionDetailPageState();
}

class _AppPermissionDetailPageState extends State<_AppPermissionDetailPage> {
  List<Map<String, Object?>> _perms = [];
  bool _loading = true;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final perms = await nativeBridge.getAppPermissionStates(widget.packageName);
    perms.sort((a, b) {
      final ga = a['granted'] == true ? 0 : 1;
      final gb = b['granted'] == true ? 0 : 1;
      return ga.compareTo(gb) != 0 ? ga.compareTo(gb) : '${a['permission']}'.compareTo('${b['permission']}');
    });
    if (!mounted) return;
    setState(() {
      _perms = perms;
      _loading = false;
    });
  }

  Future<void> _toggle(Map<String, Object?> p, bool grant) async {
    final perm = '${p['permission']}';
    final ok = grant
        ? await nativeBridge.grantPermission(widget.packageName, perm)
        : await nativeBridge.revokePermission(widget.packageName, perm);
    if (!mounted) return;
    toolToast(context, ok ? (grant ? '已授予' : '已撤销') : '操作失败（需要 root / Shizuku；普通权限无法单独撤销）');
    if (ok) await _load();
  }

  String _short(String perm) => perm.replaceFirst('android.permission.', '');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final grantedCount = _perms.where((p) => p['granted'] == true).length;
    final filtered = _perms.where((p) {
      if (_filter == 'granted') return p['granted'] == true;
      if (_filter == 'denied') return p['granted'] != true;
      return true;
    }).toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.appName)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                  child: Text(
                    '${widget.packageName}\n已授予 $grantedCount / ${_perms.length} 项（共 ${_perms.length} 个已请求权限）',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'all', label: Text('全部')),
                      ButtonSegment(value: 'granted', label: Text('已授予')),
                      ButtonSegment(value: 'denied', label: Text('未授予')),
                    ],
                    selected: {_filter},
                    onSelectionChanged: (s) => setState(() => _filter = s.first),
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(child: Text('没有匹配的权限'))
                      : ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final p = filtered[i];
                            final granted = p['granted'] == true;
                            return ListTile(
                              dense: true,
                              leading: Icon(
                                granted ? Icons.check_circle : Icons.cancel_outlined,
                                color: granted ? cs.primary : cs.error,
                              ),
                              title: Text(_short('${p['permission']}'), style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text('${p['permission']}', style: const TextStyle(fontFamily: 'monospace', fontSize: 10.5)),
                              trailing: granted
                                  ? TextButton(
                                      onPressed: () => _toggle(p, false),
                                      child: const Text('撤销'),
                                    )
                                  : TextButton(
                                      onPressed: () => _toggle(p, true),
                                      child: const Text('授予'),
                                    ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
