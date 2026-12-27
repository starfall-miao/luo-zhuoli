import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 应用管理增强工具集：冻结/停用、隐藏、组件查看、缓存清理、备份恢复。

Future<List<Map<Object?, Object?>>> _loadInstalledApps() async {
  final list = await nativeBridge.getInstalledApps();
  list.sort((a, b) => '${a['appName']}'.toLowerCase().compareTo('${b['appName']}'.toLowerCase()));
  return list;
}

String _label(Map<Object?, Object?> app) => '${app['appName']}';

String _pkg(Map<Object?, Object?> app) => '${app['packageName']}';

// ---------------------------------------------------------------------------
// 冻结 / 解冻（停用应用）
// ---------------------------------------------------------------------------

class AppFreezeToolPage extends StatefulWidget {
  const AppFreezeToolPage({super.key});

  @override
  State<AppFreezeToolPage> createState() => _AppFreezeToolPageState();
}

class _AppFreezeToolPageState extends State<AppFreezeToolPage> {
  List<Map<Object?, Object?>> _apps = [];
  bool _loading = true;
  bool _onlyDisabled = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final apps = await _loadInstalledApps();
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
  }

  List<Map<Object?, Object?>> get _filtered {
    final q = _query.toLowerCase();
    return _apps.where((a) {
      if (_onlyDisabled && a['isDisabled'] != true) return false;
      if (q.isEmpty) return true;
      return _label(a).toLowerCase().contains(q) || _pkg(a).toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _toggle(Map<Object?, Object?> app, bool enable) async {
    final pkg = _pkg(app);
    final ok = await nativeBridge.enableDisableApp(pkg, enable);
    if (!mounted) return;
    toolToast(context, ok ? (enable ? '已解冻 ${_label(app)}' : '已冻结 ${_label(app)}') : '操作失败（需要 root / Shizuku）');
    if (ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = _filtered;
    return ToolScaffold(
      title: '冻结与停用',
      actions: [IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load)],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('仅看已冻结'),
                  selected: _onlyDisabled,
                  onSelected: (v) => setState(() => _onlyDisabled = v),
                ),
                const Spacer(),
                Text('${list.length} / ${_apps.length}', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          if (_onlyDisabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
              child: Text(
                '冻结 = pm disable-user，应用会被停用但保留数据。冻结大量系统应用可能导致无法开机，请谨慎操作。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : list.isEmpty
                    ? Center(child: Text(_onlyDisabled ? '没有已冻结的应用' : '没有匹配应用'))
                    : ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (_, i) {
                          final a = list[i];
                          final enabled = a['isDisabled'] != true;
                          return ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              backgroundColor: cs.primary.withValues(alpha: 0.12),
                              child: Text(
                                _label(a).isEmpty ? '?' : _label(a).substring(0, 1),
                                style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700),
                              ),
                            ),
                            title: Text(_label(a), maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                              '${_pkg(a)}${a['isSystem'] == true ? ' · 系统应用' : ''} · ${enabled ? '已启用' : '已冻结'}',
                              style: const TextStyle(fontSize: 11),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Switch(
                              value: enabled,
                              onChanged: (v) => _toggle(a, v),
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

// ---------------------------------------------------------------------------
// 隐藏应用
// ---------------------------------------------------------------------------

class AppHideToolPage extends StatefulWidget {
  const AppHideToolPage({super.key});

  @override
  State<AppHideToolPage> createState() => _AppHideToolPageState();
}

class _AppHideToolPageState extends State<AppHideToolPage> {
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
    final apps = await _loadInstalledApps();
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
  }

  String _quote(String s) => "'${s.replaceAll("'", "'\\''")}'";

  Future<String?> _hiddenState(String pkg) async {
    final r = await nativeBridge.runShell(
      "dumpsys package ${_quote(pkg)} 2>/dev/null | grep -m1 -o 'hidden=[a-z]*'",
      useRoot: true,
    );
    final out = (r['stdout'] ?? '').trim();
    if (out.isEmpty) return null;
    return out;
  }

  Future<void> _onTap(Map<Object?, Object?> app) async {
    final pkg = _pkg(app);
    final state = await _hiddenState(pkg);
    if (!mounted) return;
    final hidden = state == 'hidden=true';
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_label(app)),
        content: Text(
          '$pkg\n\n当前状态：${state == null ? '未知（需要 root 读取）' : hidden ? '已隐藏' : '未隐藏'}\n\n'
          '隐藏（pm hide）后应用将从桌面/应用列表消失，但组件仍可能被系统唤起；取消隐藏可恢复。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('返回')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, hidden ? 'unhide' : 'hide'),
            child: Text(hidden ? '取消隐藏' : '隐藏'),
          ),
        ],
      ),
    );
    if (action == null) return;
    final hide = action == 'hide';
    final ok = await nativeBridge.setAppHidden(pkg, hide);
    if (!mounted) return;
    toolToast(context, ok ? (hide ? '已隐藏 ${_label(app)}' : '已取消隐藏') : '操作失败（需要 root / Shizuku）');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _query.toLowerCase();
    final list = _apps
        .where((a) => q.isEmpty || _label(a).toLowerCase().contains(q) || _pkg(a).toLowerCase().contains(q))
        .toList();
    return ToolScaffold(
      title: '隐藏应用',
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
                    leading: Icon(Icons.visibility_off_outlined, color: cs.onSurfaceVariant),
                    title: Text(_label(a), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(_pkg(a), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _onTap(a),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 组件查看
// ---------------------------------------------------------------------------

class AppComponentsToolPage extends StatefulWidget {
  const AppComponentsToolPage({super.key});

  @override
  State<AppComponentsToolPage> createState() => _AppComponentsToolPageState();
}

class _AppComponentsToolPageState extends State<AppComponentsToolPage> {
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
    final apps = await _loadInstalledApps();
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
        .where((a) => q.isEmpty || _label(a).toLowerCase().contains(q) || _pkg(a).toLowerCase().contains(q))
        .toList();
    return ToolScaffold(
      title: '组件查看',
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
                    title: Text(_label(a), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(_pkg(a), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _ComponentsDetailPage(packageName: _pkg(a), appName: _label(a)),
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

class _ComponentsDetailPage extends StatefulWidget {
  const _ComponentsDetailPage({required this.packageName, required this.appName});

  final String packageName;
  final String appName;

  @override
  State<_ComponentsDetailPage> createState() => _ComponentsDetailPageState();
}

class _ComponentsDetailPageState extends State<_ComponentsDetailPage> {
  Map<String, List<String>>? _components;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await nativeBridge.getAppComponents(widget.packageName);
    if (!mounted) return;
    setState(() {
      _components = c;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = _components;
    return Scaffold(
      appBar: AppBar(title: Text(widget.appName)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : c == null
              ? const Center(child: Text('读取失败'))
              : ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Text(widget.packageName, style: TextStyle(fontFamily: 'monospace', color: cs.onSurfaceVariant, fontSize: 12)),
                    ),
                    _section(context, 'Activity', Icons.widgets_outlined, c['activities'] ?? const []),
                    _section(context, 'Service', Icons.settings_applications_outlined, c['services'] ?? const []),
                    _section(context, 'BroadcastReceiver', Icons.campaign_outlined, c['receivers'] ?? const []),
                    _section(context, 'ContentProvider', Icons.storage_outlined, c['providers'] ?? const []),
                  ],
                ),
    );
  }

  Widget _section(BuildContext context, String title, IconData icon, List<String> items) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Icon(icon, color: cs.primary),
          title: Text('$title（${items.length}）', style: const TextStyle(fontWeight: FontWeight.w700)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          children: items.isEmpty
              ? [const Align(alignment: Alignment.centerLeft, child: Text('（无）'))]
              : [
                  for (final name in items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: SelectableText(name, style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
                        ],
                      ),
                    ),
                ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 缓存清理
// ---------------------------------------------------------------------------

class AppCacheToolPage extends StatefulWidget {
  const AppCacheToolPage({super.key});

  @override
  State<AppCacheToolPage> createState() => _AppCacheToolPageState();
}

class _AppCacheToolPageState extends State<AppCacheToolPage> {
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
    final apps = await _loadInstalledApps();
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
  }

  Future<void> _clear(Map<Object?, Object?> app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('清理「${_label(app)}」缓存？'),
        content: Text('将执行 pm clear --cache-only ${_pkg(app)}，仅清除缓存目录，不会删除账号与数据。需要 root / Shizuku。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('清理')),
        ],
      ),
    );
    if (ok != true) return;
    final done = await nativeBridge.clearAppCache(_pkg(app));
    if (!mounted) return;
    toolToast(context, done ? '已清理缓存' : '清理失败（需要 root / Shizuku）');
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final list = _apps
        .where((a) => q.isEmpty || _label(a).toLowerCase().contains(q) || _pkg(a).toLowerCase().contains(q))
        .toList();
    return ToolScaffold(
      title: '缓存清理',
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
                    leading: const Icon(Icons.cleaning_services_outlined),
                    title: Text(_label(a), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(_pkg(a), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    trailing: FilledButton.tonal(
                      onPressed: () => _clear(a),
                      child: const Text('清理'),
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

// ---------------------------------------------------------------------------
// 应用备份 / 恢复
// ---------------------------------------------------------------------------

class AppBackupToolPage extends StatefulWidget {
  const AppBackupToolPage({super.key});

  @override
  State<AppBackupToolPage> createState() => _AppBackupToolPageState();
}

class _AppBackupToolPageState extends State<AppBackupToolPage> {
  List<Map<Object?, Object?>> _apps = [];
  bool _loading = true;
  String _query = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final apps = await _loadInstalledApps();
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
  }

  String _quote(String s) => "'${s.replaceAll("'", "'\\''")}'";

  Future<String> _backupDir() async {
    final root = await nativeBridge.getDefaultStorageRoot();
    return '$root/Download/luo_backups';
  }

  Future<void> _onTap(Map<Object?, Object?> app) async {
    if (_busy) return;
    final dir = await _backupDir();
    if (!mounted) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_label(app), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(_pkg(app), style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
                  const SizedBox(height: 6),
                  Text('备份目录：$dir', style: Theme.of(sheetCtx).textTheme.bodySmall),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.archive_outlined),
              title: const Text('备份应用数据'),
              subtitle: const Text('tar 打包 /data/data/<包名>（需 root）'),
              onTap: () => Navigator.pop(sheetCtx, 'backup'),
            ),
            ListTile(
              leading: const Icon(Icons.restore),
              title: const Text('恢复应用数据'),
              subtitle: const Text('选择备份并覆盖当前数据（需 root，风险自负）'),
              onTap: () => Navigator.pop(sheetCtx, 'restore'),
            ),
          ],
        ),
      ),
    );
    if (action == 'backup') {
      await _backup(app, dir);
    } else if (action == 'restore') {
      await _restore(app, dir);
    }
  }

  Future<void> _backup(Map<Object?, Object?> app, String dir) async {
    final pkg = _pkg(app);
    final ts = DateTime.now().millisecondsSinceEpoch;
    final dest = '$dir/${pkg}_$ts.tar.gz';
    setState(() => _busy = true);
    await nativeBridge.runShell('mkdir -p ${_quote(dir)}');
    final r = await nativeBridge.runShell(
      "tar -czf ${_quote(dest)} -C /data/data ${_quote(pkg)}",
      useRoot: true,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    final ok = (r['exitCode'] ?? '-1') == '0';
    if (ok) {
      toolToast(context, '备份成功：${dest.split('/').last}');
    } else {
      toolToast(context, '备份失败（需要 root 且应用有私有数据）：${(r['stderr'] ?? '').trim()}');
    }
  }

  Future<List<String>> _listBackups(String pkg, String dir) async {
    final r = await nativeBridge.runShell(
      "ls -1 ${_quote(dir)} 2>/dev/null | grep '^${pkg}_' || true",
    );
    return (r['stdout'] ?? '')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList()
      ..sort((a, b) => b.compareTo(a));
  }

  Future<void> _restore(Map<Object?, Object?> app, String dir) async {
    final pkg = _pkg(app);
    setState(() => _busy = true);
    final backups = await _listBackups(pkg, dir);
    if (!mounted) return;
    setState(() => _busy = false);
    if (backups.isEmpty) {
      toolToast(context, '该应用暂无备份');
      return;
    }
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('选择「${_label(app)}」的备份'),
        children: [
          for (final f in backups)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, f),
              child: Text(f, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (chosen == null) return;
    if (!mounted) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认恢复？'),
        content: Text(
          '将强制停止「${_label(app)}」，清空其 /data/data 后从备份 $chosen 恢复，并重新设置属主与 SELinux 上下文。\n\n'
          '此操作不可逆，建议先备份当前数据。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('恢复'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _busy = true);
    final file = '$dir/$chosen';
    final cmd =
        "am force-stop ${_quote(pkg)}; rm -rf /data/data/$pkg/*; tar -xzf ${_quote(file)} -C /data/data "
        "&& chown -R \$(stat -c '%u:%g' /data/data/$pkg) /data/data/$pkg "
        "&& restorecon -R /data/data/$pkg";
    final r = await nativeBridge.runShell(cmd, useRoot: true);
    if (!mounted) return;
    setState(() => _busy = false);
    toolToast(context, (r['exitCode'] ?? '-1') == '0' ? '恢复完成，请重新打开应用' : '恢复失败：${(r['stderr'] ?? '').trim()}');
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final list = _apps
        .where((a) => q.isEmpty || _label(a).toLowerCase().contains(q) || _pkg(a).toLowerCase().contains(q))
        .toList();
    return ToolScaffold(
      title: '应用备份与恢复',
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
          if (_busy) const LinearProgressIndicator(),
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
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: Text(_label(a), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(_pkg(a), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _busy ? null : () => _onTap(a),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
