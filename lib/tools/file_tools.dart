import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 文件工具集：文件管理器 / APK 提取。

class FileManagerPage extends StatefulWidget {
  const FileManagerPage({super.key});

  @override
  State<FileManagerPage> createState() => _FileManagerPageState();
}

class _FileManagerPageState extends State<FileManagerPage> {
  String _path = '';
  List<Map<Object?, Object?>> _entries = [];
  bool _loading = false;
  bool _hasAccess = true;

  @override
  void initState() {
    super.initState();
    _initRoot();
  }

  Future<void> _initRoot() async {
    final ok = await nativeBridge.isAllFilesAccess();
    if (!mounted) return;
    setState(() => _hasAccess = ok);
    if (ok) {
      final root = await nativeBridge.getDefaultStorageRoot();
      if (!mounted) return;
      await _open(root);
    }
  }

  Future<void> _open(String path) async {
    setState(() {
      _loading = true;
      _path = path;
    });
    final entries = await nativeBridge.listFiles(path);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _goUp() async {
    if (_path == '/' || _path.isEmpty) return;
    final parent = _path.split('/').sublist(0, _path.split('/').length - 1).join('/');
    await _open(parent.isEmpty ? '/' : parent);
  }

  void _showFileActions(Map<Object?, Object?> entry) {
    final name = '${entry['name']}';
    final path = '${entry['path']}';
    final isDir = entry['isDirectory'] == true;
    final size = entry['size'] is num ? (entry['size'] as num).toInt() : 0;
    final perm = '${entry['permissions'] ?? ''}';
    final date = DateTime.fromMillisecondsSinceEpoch((entry['lastModified'] is num ? (entry['lastModified'] as num).toInt() : 0) * 1000);
    showModalBottomSheet<void>(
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
                  Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(isDir ? '目录' : humanSize(size), style: sheetTxt(sheetCtx)),
                  Text('权限 $perm · ${date.year}-${date.month}-${date.day}', style: sheetTxt(sheetCtx)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.copy_outlined),
              title: const Text('复制完整路径'),
              onTap: () async {
                Navigator.of(sheetCtx).pop();
                await _copyText(path);
              },
            ),
            if (isDir) ...[
              ListTile(
                leading: const Icon(Icons.create_new_folder_outlined),
                title: const Text('在此新建文件夹'),
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  await _newFolder();
                },
              ),
            ] else ...[
              ListTile(
                leading: const Icon(Icons.file_copy_outlined),
                title: const Text('复制到…'),
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  await _copyMove(entry, move: false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.drive_file_move_outlined),
                title: const Text('移动到…'),
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  await _copyMove(entry, move: true);
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.drive_file_rename_outline),
              title: const Text('重命名'),
              onTap: () async {
                Navigator.of(sheetCtx).pop();
                await _rename(entry);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: Theme.of(sheetCtx).colorScheme.error),
              title: const Text('删除'),
              onTap: () async {
                Navigator.of(sheetCtx).pop();
                await _delete(entry);
              },
            ),
          ],
        ),
      ),
    );
  }

  TextStyle? sheetTxt(BuildContext ctx) => Theme.of(ctx).textTheme.bodySmall;

  Future<void> _copyText(String s) async {
    await Clipboard.setData(ClipboardData(text: s));
    if (mounted) toolToast(context, '已复制');
  }

  Future<void> _newFolder() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建文件夹'),
        content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: '文件夹名称')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('创建')),
        ],
      ),
    );
    if (ok != true || ctrl.text.trim().isEmpty) return;
    final created = await nativeBridge.mkdirAt('$_path/${ctrl.text.trim()}');
    if (!mounted) return;
    toolToast(context, created ? '已创建' : '创建失败（无权限？）');
    if (created) await _open(_path);
  }

  Future<void> _rename(Map<Object?, Object?> entry) async {
    final ctrl = TextEditingController(text: '${entry['name']}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确定')),
        ],
      ),
    );
    if (ok != true || ctrl.text.trim().isEmpty) return;
    final done = await nativeBridge.renamePath('${entry['path']}', '$_path/${ctrl.text.trim()}');
    if (!mounted) return;
    toolToast(context, done ? '已重命名' : '重命名失败');
    if (done) await _open(_path);
  }

  Future<void> _delete(Map<Object?, Object?> entry) async {
    final name = '${entry['name']}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除「$name」？'),
        content: Text(entry['isDirectory'] == true ? '将删除该目录及其全部内容，不可恢复。' : '删除后不可恢复。'),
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
    final done = await nativeBridge.deletePath('${entry['path']}');
    if (!mounted) return;
    toolToast(context, done ? '已删除' : '删除失败（无权限？）');
    if (done) await _open(_path);
  }

  Future<void> _copyMove(Map<Object?, Object?> entry, {required bool move}) async {
    final ctrl = TextEditingController(text: _path);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(move ? '移动到' : '复制到'),
        content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: '目标目录', helperText: '${entry['name']} 将被放置在该目录下')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确定')),
        ],
      ),
    );
    if (ok != true || ctrl.text.trim().isEmpty) return;
    final src = '${entry['path']}';
    final dst = '${ctrl.text.trim()}/${entry['name']}';
    final done = move ? await nativeBridge.movePath(src, dst) : await nativeBridge.copyPath(src, dst);
    if (!mounted) return;
    toolToast(context, done ? (move ? '已移动' : '已复制') : '${move ? '移动' : '复制'}失败（无权限？）');
  }

  IconData _fileIcon(Map<Object?, Object?> e) {
    if (e['isDirectory'] == true) return Icons.folder_outlined;
    final name = '${e['name']}'.toLowerCase();
    if (name.endsWith('.apk')) return Icons.android;
    if (name.endsWith('.zip') || name.endsWith('.tar.gz') || name.endsWith('.7z')) return Icons.archive_outlined;
    if (name.endsWith('.jpg') || name.endsWith('.png') || name.endsWith('.gif') || name.endsWith('.webp')) return Icons.image_outlined;
    if (name.endsWith('.mp3') || name.endsWith('.flac') || name.endsWith('.wav')) return Icons.music_note_outlined;
    if (name.endsWith('.mp4') || name.endsWith('.mkv')) return Icons.movie_outlined;
    if (name.endsWith('.txt') || name.endsWith('.md') || name.endsWith('.log')) return Icons.description_outlined;
    return Icons.insert_drive_file_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '文件管理器',
      actions: [
        IconButton(icon: const Icon(Icons.arrow_upward), tooltip: '上级目录', onPressed: _goUp),
        IconButton(
          icon: const Icon(Icons.create_new_folder_outlined),
          tooltip: '新建文件夹',
          onPressed: _hasAccess ? _newFolder : null,
        ),
        IconButton(icon: const Icon(Icons.refresh), tooltip: '刷新', onPressed: _hasAccess ? () => _open(_path) : null),
      ],
      body: !_hasAccess
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.folder_off_outlined, size: 56, color: cs.onSurfaceVariant),
                    const SizedBox(height: 14),
                    Text('需要「所有文件访问」权限', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text('浏览内部存储需要授予所有文件访问权限（Android 11+），旧版本需要存储权限。', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      icon: const Icon(Icons.key),
                      label: const Text('去授权'),
                      onPressed: () => nativeBridge.requestAllFilesAccess(),
                    ),
                    const SizedBox(height: 8),
                    TextButton(onPressed: _initRoot, child: const Text('我已授权，重新检查')),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Row(
                    children: [
                      Icon(Icons.location_on_outlined, size: 15, color: cs.primary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _path,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.builder(
                          itemCount: _entries.length,
                          itemBuilder: (_, i) {
                            final e = _entries[i];
                            return ListTile(
                              dense: true,
                              leading: Icon(_fileIcon(e), color: e['isDirectory'] == true ? cs.primary : cs.onSurfaceVariant),
                              title: Text('${e['name']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                e['isDirectory'] == true
                                    ? '${e['permissions'] ?? ''}'
                                    : '${humanSize(e['size'] is num ? e['size'] as num : 0)} · ${e['permissions'] ?? ''}',
                                style: const TextStyle(fontSize: 11),
                              ),
                              onTap: () {
                                if (e['isDirectory'] == true) {
                                  _open('${e['path']}');
                                } else {
                                  _showFileActions(e);
                                }
                              },
                              onLongPress: () => _showFileActions(e),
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
// APK 提取
// ---------------------------------------------------------------------------

class ApkExtractPage extends StatefulWidget {
  const ApkExtractPage({super.key});

  @override
  State<ApkExtractPage> createState() => _ApkExtractPageState();
}

class _ApkExtractPageState extends State<ApkExtractPage> {
  List<Map<Object?, Object?>> _apps = [];
  bool _loading = true;
  String _query = '';
  String? _extracting;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final apps = await nativeBridge.getInstalledApps();
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
  }

  Future<void> _extract(Map<Object?, Object?> app) async {
    final pkg = '${app['packageName']}';
    setState(() => _extracting = pkg);
    final path = await nativeBridge.extractApk(pkg);
    if (!mounted) return;
    setState(() => _extracting = null);
    if (path.isEmpty) {
      toolToast(context, '提取失败');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('提取成功'),
        content: SelectableText('APK 已保存至：\n$path', style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('好'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _query.toLowerCase();
    final filtered = _apps.where((a) {
      if (q.isEmpty) return true;
      return '${a['appName']}'.toLowerCase().contains(q) || '${a['packageName']}'.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => ('${a['appName']}').compareTo('${b['appName']}'));
    return ToolScaffold(
      title: 'APK 提取',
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
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final a = filtered[i];
                      final pkg = '${a['packageName']}';
                      final initial = '${a['appName']}';
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          backgroundColor: cs.primary.withValues(alpha: 0.15),
                          child: Text(initial.isNotEmpty ? initial.characters.first : '?'),
                        ),
                        title: Text('${a['appName']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('$pkg ${a['isSystem'] == true ? '· 系统应用' : ''} · v${a['versionName']}', style: const TextStyle(fontSize: 11)),
                        trailing: _extracting == pkg
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.download_outlined),
                        onTap: _extracting == null ? () => _extract(a) : null,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
