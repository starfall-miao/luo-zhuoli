import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 虚拟内存：查看 swap / zram 状态，调整 swappiness（需 root）。
class VirtualMemoryToolPage extends StatefulWidget {
  const VirtualMemoryToolPage({super.key});

  @override
  State<VirtualMemoryToolPage> createState() => _VirtualMemoryToolPageState();
}

class _VirtualMemoryToolPageState extends State<VirtualMemoryToolPage> {
  bool _loading = true;
  String _swapsRaw = '';
  String _meminfoRaw = '';
  String _swappinessRaw = '';
  String _zramRaw = '';
  double _swappiness = 60;
  double _origSwappiness = 60;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String> _readProc(String path) async {
    final content = await nativeBridge.readFile(path);
    if (content.trim().isNotEmpty) return content;
    final r = await nativeBridge.runShell('cat $path 2>/dev/null');
    if ((r['stdout'] ?? '').trim().isNotEmpty) return r['stdout']!;
    final rr = await nativeBridge.runShell('cat $path 2>/dev/null', useRoot: true);
    return rr['stdout'] ?? '';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final swaps = await _readProc('/proc/swaps');
    final meminfo = await _readProc('/proc/meminfo');
    final swappiness = await _readProc('/proc/sys/vm/swappiness');
    final zram = await _readProc('/sys/block/zram0/disksize');
    if (!mounted) return;
    final parsed = int.tryParse(swappiness.trim());
    setState(() {
      _swapsRaw = swaps;
      _meminfoRaw = meminfo;
      _swappinessRaw = swappiness.trim();
      _zramRaw = zram.trim();
      if (parsed != null) {
        _swappiness = parsed.toDouble();
        _origSwappiness = parsed.toDouble();
      }
      _loading = false;
    });
  }

  int? _memKb(String key) {
    for (final line in _meminfoRaw.split('\n')) {
      if (line.startsWith('$key:')) {
        final m = RegExp(r'(\d+)').firstMatch(line.substring(key.length + 1));
        if (m != null) return int.tryParse(m.group(1)!);
      }
    }
    return null;
  }

  String _memVal(String key) {
    final kb = _memKb(key);
    return kb == null ? '—' : humanSize(kb * 1024);
  }

  List<(String, String, String)> _parseSwaps() {
    final out = <(String, String, String)>[];
    for (final line in _swapsRaw.split('\n')) {
      final t = line.trim();
      if (t.isEmpty || t.startsWith('Filename')) continue;
      final parts = t.split(RegExp(r'\s+'));
      if (parts.length >= 4) {
        final sizeKb = int.tryParse(parts[2]) ?? 0;
        final usedKb = int.tryParse(parts[3]) ?? 0;
        out.add((parts[0], humanSize(sizeKb * 1024), humanSize(usedKb * 1024)));
      }
    }
    return out;
  }

  Future<void> _applySwappiness() async {
    if (_applying) return;
    setState(() => _applying = true);
    final v = _swappiness.round();
    final r = await nativeBridge.runShell('echo $v > /proc/sys/vm/swappiness', useRoot: true);
    if (!mounted) return;
    setState(() => _applying = false);
    if (r['exitCode'] == '0') {
      setState(() => _origSwappiness = _swappiness);
      toolToast(context, 'swappiness 已设为 $v');
      _load();
    } else {
      toolToast(context, '设置失败（需要 root）：${'${r['stderr'] ?? ''}'.trim()}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final swaps = _parseSwaps();
    final zramBytes = int.tryParse(_zramRaw) ?? 0;
    return ToolScaffold(
      title: '虚拟内存',
      actions: [
        IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                const SectionLabel('内存与交换区'),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        InfoRow('物理内存总量', _memVal('MemTotal')),
                        InfoRow('可用内存', _memVal('MemAvailable')),
                        InfoRow('Swap 总量', _memVal('SwapTotal')),
                        InfoRow('Swap 空闲', _memVal('SwapFree')),
                        InfoRow(
                          'Swap 已用',
                          (_memKb('SwapTotal') != null && _memKb('SwapFree') != null)
                              ? humanSize(((_memKb('SwapTotal')! - _memKb('SwapFree')!).clamp(0, 1 << 40)) * 1024)
                              : '—',
                        ),
                        if (zramBytes > 0) InfoRow('zram0 大小', humanSize(zramBytes)),
                        InfoRow('当前 swappiness', _swappinessRaw.isEmpty ? '—' : _swappinessRaw),
                      ],
                    ),
                  ),
                ),
                const SectionLabel('交换区列表（/proc/swaps）'),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: swaps.isEmpty
                        ? const Text('当前没有启用的交换区')
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Expanded(flex: 3, child: Text('设备', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                                  Expanded(flex: 2, child: Text('大小', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                                  Expanded(flex: 2, child: Text('已用', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                                ],
                              ),
                              const Divider(height: 14),
                              for (final (dev, size, used) in swaps)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 3),
                                  child: Row(
                                    children: [
                                      Expanded(flex: 3, child: Text(dev, style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
                                      Expanded(flex: 2, child: Text(size, style: const TextStyle(fontSize: 12))),
                                      Expanded(flex: 2, child: Text(used, style: const TextStyle(fontSize: 12))),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),
                const SectionLabel('调整 swappiness（0–200）'),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Slider(
                                value: _swappiness.clamp(0, 200).toDouble(),
                                min: 0,
                                max: 200,
                                divisions: 200,
                                label: '${_swappiness.round()}',
                                onChanged: (v) => setState(() => _swappiness = v),
                              ),
                            ),
                            SizedBox(width: 44, child: Text('${_swappiness.round()}', textAlign: TextAlign.end)),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _swappiness <= 20
                                    ? '更倾向保留物理内存（少用 swap）'
                                    : _swappiness >= 140
                                        ? '更积极地把匿名页换出到 swap'
                                        : '默认区间（60 左右）',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: _applying || _swappiness == _origSwappiness ? null : _applySwappiness,
                              child: _applying
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Text('应用'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Text(
                    'swappiness 控制内核回收匿名页的积极程度，越大越容易使用 swap。修改需要 root，重启后恢复系统默认值。',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ),
              ],
            ),
    );
  }
}
