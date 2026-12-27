import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 环境检测：root / Magisk / Xposed / 模拟器 / ADB / SELinux 一次性体检。
class EnvCheckToolPage extends StatefulWidget {
  const EnvCheckToolPage({super.key});

  @override
  State<EnvCheckToolPage> createState() => _EnvCheckToolPageState();
}

class _EnvCheckToolPageState extends State<EnvCheckToolPage> {
  Map<String, Object?> _data = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await nativeBridge.getEnvCheck();
    if (!mounted) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  bool _flag(String key) => _data[key] == true;

  List<String> _list(String key) {
    final v = _data[key];
    if (v is List) return v.map((e) => e.toString()).toList();
    return const [];
  }

  String _str(String key) => '${_data[key] ?? ''}';

  int _score() {
    var score = 0;
    if (_flag('rootAvailable')) score += 20;
    if (_flag('magisk')) score += 15;
    if (_list('suPaths').isNotEmpty) score += 10;
    if (_flag('xposedClass') || _list('xposedPackages').isNotEmpty) score += 15;
    if (!_flag('emulator')) score += 15;
    if (_str('selinux').toLowerCase() == 'enforcing') score += 10;
    if (!_flag('adbEnabled')) score += 5;
    if (!_flag('devOptions')) score += 10;
    return score;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '环境检测',
      actions: [
        IconButton(tooltip: '重新检测', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 72,
                          height: 72,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 70,
                                height: 70,
                                child: CircularProgressIndicator(
                                  value: _score() / 100,
                                  strokeWidth: 8,
                                  backgroundColor: cs.surfaceContainerHighest,
                                ),
                              ),
                              Text('${_score()}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('环境评分 / 100', style: Theme.of(context).textTheme.titleMedium),
                              const SizedBox(height: 4),
                              Text(
                                '基于 root、Magisk、Xposed、模拟器、SELinux、调试开关综合评估。评分越高代表环境特征越明显（非安全评分）。',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SectionLabel('检测结果'),
                _checkTile(context, 'Root', _flag('rootAvailable'),
                    subtitle: _list('suPaths').isEmpty ? '未发现 su 可执行文件' : 'su 路径：${_list('suPaths').join('、')}'),
                _checkTile(context, 'Magisk', _flag('magisk'),
                    subtitle: _flag('magisk') ? '模块数：${_data['moduleCount'] ?? 0}' : '未检测到 Magisk'),
                _checkTile(
                  context,
                  'Xposed / LSPosed',
                  _flag('xposedClass') || _list('xposedPackages').isNotEmpty,
                  subtitle: [
                    if (_list('xposedPackages').isNotEmpty) '已安装：${_list('xposedPackages').join('、')}',
                    if (_flag('xposedClass')) '检测到 XposedBridge 类',
                    if (!_flag('xposedClass') && _list('xposedPackages').isEmpty) '未检测到框架',
                  ].join('；'),
                ),
                _checkTile(context, '模拟器', _flag('emulator'),
                    subtitle: _flag('emulator') ? '检测到模拟器特征（驱动/属性/设备节点）' : '未发现模拟器特征'),
                _checkTile(context, 'ADB 调试', _flag('adbEnabled')),
                _checkTile(context, '开发者选项', _flag('devOptions')),
                _checkTile(
                  context,
                  'SELinux',
                  _str('selinux').toLowerCase() == 'enforcing',
                  trueText: 'Enforcing',
                  falseText: _str('selinux').isEmpty ? '未知' : _str('selinux'),
                  subtitle: _str('selinux').toLowerCase() == 'enforcing' ? '强制模式（正常）' : '非强制模式',
                ),
                const SectionLabel('设备指纹'),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        InfoRow('厂商 / 型号', '${_str('manufacturer')} ${_str('model')}'),
                        InfoRow('硬件', _str('hardware')),
                        InfoRow('Android SDK', _str('sdkInt')),
                        InfoRow('安全补丁', _str('securityPatch')),
                        InfoRow('内核', _str('kernel')),
                        InfoRow('Bootloader', _str('bootloader')),
                        InfoRow('指纹', _str('fingerprint'), monospace: true),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _checkTile(
    BuildContext context,
    String title,
    bool ok, {
    String? subtitle,
    String trueText = '检测到',
    String falseText = '未检测到',
  }) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: ListTile(
        dense: true,
        leading: Icon(
          ok ? Icons.check_circle : Icons.remove_circle_outline,
          color: ok ? cs.primary : cs.onSurfaceVariant,
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle ?? (ok ? trueText : falseText)),
        trailing: Text(
          ok ? trueText : falseText,
          style: TextStyle(color: ok ? cs.primary : cs.onSurfaceVariant, fontWeight: FontWeight.w600, fontSize: 12),
        ),
      ),
    );
  }
}
