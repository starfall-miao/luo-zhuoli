import 'package:flutter/material.dart';

import '../services/backup_service.dart';
import 'widgets.dart';

/// WebDAV 云端备份：配置服务器、上传设置快照、查看云端备份并恢复。
class WebdavBackupToolPage extends StatefulWidget {
  const WebdavBackupToolPage({super.key});

  @override
  State<WebdavBackupToolPage> createState() => _WebdavBackupToolPageState();
}

class _WebdavBackupToolPageState extends State<WebdavBackupToolPage> {
  final _url = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  List<String> _remote = [];

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  @override
  void dispose() {
    _url.dispose();
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _loadConfig() async {
    final cfg = await BackupService.webdavConfig();
    if (!mounted) return;
    setState(() {
      _url.text = cfg['url'] ?? '';
      _user.text = cfg['user'] ?? '';
      _pass.text = cfg['pass'] ?? '';
      _loading = false;
    });
  }

  Future<void> _saveConfig() async {
    await BackupService.saveWebdavConfig(_url.text.trim(), _user.text.trim(), _pass.text);
    if (mounted) toolToast(context, '已保存 WebDAV 配置');
  }

  String _join(String base, String name) => base.endsWith('/') ? '$base$name' : '$base/$name';

  Future<void> _upload() async {
    if (_busy) return;
    if (_url.text.trim().isEmpty) {
      toolToast(context, '请先填写 WebDAV 地址');
      return;
    }
    setState(() => _busy = true);
    await BackupService.saveWebdavConfig(_url.text.trim(), _user.text.trim(), _pass.text);
    final target = await BackupService.uploadBackupToWebdav();
    if (!mounted) return;
    setState(() => _busy = false);
    toolToast(context, target != null ? '上传成功：${target.split('/').last}' : '上传失败（检查地址/账号/网络）');
    if (target != null) await _refreshRemote();
  }

  Future<void> _refreshRemote() async {
    if (_busy) return;
    final url = _url.text.trim();
    if (url.isEmpty) {
      toolToast(context, '请先填写 WebDAV 地址');
      return;
    }
    setState(() => _busy = true);
    final files = await BackupService.davList(url, _user.text.trim(), _pass.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _remote = files;
    });
    if (files.isEmpty) toolToast(context, '未找到云端备份（或服务器不支持 PROPFIND）');
  }

  Future<void> _restore(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('从云端恢复「$name」？'),
        content: const Text('将用云端快照覆盖本机应用设置（主题、通道、收藏等）。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('恢复')),
        ],
      ),
    );
    if (ok != true) return;
    final target = _join(_url.text.trim(), name);
    final raw = await BackupService.davGet(target, _user.text.trim(), _pass.text);
    if (!mounted) return;
    if (raw == null) {
      toolToast(context, '下载失败');
      return;
    }
    final n = await BackupService.importJson(raw);
    if (!mounted) return;
    toolToast(context, '已恢复 $n 项设置（部分需重启应用生效）');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: 'WebDAV 云备份',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Text('备份内容为「落·卓理」的应用设置快照（主题、权限通道、收藏、过滤设置等），不含应用数据。支持坚果云、Nextcloud 等 WebDAV 服务。'),
                ),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        TextField(
                          controller: _url,
                          decoration: const InputDecoration(labelText: 'WebDAV 地址（如 https://dav.example.com/dav）'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _user,
                          decoration: const InputDecoration(labelText: '用户名（可为空）'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _pass,
                          obscureText: true,
                          decoration: const InputDecoration(labelText: '密码 / 授权码'),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(child: OutlinedButton(onPressed: _saveConfig, child: const Text('保存配置'))),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: _busy ? null : _upload,
                                child: Text(_busy ? '处理中…' : '上传当前设置'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SectionLabel('云端备份'),
                Row(
                  children: [
                    const SizedBox(width: 20),
                    Expanded(child: Text('${_remote.length} 个备份文件', style: Theme.of(context).textTheme.bodySmall)),
                    TextButton.icon(
                      onPressed: _busy ? null : _refreshRemote,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('刷新列表'),
                    ),
                  ],
                ),
                for (final name in _remote)
                  Card(
                    margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.cloud_download_outlined, color: cs.primary),
                      title: Text(name, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                      trailing: const Text('恢复'),
                      onTap: () => _restore(name),
                    ),
                  ),
                if (_remote.isEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 6, 20, 0),
                    child: Text('点击「刷新列表」获取云端备份（需先保存配置）。'),
                  ),
              ],
            ),
    );
  }
}
