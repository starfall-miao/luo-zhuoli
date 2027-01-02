import 'package:flutter/material.dart';

import '../services/backup_service.dart';
import 'widgets.dart';

/// 定时备份：配置间隔与云端上传，应用每次启动时检查并补执行到期备份。
class ScheduledBackupToolPage extends StatefulWidget {
  const ScheduledBackupToolPage({super.key});

  @override
  State<ScheduledBackupToolPage> createState() => _ScheduledBackupToolPageState();
}

class _ScheduledBackupToolPageState extends State<ScheduledBackupToolPage> {
  bool _enabled = false;
  bool _cloud = false;
  int _hours = 24;
  int _last = 0;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final en = await BackupService.schedEnabled();
    final cl = await BackupService.schedCloud();
    final h = await BackupService.schedHours();
    final last = await BackupService.schedLast();
    if (!mounted) return;
    setState(() {
      _enabled = en;
      _cloud = cl;
      _hours = h;
      _last = last;
      _loading = false;
    });
  }

  Future<void> _toggleEnabled(bool v) async {
    setState(() => _enabled = v);
    await BackupService.setSchedEnabled(v);
  }

  Future<void> _toggleCloud(bool v) async {
    setState(() => _cloud = v);
    await BackupService.setSchedCloud(v);
  }

  Future<void> _setHours(int h) async {
    setState(() => _hours = h);
    await BackupService.setSchedHours(h);
  }

  Future<void> _runNow() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await BackupService.writeLocalBackup();
      if (_cloud) {
        await BackupService.uploadBackupToWebdav();
      }
      await BackupService.markSchedRun();
      if (mounted) {
        setState(() => _last = DateTime.now().millisecondsSinceEpoch);
        toolToast(context, _cloud ? '已本地备份并尝试上传 WebDAV' : '已完成本地备份');
      }
    } catch (e) {
      if (mounted) toolToast(context, '备份失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _fmt(int ms) {
    if (ms <= 0) return '尚未备份';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: '定时备份',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Text('受 Android 后台限制，到期备份会在你下次打开「落·卓理」时自动补执行（本地备份，可选同时上传 WebDAV）。'),
                ),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('启用定时备份'),
                        value: _enabled,
                        onChanged: _toggleEnabled,
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text('同时上传到 WebDAV'),
                        subtitle: const Text('需先在「WebDAV 云备份」中配置'),
                        value: _cloud,
                        onChanged: _toggleCloud,
                      ),
                    ],
                  ),
                ),
                const SectionLabel('备份间隔'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final h in const [6, 12, 24, 72])
                        ChoiceChip(
                          label: Text(h >= 24 ? '${h ~/ 24} 天' : '$h 小时'),
                          selected: _hours == h,
                          onSelected: (_) => _setHours(h),
                        ),
                    ],
                  ),
                ),
                const SectionLabel('状态'),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InfoRow('上次备份', _fmt(_last)),
                        InfoRow('当前状态', _enabled ? '已启用 · 每 ${_hours >= 24 ? '${_hours ~/ 24} 天' : '$_hours 小时'}' : '未启用（仅手动执行）'),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _runNow,
                    icon: const Icon(Icons.backup_outlined),
                    label: Text(_busy ? '备份中…' : '立即执行一次备份'),
                  ),
                ),
              ],
            ),
    );
  }
}
