import 'dart:io';

import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 系统高级工具集：Magisk 模块 / hosts / build.prop / SELinux / logcat / 重启 / 内存清理。

// ---------------------------------------------------------------------------
// Magisk 模块
// ---------------------------------------------------------------------------

class MagiskModulesPage extends StatefulWidget {
  const MagiskModulesPage({super.key});

  @override
  State<MagiskModulesPage> createState() => _MagiskModulesPageState();
}

class _MagiskModulesPageState extends State<MagiskModulesPage> {
  List<Map<Object?, Object?>> _modules = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final modules = await nativeBridge.listMagiskModules();
    if (!mounted) return;
    setState(() {
      _modules = modules;
      _loading = false;
    });
  }

  Future<void> _toggle(Map<Object?, Object?> m, bool enabled) async {
    final ok = await nativeBridge.setMagiskModuleEnabled('${m['id']}', enabled);
    if (!mounted) return;
    toolToast(context, ok ? (enabled ? '已启用（重启后生效）' : '已禁用（重启后生效）') : '操作失败（需要 root）');
    if (ok) _load();
  }

  Future<void> _delete(Map<Object?, Object?> m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('移除模块「${m['name']}」？'),
        content: const Text('将在下次重启时移除该模块。此操作需要 root 权限。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final r = await nativeBridge.runShell('rm -rf /data/adb/modules/${m['id']}', useRoot: true);
    if (!mounted) return;
    toolToast(context, r['exitCode'] == '0' ? '已标记移除' : '失败：${r['stderr']}');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: 'Magisk 模块（${_modules.length}）',
      actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _modules.isEmpty
              ? const Center(child: Text('未发现 Magisk 模块（需要 root）'))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: _modules.length,
                  itemBuilder: (_, i) {
                    final m = _modules[i];
                    final enabled = m['enabled'] == true;
                    final removing = m['willBeRemovedOnReboot'] == true;
                    return Card(
                      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(enabled ? Icons.extension : Icons.extension_off_outlined, color: enabled ? cs.primary : cs.onSurfaceVariant),
                                const SizedBox(width: 8),
                                Expanded(child: Text('${m['name']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                                Switch(value: enabled, onChanged: (v) => _toggle(m, v)),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Text('${m['description']}', style: Theme.of(context).textTheme.bodySmall),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text('v${m['version']} · ${m['author']}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                                const Spacer(),
                                if (removing)
                                  Text('  重启后移除', style: TextStyle(color: cs.error, fontSize: 12)),
                                IconButton(icon: Icon(Icons.delete_outline, size: 20, color: cs.error), tooltip: '移除', onPressed: () => _delete(m)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// hosts 编辑
// ---------------------------------------------------------------------------

class HostsToolPage extends StatefulWidget {
  const HostsToolPage({super.key});

  @override
  State<HostsToolPage> createState() => _HostsToolPageState();
}

class _HostsToolPageState extends State<HostsToolPage> {
  final _editor = TextEditingController();
  bool _loading = true;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await nativeBridge.runShell('cat /etc/hosts', useRoot: true);
    if (!mounted) return;
    setState(() {
      _editor.text = r['stdout'] ?? '';
      _loading = false;
      _dirty = false;
    });
  }

  Future<void> _save() async {
    // 先写入应用可写的临时目录，再用 root 覆盖系统文件
    final tmp = File('${Directory.systemTemp.path}/luo_hosts');
    try {
      tmp.writeAsStringSync(_editor.text);
    } catch (_) {
      if (mounted) toolToast(context, '写入临时文件失败');
      return;
    }
    final r = await nativeBridge.runShell('cp ${tmp.path} /etc/hosts && chmod 644 /etc/hosts', useRoot: true);
    try {
      tmp.deleteSync();
    } catch (_) {}
    if (!mounted) return;
    if (r['exitCode'] == '0') {
      setState(() => _dirty = false);
      toolToast(context, '已保存并生效');
    } else {
      toolToast(context, '保存失败：${r['stderr']}');
    }
  }

  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: 'hosts 编辑器',
      actions: [
        IconButton(icon: const Icon(Icons.refresh), tooltip: '重新载入', onPressed: _loading ? null : _load),
        IconButton(icon: const Icon(Icons.save_outlined), tooltip: '保存（root）', onPressed: _loading || !_dirty ? null : _save),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Text('修改系统 hosts，保存需要 root。格式：IP 域名（# 开头为注释）', style: Theme.of(context).textTheme.bodySmall),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      controller: _editor,
                      maxLines: null,
                      expands: true,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                      decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                      onChanged: (_) {
                        if (!_dirty) setState(() => _dirty = true);
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// build.prop
// ---------------------------------------------------------------------------

class BuildPropPage extends StatefulWidget {
  const BuildPropPage({super.key});

  @override
  State<BuildPropPage> createState() => _BuildPropPageState();
}

class _BuildPropPageState extends State<BuildPropPage> {
  List<(String, String)> _props = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await nativeBridge.runShell('getprop');
    final list = <(String, String)>[];
    for (final line in (r['stdout'] ?? '').split('\n')) {
      final m = RegExp(r'^\[([^\]]+)\]: \[(.*)\]$').firstMatch(line.trim());
      if (m != null) list.add((m.group(1)!, m.group(2)!));
    }
    if (!mounted) return;
    setState(() {
      _props = list;
      _loading = false;
    });
  }

  Future<void> _edit(String key, String value) async {
    final ctrl = TextEditingController(text: value);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(key),
        content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: '新值（resetprop 语义）')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('设置')),
        ],
      ),
    );
    if (ok != true) return;
    final r = await nativeBridge.setProp(key, ctrl.text.trim());
    if (!mounted) return;
    toolToast(context, r ? '已设置（部分属性需重启生效）' : '设置失败（需要 root）');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _query.toLowerCase();
    final filtered = _props.where((p) => q.isEmpty || p.$1.toLowerCase().contains(q) || p.$2.toLowerCase().contains(q)).toList();
    return ToolScaffold(
      title: 'build.prop（${_props.length}）',
      actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load)],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: TextField(
              decoration: const InputDecoration(labelText: '搜索属性', prefixIcon: Icon(Icons.search), border: OutlineInputBorder(), isDense: true),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final (k, v) = filtered[i];
                      return ListTile(
                        dense: true,
                        title: Text(k, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
                        subtitle: Text(v.isEmpty ? '（空）' : v, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                        trailing: Icon(Icons.edit_outlined, size: 18, color: cs.primary),
                        onTap: () => _edit(k, v),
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
// SELinux
// ---------------------------------------------------------------------------

class SelinuxPage extends StatefulWidget {
  const SelinuxPage({super.key});

  @override
  State<SelinuxPage> createState() => _SelinuxPageState();
}

class _SelinuxPageState extends State<SelinuxPage> {
  String _status = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final r = await nativeBridge.runShell('getenforce', useRoot: true);
    if (!mounted) return;
    setState(() {
      _status = (r['stdout'] ?? r['stderr'] ?? '').trim();
      _loading = false;
    });
  }

  Future<void> _set(bool enforce) async {
    final target = enforce ? 'Enforcing' : 'Permissive';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('切换到 $target？'),
        content: Text(enforce ? 'Enforcing 是默认安全模式。' : 'Permissive 会放宽 SELinux 强制访问控制，仅记录不拦截。修改系统安全策略请谨慎。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确定')),
        ],
      ),
    );
    if (ok != true) return;
    final r = await nativeBridge.runShell('setenforce ${enforce ? 1 : 0}', useRoot: true);
    if (!mounted) return;
    toolToast(context, r['exitCode'] == '0' ? '已切换' : '切换失败：${r['stderr']}');
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enforcing = _status.toLowerCase() == 'enforcing';
    return ToolScaffold(
      title: 'SELinux',
      actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loading ? null : _refresh)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                const SizedBox(height: 20),
                Center(
                  child: Column(
                    children: [
                      Icon(enforcing ? Icons.gpp_good : Icons.gpp_bad, size: 72, color: enforcing ? cs.primary : cs.error),
                      const SizedBox(height: 8),
                      Text(_status.isEmpty ? '未知（无权限读取）' : _status, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
                const SectionLabel('切换模式'),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.gpp_good),
                        title: const Text('Enforcing（强制）'),
                        subtitle: const Text('默认的安全策略，违规访问将被拦截'),
                        trailing: enforcing ? Icon(Icons.check_circle, color: cs.primary) : null,
                        onTap: enforcing ? null : () => _set(true),
                      ),
                      ListTile(
                        leading: const Icon(Icons.gpp_bad),
                        title: const Text('Permissive（宽容）'),
                        subtitle: const Text('只记录违规不拦截，供调试使用'),
                        trailing: !enforcing ? Icon(Icons.check_circle, color: cs.error) : null,
                        onTap: enforcing ? () => _set(false) : null,
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Text('切换需要 root 权限；重启后恢复默认 Enforcing。'),
                ),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// logcat
// ---------------------------------------------------------------------------

class LogcatPage extends StatefulWidget {
  const LogcatPage({super.key});

  @override
  State<LogcatPage> createState() => _LogcatPageState();
}

class _LogcatPageState extends State<LogcatPage> {
  List<String> _lines = [];
  bool _loading = false;
  String _filter = '';

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await nativeBridge.runShell('logcat -d -v time -t 500', useRoot: true);
    if (!mounted) return;
    setState(() {
      _lines = (r['stdout'] ?? '').split('\n').where((l) => l.trim().isNotEmpty).toList();
      _loading = false;
    });
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空日志缓冲？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('清空')),
        ],
      ),
    );
    if (ok != true) return;
    await nativeBridge.runShell('logcat -c', useRoot: true);
    if (mounted) _load();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _filter.toLowerCase();
    final shown = _lines.where((l) => q.isEmpty || l.toLowerCase().contains(q)).toList();
    return ToolScaffold(
      title: 'logcat 日志',
      actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load),
        IconButton(icon: Icon(Icons.cleaning_services_outlined, color: cs.error), tooltip: '清空', onPressed: _clear),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: TextField(
              decoration: const InputDecoration(labelText: '过滤', prefixIcon: Icon(Icons.filter_alt_outlined), border: OutlineInputBorder(), isDense: true),
              onChanged: (v) => setState(() => _filter = v),
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
              ),
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      padding: const EdgeInsets.all(10),
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final l = shown[i];
                        final color = l.contains(' E ') || l.contains('Fatal')
                            ? cs.error
                            : l.contains(' W ')
                                ? const Color(0xFFD97706)
                                : null;
                        return SelectableText(
                          l,
                          style: TextStyle(fontFamily: 'monospace', fontSize: 11.5, color: color),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 重启菜单
// ---------------------------------------------------------------------------

class RebootPage extends StatelessWidget {
  const RebootPage({super.key});

  Future<void> _reboot(BuildContext context, String label, String command, {bool danger = false}) async {
    final cs = Theme.of(context).colorScheme;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$label？'),
        content: Text('将执行：$command'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: danger ? cs.error : null),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('执行'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!context.mounted) return;
    toolToast(context, '已发送指令…');
    await nativeBridge.runShell(command, useRoot: true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = <(IconData, String, String, bool)>[
      (Icons.restart_alt, '重启', 'reboot', false),
      (Icons.replay, '重启到恢复模式', 'reboot recovery', false),
      (Icons.memory, '重启到引导模式', 'reboot bootloader', false),
      (Icons.replay, '软重启（重启 system_server）', 'killall system_server', true),
      (Icons.power_settings_new, '关机', 'reboot -p', true),
    ];
    return ToolScaffold(
      title: '重启菜单',
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Text('以下操作需要 root 权限，执行前会二次确认。'),
          ),
          for (final (icon, label, cmd, danger) in items)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: ListTile(
                leading: Icon(icon, color: danger ? cs.error : cs.primary),
                title: Text(label),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _reboot(context, label, cmd, danger: danger),
              ),
            ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 内存清理
// ---------------------------------------------------------------------------

class MemCleanPage extends StatefulWidget {
  const MemCleanPage({super.key});

  @override
  State<MemCleanPage> createState() => _MemCleanPageState();
}

class _MemCleanPageState extends State<MemCleanPage> {
  Map<String, String> _mem = {};
  bool _loading = true;
  String _lastAction = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await nativeBridge.runShell('cat /proc/meminfo');
    final map = <String, String>{};
    for (final line in (r['stdout'] ?? '').split('\n')) {
      final m = RegExp(r'^(\w+):\s+(\d+)').firstMatch(line.trim());
      if (m != null) map[m.group(1)!] = humanSize(int.parse(m.group(2)!) * 1024);
    }
    if (!mounted) return;
    setState(() {
      _mem = map;
      _loading = false;
    });
  }

  Future<void> _dropCaches() async {
    final r = await nativeBridge.runShell('echo 3 > /proc/sys/vm/drop_caches', useRoot: true);
    if (!mounted) return;
    setState(() => _lastAction = r['exitCode'] == '0' ? '已释放页面缓存/目录项/索引节点' : '失败：${r['stderr']}');
    _load();
  }

  Future<void> _killBackground() async {
    final r = await nativeBridge.runShell('am kill-all', useRoot: true);
    if (!mounted) return;
    setState(() => _lastAction = r['exitCode'] == '0' ? '已请求结束后台进程' : '失败：${r['stderr']}');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final total = _mem['MemTotal'] ?? '-';
    final available = _mem['MemAvailable'] ?? '-';
    final used = _mem.containsKey('MemTotal') && _mem.containsKey('MemAvailable') ? '—' : '-';
    return ToolScaffold(
      title: '内存清理',
      actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                const SectionLabel('内存状态'),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        InfoRow('总内存', total),
                        InfoRow('可用', available),
                        InfoRow('已用（估算）', used),
                        if (_mem.isNotEmpty) InfoRow('Swap', _mem['SwapTotal'] ?? '无'),
                      ],
                    ),
                  ),
                ),
                const SectionLabel('清理操作'),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.cleaning_services_outlined),
                        title: const Text('释放系统缓存'),
                        subtitle: const Text('drop_caches（root），立即生效'),
                        onTap: _dropCaches,
                      ),
                      ListTile(
                        leading: const Icon(Icons.close_fullscreen),
                        title: const Text('结束后台进程'),
                        subtitle: const Text('am kill-all（root），保留前台与服务'),
                        onTap: _killBackground,
                      ),
                    ],
                  ),
                ),
                if (_lastAction.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_lastAction, style: Theme.of(context).textTheme.bodySmall),
                  ),
                const SizedBox(height: 20),
              ],
            ),
    );
  }
}
