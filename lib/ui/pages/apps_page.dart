import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../service_locator.dart';

/// 应用管理页：列出已安装应用，支持筛选与基本操作。
class AppsPage extends StatefulWidget {
  const AppsPage({super.key});

  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> {
  List<AppEntry> _apps = [];
  List<AppEntry> _filtered = [];
  bool _loading = true;
  bool _system = false;
  String _query = '';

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
    _applyFilter();
  }

  void _applyFilter() {
    setState(() {
      _filtered = _apps.where((a) {
        if (_system && !a.isSystem) return false;
        if (!_system && a.isSystem) return false;
        if (_query.isNotEmpty &&
            !a.appName.toLowerCase().contains(_query.toLowerCase()) &&
            !a.packageName.toLowerCase().contains(_query.toLowerCase())) {
          return false;
        }
        return true;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) {
                    _query = v;
                    _applyFilter();
                  },
                  decoration: const InputDecoration(
                    hintText: '搜索应用名或包名',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: Text(_system ? '系统' : '用户'),
                selected: true,
                onSelected: (_) {
                  setState(() => _system = !_system);
                  _applyFilter();
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _filtered.isEmpty
                      ? ListView(children: const [
                          SizedBox(height: 120),
                          Center(child: Text('没有应用')),
                        ])
                      : ListView.builder(
                          itemCount: _filtered.length,
                          itemBuilder: (_, i) {
                            final a = _filtered[i];
                            return ListTile(
                              title: Text(a.appName, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                '${a.packageName}\nv${a.versionName} · targetSdk ${a.targetSdk}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              isThreeLine: true,
                              trailing: PopupMenuButton<String>(
                                onSelected: (v) => _onAction(v, a),
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'force', child: Text('强制停止')),
                                  PopupMenuItem(value: 'clear', child: Text('清除数据')),
                                  PopupMenuItem(value: 'toggle', child: Text('启用/停用')),
                                  PopupMenuItem(value: 'uninstall', child: Text('卸载')),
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

  Future<void> _onAction(String action, AppEntry a) async {
    bool ok = false;
    switch (action) {
      case 'force':
        ok = await nativeBridge.forceStopApp(a.packageName);
        break;
      case 'clear':
        ok = await nativeBridge.clearAppData(a.packageName);
        break;
      case 'toggle':
        ok = await nativeBridge.enableDisableApp(a.packageName, a.isDisabled);
        break;
      case 'uninstall':
        ok = await nativeBridge.uninstallApp(a.packageName);
        break;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ok ? '操作成功' : '操作失败（可能缺少权限）')),
      );
    }
    _load();
  }
}
