import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// Magisk 模块批量管理：多选启用 / 禁用 / 移除。
class ModuleBatchToolPage extends StatefulWidget {
  const ModuleBatchToolPage({super.key});

  @override
  State<ModuleBatchToolPage> createState() => _ModuleBatchToolPageState();
}

class _ModuleBatchToolPageState extends State<ModuleBatchToolPage> {
  List<Map<Object?, Object?>> _modules = [];
  final Set<String> _selected = {};
  bool _loading = true;
  bool _busy = false;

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
      _selected.removeWhere((id) => !modules.any((m) => '${m['id']}' == id));
    });
  }

  String _quote(String s) => "'${s.replaceAll("'", "'\\''")}'";

  Future<void> _batchEnable(bool enable) async {
    if (_selected.isEmpty || _busy) return;
    setState(() => _busy = true);
    var ok = 0;
    for (final id in _selected) {
      if (await nativeBridge.setMagiskModuleEnabled(id, enable)) ok++;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    toolToast(context, '$ok/${_selected.length} 个模块已${enable ? '启用' : '禁用'}（重启后生效）');
    await _load();
  }

  Future<void> _batchRemove() async {
    if (_selected.isEmpty || _busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('移除 ${_selected.length} 个模块？'),
        content: const Text('将直接删除所选模块的 /data/adb/modules/<id> 目录。建议先备份，操作不可撤销。'),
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
    setState(() => _busy = true);
    var done = 0;
    for (final id in _selected) {
      final r = await nativeBridge.runShell('rm -rf /data/adb/modules/${_quote(id)}', useRoot: true);
      if ((r['exitCode'] ?? '-1') == '0') done++;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    toolToast(context, '$done/${_selected.length} 个模块已移除');
    _selected.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '模块批量管理（${_modules.length}）',
      actions: [
        IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading || _busy ? null : _load),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_busy) const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => setState(() {
                          _selected
                            ..clear()
                            ..addAll(_modules.map((m) => '${m['id']}'));
                        }),
                        icon: const Icon(Icons.select_all, size: 18),
                        label: const Text('全选'),
                      ),
                      TextButton.icon(
                        onPressed: _selected.isEmpty ? null : () => setState(_selected.clear),
                        icon: const Icon(Icons.deselect, size: 18),
                        label: const Text('清除选择'),
                      ),
                      const Spacer(),
                      Text('已选 ${_selected.length}', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                Expanded(
                  child: _modules.isEmpty
                      ? const Center(child: Text('未发现 Magisk 模块（需要 root）'))
                      : ListView.builder(
                          itemCount: _modules.length,
                          itemBuilder: (_, i) {
                            final m = _modules[i];
                            final id = '${m['id']}';
                            final selected = _selected.contains(id);
                            final enabled = m['enabled'] == true;
                            return CheckboxListTile(
                              value: selected,
                              onChanged: (v) => setState(() {
                                if (v == true) {
                                  _selected.add(id);
                                } else {
                                  _selected.remove(id);
                                }
                              }),
                              dense: true,
                              secondary: Icon(enabled ? Icons.extension : Icons.extension_off_outlined, color: enabled ? cs.primary : cs.onSurfaceVariant),
                              title: Text('${m['name']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text('$id · v${m['version']} · ${enabled ? '已启用' : '已禁用'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                            );
                          },
                        ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonal(
                            onPressed: _selected.isEmpty || _busy ? null : () => _batchEnable(true),
                            child: const Text('启用'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.tonal(
                            onPressed: _selected.isEmpty || _busy ? null : () => _batchEnable(false),
                            child: const Text('禁用'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: cs.error),
                            onPressed: _selected.isEmpty || _busy ? null : _batchRemove,
                            child: const Text('移除'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
