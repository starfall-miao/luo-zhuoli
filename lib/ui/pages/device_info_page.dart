import 'package:flutter/material.dart';

import '../../service_locator.dart';

/// 设备信息页：展示硬件/系统/电池/存储等详细信息。
class DeviceInfoPage extends StatefulWidget {
  const DeviceInfoPage({super.key});

  @override
  State<DeviceInfoPage> createState() => _DeviceInfoPageState();
}

class _DeviceInfoPageState extends State<DeviceInfoPage> {
  Map<String, String> _info = {};
  bool _loading = true;

  static const _groupTitles = {
    'brand': '品牌与型号',
    'androidVersion': '系统',
    'kernel': '内核与底层',
    'batteryLevel': '电池',
    'totalRam': '内存与存储',
    'screenResolution': '屏幕',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final info = await nativeBridge.getDeviceInfo();
    if (!mounted) return;
    setState(() {
      _info = info;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final keys = _info.keys.where((k) => k != 'error').toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: keys.isEmpty
          ? ListView(children: const [SizedBox(height: 120), Center(child: Text('无法获取设备信息'))])
          : ListView.builder(
              padding: const EdgeInsets.only(top: 4, bottom: 24),
              itemCount: keys.length,
              itemBuilder: (_, i) {
                final k = keys[i];
                final v = _info[k] ?? '';
                return Card(
                  child: ListTile(
                    title: Text(_pretty(k)),
                    subtitle: SelectableText(v.isEmpty ? '—' : v),
                  ),
                );
              },
            ),
    );
  }

  String _pretty(String key) {
    if (_groupTitles.containsKey(key)) return _groupTitles[key]!;
    // snake_case / camelCase -> 可读标题
    final spaced = key
        .replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m.group(1)}')
        .replaceAll('_', ' ')
        .trim();
    return spaced.isEmpty ? key : spaced[0].toUpperCase() + spaced.substring(1);
  }
}
