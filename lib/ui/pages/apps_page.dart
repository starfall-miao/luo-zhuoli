import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/models.dart';
import '../../service_locator.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_ui.dart';

/// 应用管理页：图标列表、筛选、搜索与 FlClash 风格操作面板。
class AppsPage extends StatefulWidget {
  const AppsPage({super.key});

  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> {
  List<AppEntry> _apps = [];
  bool _loading = true;
  String _query = '';
  String _filter = 'user'; // all | user | system | running

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final raw = await nativeBridge.getInstalledApps();
    final apps = raw.map(AppEntry.fromMap).toList()
      ..sort((a, b) => a.appName.toLowerCase().compareTo(b.appName.toLowerCase()));
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
  }

  List<AppEntry> get _filtered {
    final q = _query.trim().toLowerCase();
    return _apps.where((a) {
      switch (_filter) {
        case 'user':
          if (a.isSystem) return false;
        case 'system':
          if (!a.isSystem) return false;
        case 'running':
          if (!a.isRunning) return false;
      }
      if (q.isEmpty) return true;
      return a.appName.toLowerCase().contains(q) || a.packageName.toLowerCase().contains(q);
    }).toList();
  }

  int _count(bool Function(AppEntry) test) => _apps.where(test).length;

  void _toast(String msg) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _showActions(AppEntry a) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => _AppActionsSheet(app: a),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'info':
        _showInfo(a);
      case 'force':
        final ok = await nativeBridge.forceStopApp(a.packageName);
        _toast(ok ? '已强制停止 ${a.appName}' : '操作失败（可能缺少权限）');
      case 'clear':
        final confirm = await _confirm('清除「${a.appName}」的数据？', '将清除该应用的全部数据（相当于系统「清除数据」），不可恢复。');
        if (confirm) {
          final ok = await nativeBridge.clearAppData(a.packageName);
          _toast(ok ? '已清除数据' : '操作失败（可能缺少权限）');
          _load();
        }
      case 'toggle':
        final ok = await nativeBridge.enableDisableApp(a.packageName, a.isDisabled);
        _toast(ok ? (a.isDisabled ? '已停用 ${a.appName}' : '已启用 ${a.appName}') : '操作失败（可能缺少权限）');
        _load();
      case 'uninstall':
        final confirm = await _confirm('卸载「${a.appName}」？', '将卸载该应用，应用数据也会一并删除。');
        if (confirm) {
          final ok = await nativeBridge.uninstallApp(a.packageName);
          _toast(ok ? '已请求卸载' : '操作失败（可能缺少权限）');
          _load();
        }
      case 'copy':
        await Clipboard.setData(ClipboardData(text: a.packageName));
        _toast('已复制包名 ${a.packageName}');
    }
  }

  Future<bool> _confirm(String title, String body) async {
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确定')),
        ],
      ),
    );
    return ok == true;
  }

  void _showInfo(AppEntry a) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            _AppIcon(pkg: a.packageName, name: a.appName, size: 36),
            const SizedBox(width: 10),
            Expanded(child: Text(a.appName, overflow: TextOverflow.ellipsis)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _InfoLine('包名', a.packageName),
              _InfoLine('版本', '${a.versionName} (${a.versionCode})'),
              _InfoLine('targetSdk', '${a.targetSdk}'),
              _InfoLine('minSdk', '${a.minSdk}'),
              _InfoLine('类型', a.isSystem ? '系统应用' : '用户应用'),
              _InfoLine('状态', [if (a.isRunning) '运行中', if (a.isDisabled) '已停用'].join(' · ').isEmpty ? '未运行' : [if (a.isRunning) '运行中', if (a.isDisabled) '已停用'].join(' · ')),
              _InfoLine('安装时间', _fmtTime(a.installTime)),
              _InfoLine('更新时间', _fmtTime(a.updateTime)),
              if (a.apkPath.isNotEmpty) _InfoLine('APK', a.apkPath),
            ],
          ),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('好'))],
      ),
    );
  }

  String _fmtTime(int ms) {
    if (ms <= 0) return '—';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = _filtered;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: '搜索应用名或包名',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () => setState(() => _query = ''),
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _filterChip('user', '用户 ${_count((a) => !a.isSystem)}'),
              const SizedBox(width: 6),
              _filterChip('system', '系统 ${_count((a) => a.isSystem)}'),
              const SizedBox(width: 6),
              _filterChip('all', '全部 ${_apps.length}'),
              const SizedBox(width: 6),
              _filterChip('running', '运行中 ${_count((a) => a.isRunning)}'),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: list.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 120),
                            Center(child: Text('没有匹配的应用')),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(top: 4, bottom: 24),
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            final a = list[i];
                            return AppCard(
                              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                              radius: 18,
                              onTap: () => _showActions(a),
                              child: Row(
                                children: [
                                  _AppIcon(pkg: a.packageName, name: a.appName, size: 42),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                a.appName,
                                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (a.isSystem) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: cs.onSurfaceVariant.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  '系统',
                                                  style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
                                                ),
                                              ),
                                            ],
                                            if (a.isRunning) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(color: AppColors.ok(cs), shape: BoxShape.circle),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${a.packageName} · v${a.versionName}${a.isDisabled ? ' · 已停用' : ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.more_vert_rounded, size: 20, color: cs.onSurfaceVariant),
                                ],
                              ),
                            );
                          },
                        ),
                ),
        ),
      ],
    );
  }

  Widget _filterChip(String value, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon({required this.pkg, required this.name, this.size = 42});

  final String pkg;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Text(
        name.isEmpty ? '?' : name.characters.first,
        style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800, fontSize: size * 0.4),
      ),
    );
    return FutureBuilder<Uint8List?>(
      future: nativeBridge.getAppIcon(pkg),
      builder: (context, snap) {
        final bytes = snap.data;
        if (bytes == null || bytes.isEmpty) return fallback;
        return ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.3),
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
        );
      },
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Text(label, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: SelectableText(value, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _AppActionsSheet extends StatelessWidget {
  const _AppActionsSheet({required this.app});

  final AppEntry app;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = <(String, String, IconData, bool)>[
      ('info', '应用信息', Icons.info_outline_rounded, false),
      ('copy', '复制包名', Icons.copy_rounded, false),
      ('force', '强制停止', Icons.stop_circle_outlined, false),
      ('clear', '清除数据', Icons.cleaning_services_outlined, true),
      ('toggle', app.isDisabled ? '启用应用' : '停用应用', app.isDisabled ? Icons.play_circle_outline : Icons.pause_circle_outline, false),
      ('uninstall', '卸载应用', Icons.delete_outline_rounded, true),
    ];
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                _AppIcon(pkg: app.packageName, name: app.appName, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(app.appName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(
                        app.packageName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          for (final (value, label, icon, danger) in items)
            ListTile(
              leading: Icon(icon, color: danger ? cs.error : cs.primary),
              title: Text(label, style: TextStyle(color: danger ? cs.error : null, fontWeight: FontWeight.w600)),
              onTap: () => Navigator.pop(context, value),
            ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
