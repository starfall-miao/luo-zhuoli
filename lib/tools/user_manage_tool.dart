import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 多用户管理：查看系统用户、创建/切换/删除用户（可做应用分身的替代方案）。
class UserManageToolPage extends StatefulWidget {
  const UserManageToolPage({super.key});

  @override
  State<UserManageToolPage> createState() => _UserManageToolPageState();
}

class _UserManageToolPageState extends State<UserManageToolPage> {
  bool _loading = true;
  int? _currentUser;
  String _raw = '';
  final List<(String, String, bool)> _users = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _quote(String s) => "'${s.replaceAll("'", "'\\''")}'";

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await nativeBridge.runShell('pm list users', useRoot: true);
    final cur = await nativeBridge.runShell('am get-current-user', useRoot: true);
    final raw = (r['stdout'] ?? r['stderr'] ?? '').trim();
    final users = <(String, String, bool)>[];
    final re = RegExp(r'UserInfo\{(\d+):([^:}]*):[^}]*\}(\s+running)?');
    for (final m in re.allMatches(raw)) {
      users.add((m.group(1)!, m.group(2) ?? '', m.group(3) != null));
    }
    final curId = int.tryParse((cur['stdout'] ?? '').trim());
    if (!mounted) return;
    setState(() {
      _users
        ..clear()
        ..addAll(users);
      _currentUser = curId;
      _raw = raw;
      _loading = false;
    });
  }

  void _toast(String msg) {
    if (!mounted) return;
    toolToast(context, msg);
  }

  Future<void> _switchUser(String id) async {
    final r = await nativeBridge.runShell('am switch-user $id', useRoot: true);
    _toast((r['exitCode'] ?? '-1') == '0' ? '已切换到用户 $id' : '切换失败：${(r['stderr'] ?? '').trim()}');
    await _load();
  }

  Future<void> _removeUser(String id, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除用户「$name」？'),
        content: Text('将删除用户 $id 及其全部应用数据，此操作不可恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final r = await nativeBridge.runShell('pm remove-user $id', useRoot: true);
    _toast((r['exitCode'] ?? '-1') == '0' ? '已删除用户 $id' : '删除失败：${(r['stderr'] ?? '').trim()}');
    await _load();
  }

  Future<void> _createUser() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('创建新用户'),
        content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: '用户名称')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('创建')),
        ],
      ),
    );
    final name = ctrl.text.trim();
    if (ok != true || name.isEmpty) return;
    final r = await nativeBridge.runShell('pm create-user ${_quote(name)}', useRoot: true);
    final out = '${r['stdout'] ?? ''}'.trim();
    _toast((r['exitCode'] ?? '-1') == '0' ? '已创建用户：${out.isEmpty ? name : out}' : '创建失败：${(r['stderr'] ?? '').trim()}');
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '多用户管理',
      actions: [IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load)],
      fab: FloatingActionButton.extended(
        onPressed: _createUser,
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('新建用户'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 14, 20, 6),
                  child: Text('Android 多用户：每个用户拥有独立的应用与数据，可用于「应用分身」式多开。切换用户会切换整个前台用户，请谨慎操作。'),
                ),
                if (_users.isEmpty)
                  Card(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('未解析到用户列表', style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: 6),
                          SelectableText(
                            _raw.isEmpty ? '（无输出，可能缺少 root / Shizuku 权限，或设备禁用了多用户）' : _raw,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  for (final (id, name, running) in _users)
                    Card(
                      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                        child: Row(
                          children: [
                            Icon(
                              running ? Icons.person_rounded : Icons.person_outline_rounded,
                              color: cs.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          name.isEmpty ? '用户 $id' : name,
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (_currentUser != null && int.tryParse(id) == _currentUser) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: cs.primary.withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text('当前用户', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: cs.primary)),
                                        ),
                                      ],
                                    ],
                                  ),
                                  Text('ID $id${running ? ' · 运行中' : ''}', style: Theme.of(context).textTheme.bodySmall),
                                ],
                              ),
                            ),
                            if (_currentUser == null || int.tryParse(id) != _currentUser)
                              TextButton(
                                onPressed: () => _switchUser(id),
                                child: const Text('切换'),
                              ),
                            IconButton(
                              tooltip: '删除用户',
                              icon: Icon(Icons.delete_outline_rounded, color: cs.error),
                              onPressed: () => _removeUser(id, name.isEmpty ? '用户 $id' : name),
                            ),
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: 12),
              ],
            ),
    );
  }
}
