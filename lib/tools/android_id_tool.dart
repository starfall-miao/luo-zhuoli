import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 安卓 ID 修改：读取 / 随机生成 / 设置 Settings.Secure.ANDROID_ID（需 root）。
class AndroidIdToolPage extends StatefulWidget {
  const AndroidIdToolPage({super.key});

  @override
  State<AndroidIdToolPage> createState() => _AndroidIdToolPageState();
}

class _AndroidIdToolPageState extends State<AndroidIdToolPage> {
  final _input = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  String _current = '';

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    setState(() => _loading = true);
    final r = await nativeBridge.runShell('settings get secure android_id', useRoot: true);
    if (!mounted) return;
    setState(() {
      _current = (r['stdout'] ?? '').trim();
      _loading = false;
    });
  }

  String _randomHex(int len) {
    final rng = Random.secure();
    const hex = '0123456789abcdef';
    return List.generate(len, (_) => hex[rng.nextInt(16)]).join();
  }

  Future<void> _apply() async {
    final value = _input.text.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{8,32}$').hasMatch(value)) {
      toolToast(context, '请输入 8–32 位十六进制字符串');
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    final r = await nativeBridge.runShell("settings put secure android_id '$value'", useRoot: true);
    if (!mounted) return;
    setState(() => _busy = false);
    toolToast(context, (r['exitCode'] ?? '-1') == '0' ? '已写入新的安卓 ID（部分应用需清数据后生效）' : '写入失败（需要 root）');
    if ((r['exitCode'] ?? '-1') == '0') await _read();
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: '安卓 ID',
      actions: [IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _read)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Text('修改 Settings.Secure.ANDROID_ID（安卓 ID）。需要 root 权限；修改后部分应用需清除数据或重装才会读取新值。'),
                ),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('当前安卓 ID', style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                _current.isEmpty ? '—' : _current,
                                style: const TextStyle(fontFamily: 'monospace', fontSize: 15, fontWeight: FontWeight.w700),
                              ),
                            ),
                            IconButton(
                              tooltip: '复制',
                              icon: const Icon(Icons.copy_outlined, size: 18),
                              onPressed: _current.isEmpty
                                  ? null
                                  : () async {
                                      await Clipboard.setData(ClipboardData(text: _current));
                                      if (mounted) toolToast(context, '已复制');
                                    },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SectionLabel('设为新值'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _input,
                    style: const TextStyle(fontFamily: 'monospace'),
                    decoration: const InputDecoration(
                      labelText: '16 位十六进制（如 a1b2c3d4e5f60718）',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => setState(() => _input.text = _randomHex(16)),
                          icon: const Icon(Icons.casino_outlined, size: 18),
                          label: const Text('随机生成'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _apply,
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: Text(_busy ? '写入中…' : '应用'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
