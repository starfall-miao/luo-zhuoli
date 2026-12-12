import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'widgets.dart';

/// 网络工具集：Ping / 端口扫描 / 局域网扫描 / IP 信息 / 网速测试。

// ---------------------------------------------------------------------------
// Ping
// ---------------------------------------------------------------------------

class PingToolPage extends StatefulWidget {
  const PingToolPage({super.key});

  @override
  State<PingToolPage> createState() => _PingToolPageState();
}

class _PingToolPageState extends State<PingToolPage> {
  final _host = TextEditingController(text: 'www.baidu.com');
  int _count = 4;
  List<String> _lines = [];
  bool _running = false;
  Process? _process;

  Future<void> _start() async {
    if (_running) return;
    final host = _host.text.trim();
    if (host.isEmpty) {
      toolToast(context, '请输入目标主机');
      return;
    }
    setState(() {
      _running = true;
      _lines = ['> ping -c $_count $host'];
    });
    try {
      final p = _process = await Process.start('ping', ['-c', '$_count', '-W', '2', host]);
      p.stdout.transform(const SystemEncoding().decoder).transform(const LineSplitter()).listen(
        (line) {
          if (line.trim().isNotEmpty) setState(() => _lines.add(line));
        },
      );
      p.stderr.transform(const SystemEncoding().decoder).transform(const LineSplitter()).listen((line) {
        if (line.trim().isNotEmpty) setState(() => _lines.add('⚠ $line'));
      });
      final code = await p.exitCode;
      setState(() {
        _lines.add('> 已结束，退出码 $code');
        _running = false;
      });
    } catch (e) {
      setState(() {
        _lines.add('⚠ 无法执行 ping：$e');
        _running = false;
      });
    }
  }

  void _stop() {
    _process?.kill();
    setState(() {
      _running = false;
      _lines.add('> 已手动终止');
    });
  }

  @override
  void dispose() {
    _process?.kill();
    _host.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: 'Ping',
      actions: [IconButton(icon: Icon(_running ? Icons.stop_circle : Icons.play_circle), tooltip: _running ? '终止' : '开始', onPressed: _running ? _stop : _start)],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                Expanded(child: TextField(controller: _host, decoration: const InputDecoration(labelText: '目标主机 / IP', border: OutlineInputBorder(), isDense: true))),
                const SizedBox(width: 10),
                for (final n in const [4, 10, 50])
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: ChoiceChip(label: Text('$n'), selected: _count == n, onSelected: _running ? null : (_) => setState(() => _count = n)),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _lines.length,
                itemBuilder: (_, i) => SelectableText(
                  _lines[i],
                  style: TextStyle(fontFamily: 'monospace', fontSize: 12.5, color: _lines[i].startsWith('>') || _lines[i].startsWith('⚠') ? Theme.of(context).colorScheme.primary : null),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 端口扫描
// ---------------------------------------------------------------------------

class PortScanToolPage extends StatefulWidget {
  const PortScanToolPage({super.key});

  @override
  State<PortScanToolPage> createState() => _PortScanToolPageState();
}

class _PortScanToolPageState extends State<PortScanToolPage> {
  final _host = TextEditingController(text: '127.0.0.1');
  final _custom = TextEditingController();
  bool _useCommon = true;
  bool _running = false;
  Map<int, bool> _results = {}; // 端口 → 是否开放
  int _done = 0;
  int _total = 0;

  static const _commonPorts = <int, String>{
    21: 'FTP', 22: 'SSH', 23: 'Telnet', 25: 'SMTP', 53: 'DNS', 80: 'HTTP', 110: 'POP3',
    143: 'IMAP', 443: 'HTTPS', 465: 'SMTPS', 587: 'SMTP', 993: 'IMAPS', 995: 'POP3S',
    1080: 'Socks', 1433: 'MSSQL', 1521: 'Oracle', 3306: 'MySQL', 3389: 'RDP',
    5432: 'PostgreSQL', 6379: 'Redis', 8080: 'HTTP 备用', 8443: 'HTTPS 备用', 8888: 'HTTP 备用',
    27017: 'MongoDB', 5555: 'ADB', 5037: 'ADB Server',
  };

  List<int> get _ports {
    if (_useCommon) return _commonPorts.keys.toList();
    return _custom.text.split(RegExp(r'[,\s、]+')).map((s) => int.tryParse(s.trim())).whereType<int>().where((p) => p > 0 && p < 65536).toSet().toList();
  }

  Future<void> _scan() async {
    if (_running) return;
    final host = _host.text.trim();
    final ports = _ports;
    if (host.isEmpty || ports.isEmpty) {
      toolToast(context, '请输入主机与端口');
      return;
    }
    setState(() {
      _running = true;
      _results = {};
      _done = 0;
      _total = ports.length;
    });
    final results = <int, bool>{};
    await Future.wait(ports.map((port) async {
      try {
        final socket = await Socket.connect(host, port, timeout: const Duration(milliseconds: 800));
        socket.destroy();
        results[port] = true;
      } catch (_) {
        results[port] = false;
      }
      if (mounted) setState(() { _done++; _results = Map.of(results); });
    }));
    if (mounted) setState(() => _running = false);
  }

  @override
  void dispose() {
    _host.dispose();
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final open = _results.entries.where((e) => e.value).toList()..sort((a, b) => a.key.compareTo(b.key));
    return ToolScaffold(
      title: '端口扫描',
      actions: [IconButton(icon: Icon(_running ? Icons.stop_circle : Icons.radar), tooltip: _running ? '扫描中…' : '开始扫描', onPressed: _running ? null : _scan)],
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(controller: _host, decoration: const InputDecoration(labelText: '目标主机 / IP', border: OutlineInputBorder(), isDense: true)),
          ),
          SwitchListTile(
            title: const Text('使用常用端口表（${_commonPorts.length} 个）'),
            subtitle: const Text('关闭后可在下方自定义端口'),
            value: _useCommon,
            onChanged: (v) => setState(() => _useCommon = v),
          ),
          if (!_useCommon)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(controller: _custom, decoration: const InputDecoration(labelText: '自定义端口（逗号/空格分隔）', border: OutlineInputBorder(), isDense: true)),
            ),
          if (_total > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text('进度：$_done / $_total', style: Theme.of(context).textTheme.bodySmall),
            ),
          const SectionLabel('开放端口'),
          if (open.isEmpty && !_running && _done > 0) const Padding(padding: EdgeInsets.all(16), child: Text('未发现开放端口')),
          for (final e in open)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: ListTile(
                dense: true,
                leading: Icon(Icons.check_circle, color: cs.primary),
                title: Text('端口 ${e.key}', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(_commonPorts[e.key] ?? '未知服务'),
                trailing: Text('开放', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 局域网扫描
// ---------------------------------------------------------------------------

class LanScanToolPage extends StatefulWidget {
  const LanScanToolPage({super.key});

  @override
  State<LanScanToolPage> createState() => _LanScanToolPageState();
}

class _LanScanToolPageState extends State<LanScanToolPage> {
  final _subnetCtrl = TextEditingController();
  bool _running = false;
  int _scanned = 0;
  final List<(String, int)> _found = [];

  String get _subnet => _subnetCtrl.text.trim();

  @override
  void dispose() {
    _subnetCtrl.dispose();
    super.dispose();
  }

  Future<String?> _detectSubnet() async {
    try {
      final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
      for (final it in interfaces) {
        for (final addr in it.addresses) {
          final s = addr.address;
          if (!s.startsWith('127.')) {
            final parts = s.split('.');
            if (parts.length == 4) return '${parts[0]}.${parts[1]}.${parts[2]}';
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _scan() async {
    if (_running) return;
    var subnet = _subnet.trim();
    if (subnet.isEmpty) {
      final detected = await _detectSubnet();
      if (detected == null) {
        if (mounted) toolToast(context, '无法获取本机网段，请手动输入');
        return;
      }
      subnet = detected;
      setState(() => _subnetCtrl.text = detected);
    }
    setState(() {
      _running = true;
      _scanned = 0;
      _found.clear();
    });
    const probePorts = [80, 443, 5555, 8080];
    for (var host = 1; host <= 254; host += 40) {
      final batch = List.generate(40, (i) => host + i).where((h) => h <= 254).toList();
      await Future.wait(batch.map((h) async {
        final ip = '$subnet.$h';
        for (final port in probePorts) {
          try {
            final socket = await Socket.connect(ip, port, timeout: const Duration(milliseconds: 350));
            socket.destroy();
            if (mounted) {
              setState(() {
                _found.add((ip, port));
                _found.sort((a, b) => a.$1.compareTo(b.$1));
              });
            }
            return;
          } catch (_) {
            // 该端口关闭，继续尝试
          }
        }
        if (mounted) setState(() => _scanned++);
      }));
    }
    if (mounted) {
      setState(() => _running = false);
      toolToast(context, '扫描完成：发现 ${_found.length} 台设备');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '局域网扫描',
      fab: FloatingActionButton.extended(
        onPressed: _running ? null : _scan,
        icon: _running ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.radar),
        label: Text(_running ? '$_scanned / 254' : '开始扫描'),
      ),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _subnetCtrl,
              decoration: const InputDecoration(
                labelText: '网段（如 192.168.1）',
                helperText: '留空自动检测本机网段',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SectionLabel('发现的设备'),
          if (_found.isEmpty && !_running) const Padding(padding: EdgeInsets.all(16), child: Text('尚未扫描。将探测每个地址的 80/443/5555/8080 端口。')),
          for (final (ip, port) in _found)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: ListTile(
                dense: true,
                leading: Icon(Icons.devices_other, color: cs.primary),
                title: Text(ip, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600)),
                subtitle: Text('响应端口 $port'),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// IP 信息
// ---------------------------------------------------------------------------

class IpInfoToolPage extends StatefulWidget {
  const IpInfoToolPage({super.key});

  @override
  State<IpInfoToolPage> createState() => _IpInfoToolPageState();
}

class _IpInfoToolPageState extends State<IpInfoToolPage> {
  String _publicIp = '查询中…';
  final List<(String, String)> _interfaces = [];

  @override
  void initState() {
    super.initState();
    _loadInterfaces();
    _loadPublicIp();
  }

  Future<void> _loadInterfaces() async {
    try {
      final list = await NetworkInterface.list(includeLoopback: true, includeInternal: true);
      setState(() {
        _interfaces
          ..clear()
          ..addAll([
            for (final it in list)
              for (final addr in it.addresses) (it.name, addr.address),
          ]);
      });
    } catch (e) {
      setState(() => _interfaces.add(('错误', e.toString())));
    }
  }

  Future<void> _loadPublicIp() async {
    const urls = ['https://ifconfig.me/ip', 'https://api.ipify.org', 'https://myip.ipip.net/ip'];
    for (final url in urls) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
        final req = await client.getUrl(Uri.parse(url));
        req.headers.set('User-Agent', 'curl/8.0');
        final res = await req.close();
        if (res.statusCode == 200) {
          final body = await res.transform(const SystemEncoding().decoder).join();
          final ip = body.trim();
          if (ip.isNotEmpty && ip.length < 60) {
            if (mounted) setState(() => _publicIp = ip);
            client.close();
            return;
          }
        }
        client.close();
      } catch (_) {
        // 尝试下一个
      }
    }
    if (mounted) setState(() => _publicIp = '查询失败（无网络或接口不可用）');
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: 'IP 信息',
      actions: [IconButton(icon: const Icon(Icons.refresh), tooltip: '刷新', onPressed: () { setState(() => _publicIp = '查询中…'); _loadPublicIp(); _loadInterfaces(); })],
      body: ListView(
        children: [
          Card(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Text('公网 IP', style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 4),
                  SelectableText(
                    _publicIp,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary),
                  ),
                ],
              ),
            ),
          ),
          const SectionLabel('本机网络接口'),
          for (final (name, addr) in _interfaces)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: ListTile(
                dense: true,
                title: Text(name),
                subtitle: Text(addr, style: const TextStyle(fontFamily: 'monospace')),
                trailing: IconButton(
                  icon: const Icon(Icons.copy_outlined, size: 18),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: addr));
                    toolToast(context, '已复制 $addr');
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 网速测试（下载测速）
// ---------------------------------------------------------------------------

class SpeedTestToolPage extends StatefulWidget {
  const SpeedTestToolPage({super.key});

  @override
  State<SpeedTestToolPage> createState() => _SpeedTestToolPageState();
}

class _SpeedTestToolPageState extends State<SpeedTestToolPage> {
  int _sizeMb = 10;
  bool _running = false;
  double _progress = 0;
  double _mbps = 0;
  String _status = '';

  Future<void> _start() async {
    if (_running) return;
    setState(() {
      _running = true;
      _progress = 0;
      _mbps = 0;
      _status = '连接测速服务器…';
    });
    final totalBytes = _sizeMb * 1024 * 1024;
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      final uri = Uri.parse('https://speed.cloudflare.com/__down?bytes=$totalBytes');
      final req = await client.getUrl(uri);
      final res = await req.close();
      final sw = Stopwatch()..start();
      var received = 0;
      await for (final chunk in res) {
        received += chunk.length;
        if (mounted) {
          setState(() {
            _progress = received / totalBytes;
            final secs = sw.elapsedMilliseconds / 1000;
            if (secs > 0.3) _mbps = (received * 8 / 1000000) / secs;
            _status = '已下载 ${humanSize(received)}';
          });
        }
      }
      sw.stop();
      final secs = sw.elapsedMilliseconds / 1000;
      if (mounted) {
        setState(() {
          _mbps = secs > 0 ? (received * 8 / 1000000) / secs : 0;
          _status = '完成：${humanSize(received)}，用时 ${secs.toStringAsFixed(2)} s';
          _running = false;
        });
      }
      client.close();
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = '测速失败：$e';
          _running = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '网速测试（下载）',
      body: ListView(
        children: [
          const SectionLabel('测试文件大小'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              children: [
                for (final n in const [5, 10, 25])
                  ChoiceChip(label: Text('$n MB'), selected: _sizeMb == n, onSelected: _running ? null : (_) => setState(() => _sizeMb = n)),
              ],
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: 200,
            height: 200,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 190,
                  height: 190,
                  child: CircularProgressIndicator(
                    value: _progress,
                    strokeWidth: 12,
                    backgroundColor: cs.surfaceContainerHighest,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_mbps.toStringAsFixed(2), style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: cs.primary)),
                    Text('Mbps', style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: FilledButton.icon(
                onPressed: _running ? null : _start,
                icon: const Icon(Icons.speed),
                label: Text(_running ? '测试中…' : '开始测速'),
              ),
            ),
          ),
          Center(child: Text(_status, style: Theme.of(context).textTheme.bodySmall)),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
