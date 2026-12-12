import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 设备硬件工具集：传感器 / 电池 / 手电筒 / 振动 / 屏幕检测 / 直尺 / 水平仪 / 指南针。

// ---------------------------------------------------------------------------
// 传感器列表
// ---------------------------------------------------------------------------

class SensorListToolPage extends StatefulWidget {
  const SensorListToolPage({super.key});

  @override
  State<SensorListToolPage> createState() => _SensorListToolPageState();
}

class _SensorListToolPageState extends State<SensorListToolPage> {
  List<Map<String, Object?>> _sensors = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await nativeBridge.getSensorList();
    if (!mounted) return;
    setState(() {
      _sensors = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final live = _sensors.where((s) => s['streamKey'] != null).toList();
    final others = _sensors.where((s) => s['streamKey'] == null).toList();
    return ToolScaffold(
      title: '传感器（${_sensors.length}）',
      actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                const SectionLabel('支持实时数据（点击查看）'),
                for (final s in live)
                  Card(
                    margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.sensors, color: cs.primary),
                      title: Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${s['vendor']} · 版本 ${s['version']}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => SensorLivePage(name: '${s['name']}', streamKey: '${s['streamKey']}'),
                      )),
                    ),
                  ),
                const SectionLabel('其它传感器'),
                for (final s in others)
                  Card(
                    margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.sensors_off_outlined, color: cs.onSurfaceVariant),
                      title: Text('${s['name']}'),
                      subtitle: Text('${s['vendor']} · 精度 ${s['resolution']} · 量程 ${s['maxRange']}'),
                    ),
                  ),
                if (_sensors.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('未读取到传感器数据'))),
                const SizedBox(height: 20),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// 传感器实时数据
// ---------------------------------------------------------------------------

class SensorLivePage extends StatefulWidget {
  const SensorLivePage({super.key, required this.name, required this.streamKey});

  final String name;
  final String streamKey;

  @override
  State<SensorLivePage> createState() => _SensorLivePageState();
}

class _SensorLivePageState extends State<SensorLivePage> {
  List<double> _values = [];
  final List<double> _history = [];
  String _error = '';
  dynamic _subscription;

  static const _axisNames = ['X', 'Y', 'Z'];

  @override
  void initState() {
    super.initState();
    try {
      _subscription = nativeBridge.sensorStream(widget.streamKey).listen(
        (v) {
          if (!mounted) return;
          setState(() {
            _values = v;
            if (v.isNotEmpty) {
              _history.add(v.first);
              if (_history.length > 160) _history.removeAt(0);
            }
          });
        },
        onError: (e) {
          if (mounted) setState(() => _error = e.toString());
        },
      );
    } catch (e) {
      _error = e.toString();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final axisLabels = widget.streamKey == 'orientation'
        ? ['方位角', '俯仰', '横滚']
        : widget.streamKey == 'light' ? ['光照'] : widget.streamKey == 'pressure' ? ['气压'] : widget.streamKey == 'proximity' ? ['距离'] : _axisNames;
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: _error.isNotEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('无法读取：$_error')))
          : Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: CustomPaint(
                      painter: _LineChartPainter(_history, cs.primary),
                      size: Size.infinite,
                    ),
                  ),
                ),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        for (var i = 0; i < _values.length && i < axisLabels.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                SizedBox(width: 70, child: Text(axisLabels[i], style: TextStyle(color: cs.onSurfaceVariant))),
                                Expanded(
                                  child: Text(
                                    _values[i].toStringAsFixed(2),
                                    style: const TextStyle(fontFamily: 'monospace', fontSize: 18, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_values.isEmpty) const Text('等待数据…'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter(this.data, this.color);

  final List<double> data;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = color.withValues(alpha: 0.06);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)), bg);
    if (data.length < 2) return;
    var minV = data.reduce(math.min);
    var maxV = data.reduce(math.max);
    if (maxV - minV < 1e-9) {
      maxV += 1;
      minV -= 1;
    }
    final w = size.width - 24;
    final h = size.height - 24;
    final path = Path();
    for (var i = 0; i < data.length; i++) {
      final x = 12 + w * i / (data.length - 1);
      final y = 12 + h * (1 - (data[i] - minV) / (maxV - minV));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, stroke);
    final label = TextPainter(
      text: TextSpan(
        text: '最小 ${minV.toStringAsFixed(1)} ~ 最大 ${maxV.toStringAsFixed(1)}',
        style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.9)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset(12, 4));
  }

  @override
  bool shouldRepaint(_LineChartPainter oldDelegate) => true;
}

// ---------------------------------------------------------------------------
// 电池信息
// ---------------------------------------------------------------------------

class BatteryToolPage extends StatefulWidget {
  const BatteryToolPage({super.key});

  @override
  State<BatteryToolPage> createState() => _BatteryToolPageState();
}

class _BatteryToolPageState extends State<BatteryToolPage> {
  Map<String, Object?> _info = {};
  bool _loading = true;

  static const _statusNames = {
    1: '充电中', 2: '放电中', 3: '已充满', 4: '未在充电', 5: '未知',
  };
  static const _healthNames = {
    1: '未知', 2: '良好', 3: '过热', 4: '已损坏', 5: '电压过高', 6: '意外错误', 7: '过冷', 8: '看门狗',
  };
  static const _plugNames = {0: '电池供电', 1: 'AC 适配器', 2: 'USB', 4: '无线充电'};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final info = await nativeBridge.getBatteryInfo();
    if (!mounted) return;
    setState(() {
      _info = info;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final level = _info['level'];
    final capacity = _info['capacity'];
    final temp = _info['temperature'];
    final volt = _info['voltage'];
    return ToolScaffold(
      title: '电池信息',
      actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                const SizedBox(height: 20),
                SizedBox(
                  width: 170,
                  height: 170,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 168,
                        height: 168,
                        child: CircularProgressIndicator(
                          value: (level is num ? level.toDouble() : 0) / 100.0,
                          strokeWidth: 14,
                          backgroundColor: cs.surfaceContainerHighest,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${level ?? '?'}%', style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
                          Text(
                            '${_statusNames[_info['status'] is int ? _info['status'] as int : 5]} · ${_plugNames[_info['plugged'] is int ? _info['plugged'] as int : 0] ?? '未知'}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SectionLabel('详细信息'),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        InfoRow('健康状态', _healthNames[_info['health'] is int ? _info['health'] as int : 1] ?? '未知'),
                        InfoRow('电压', volt == null ? '未知' : '${(volt as num) / 1000} V'),
                        InfoRow('温度', temp == null ? '未知' : '${(temp as num) / 10} ℃'),
                        InfoRow('设计容量', capacity == null ? '未知' : '$capacity mAh'),
                        InfoRow('电池技术', '${_info['technology'] ?? '未知'}'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// 手电筒
// ---------------------------------------------------------------------------

class FlashlightToolPage extends StatefulWidget {
  const FlashlightToolPage({super.key});

  @override
  State<FlashlightToolPage> createState() => _FlashlightToolPageState();
}

class _FlashlightToolPageState extends State<FlashlightToolPage> {
  bool _on = false;

  Future<void> _toggle(bool target) async {
    final ok = await nativeBridge.setFlashlight(target);
    if (!mounted) return;
    setState(() => _on = ok && target);
    if (!ok) toolToast(context, '操作失败：设备可能无闪光灯或相机被占用');
  }

  @override
  void dispose() {
    if (_on) nativeBridge.setFlashlight(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '手电筒',
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: () => _toggle(!_on),
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _on ? cs.primary.withValues(alpha: 0.18) : cs.surfaceContainerHighest.withValues(alpha: 0.5),
                  border: Border.all(color: _on ? cs.primary : cs.outlineVariant, width: 3),
                ),
                child: Icon(_on ? Icons.flashlight_on : Icons.flashlight_off, size: 84, color: _on ? cs.primary : cs.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 24),
            Text(_on ? '已开启 · 点击关闭' : '已关闭 · 点击开启', style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 振动测试
// ---------------------------------------------------------------------------

class VibrateToolPage extends StatefulWidget {
  const VibrateToolPage({super.key});

  @override
  State<VibrateToolPage> createState() => _VibrateToolPageState();
}

class _VibrateToolPageState extends State<VibrateToolPage> {
  double _ms = 200;
  double _amplitude = -1;

  Future<void> _vibrate() async {
    final ok = await nativeBridge.vibrate(_ms.round(), amplitude: _amplitude.round());
    if (!mounted) return;
    if (!ok) toolToast(context, '振动失败：设备可能不支持');
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: '振动测试',
      body: ListView(
        children: [
          const SectionLabel('快速测试'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (label, ms) in const [('轻点 50ms', 50), ('短振 200ms', 200), ('长振 600ms', 600), ('超长 1200ms', 1200)])
                  OutlinedButton(onPressed: () => nativeBridge.vibrate(ms), child: Text(label)),
              ],
            ),
          ),
          const SectionLabel('自定义'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Text('时长'),
                Expanded(
                  child: Slider(
                    value: _ms,
                    min: 10,
                    max: 2000,
                    divisions: 199,
                    label: '${_ms.round()} ms',
                    onChanged: (v) => setState(() => _ms = v),
                  ),
                ),
                SizedBox(width: 64, child: Text('${_ms.round()} ms', textAlign: TextAlign.end)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Text('强度'),
                Expanded(
                  child: Slider(
                    value: _amplitude,
                    min: -1,
                    max: 255,
                    divisions: 256,
                    label: _amplitude < 0 ? '默认' : '${_amplitude.round()}',
                    onChanged: (v) => setState(() => _amplitude = v),
                  ),
                ),
                SizedBox(width: 64, child: Text(_amplitude < 0 ? '默认' : '${_amplitude.round()}', textAlign: TextAlign.end)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(onPressed: _vibrate, icon: const Icon(Icons.vibration), label: Text('振动 ${_ms.round()} ms')),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 屏幕检测（坏点 / 漏光 / 亮度均匀性）
// ---------------------------------------------------------------------------

class ScreenTestToolPage extends StatefulWidget {
  const ScreenTestToolPage({super.key});

  @override
  State<ScreenTestToolPage> createState() => _ScreenTestToolPageState();
}

class _ScreenTestToolPageState extends State<ScreenTestToolPage> {
  static const _colors = <(Color, String)>[
    (Colors.white, '白色 · 检测暗点坏点'),
    (Colors.red, '红色 · 检测坏点'),
    (Colors.green, '绿色 · 检测烧屏'),
    (Colors.blue, '蓝色 · 检测坏点'),
    (Color(0xFF808080), '中灰 · 检测均匀性'),
    (Color(0xFF202020), '深灰 · 检测亮度'),
    (Colors.black, '黑色 · 检测漏光'),
  ];
  int _idx = 0;
  bool _hintVisible = true;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _hintVisible = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final (color, desc) = _colors[_idx];
    return Scaffold(
      backgroundColor: color,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _idx = (_idx + 1) % _colors.length),
        onLongPress: () => Navigator.of(context).pop(),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 48,
              child: AnimatedOpacity(
                opacity: _hintVisible ? 1 : 0,
                duration: const Duration(milliseconds: 700),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(20)),
                    child: Text(
                      '${_idx + 1} / ${_colors.length} · $desc\n点按切换 · 长按退出',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 直尺
// ---------------------------------------------------------------------------

class RulerToolPage extends StatefulWidget {
  const RulerToolPage({super.key});

  @override
  State<RulerToolPage> createState() => _RulerToolPageState();
}

class _RulerToolPageState extends State<RulerToolPage> {
  double _xdpi = 0;
  double _calibration = 1.0;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final info = await nativeBridge.getScreenInfo();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _xdpi = (info['xdpi'] as num?)?.toDouble() ?? 0;
      _calibration = prefs.getDouble('ruler_calibration') ?? 1.0;
      _loaded = true;
    });
  }

  Future<void> _saveCal(double v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('ruler_calibration', v);
  }

  double get _mmPerPx => _xdpi > 0 ? 25.4 / _xdpi * _calibration : 0;

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final widthMm = _mmPerPx > 0 ? screenW * _mmPerPx : 0.0;
    return ToolScaffold(
      title: '直尺',
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('屏幕物理宽度：${widthMm.toStringAsFixed(1)} mm（约 ${widthMm / 10} cm）', style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('将物体一端贴住屏幕左缘，沿顶部刻度读数。', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loaded && _mmPerPx > 0
                ? CustomPaint(
                    painter: _RulerPainter(mmPerPx: _mmPerPx),
                    size: Size.infinite,
                  )
                : const Center(child: CircularProgressIndicator()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              children: [
                Text('刻度校准（与真实直尺对比微调）', style: Theme.of(context).textTheme.bodySmall),
                Slider(
                  value: _calibration,
                  min: 0.9,
                  max: 1.1,
                  divisions: 200,
                  label: '${(_calibration * 100).toStringAsFixed(1)}%',
                  onChanged: (v) {
                    setState(() => _calibration = v);
                    _saveCal(v);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({required this.mmPerPx});

  final double mmPerPx;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0xFF5B6472)
      ..strokeWidth = 1.4;
    final major = Paint()
      ..color = const Color(0xFF10161F)
      ..strokeWidth = 2.0;
    final label = TextPainter(textDirection: TextDirection.ltr);
    const top = 26.0;
    canvas.drawLine(const Offset(0, top), Offset(size.width, top), major);
    var mm = 0;
    while (true) {
      final x = mm * mmPerPx;
      if (x > size.width) break;
      final isCm = mm % 10 == 0;
      final isMid = mm % 5 == 0;
      final len = isCm ? 44.0 : isMid ? 28.0 : 16.0;
      canvas.drawLine(Offset(x, top), Offset(x, top + len), isCm ? major : line);
      if (isCm) {
        label.text = TextSpan(text: '$mm', style: const TextStyle(fontSize: 10, color: Color(0xFF10161F)));
        label.layout();
        label.paint(canvas, Offset(x - label.width / 2, top + len + 6));
        if (mm > 0) {
          label.text = TextSpan(text: '${mm / 10}', style: const TextStyle(fontSize: 9, color: Color(0xFF6B7280)));
          label.layout();
          label.paint(canvas, Offset(x - label.width / 2, top + len + 22));
        }
      }
      mm++;
    }
    // 英寸（底部）
    var inch = 0.0;
    while (true) {
      final x = inch * 25.4 * mmPerPx;
      if (x > size.width) break;
      canvas.drawLine(Offset(x, 0), Offset(x, top), line);
      if (inch > 0) {
        label.text = TextSpan(text: '$inch"', style: const TextStyle(fontSize: 9, color: Color(0xFF6B7280)));
        label.layout();
        label.paint(canvas, Offset(x - label.width / 2, 0));
      }
      inch += 0.5;
    }
  }

  @override
  bool shouldRepaint(_RulerPainter oldDelegate) => oldDelegate.mmPerPx != mmPerPx;
}

// ---------------------------------------------------------------------------
// 水平仪
// ---------------------------------------------------------------------------

class LevelToolPage extends StatefulWidget {
  const LevelToolPage({super.key});

  @override
  State<LevelToolPage> createState() => _LevelToolPageState();
}

class _LevelToolPageState extends State<LevelToolPage> {
  List<double> _values = [];
  String _error = '';
  dynamic _subscription;

  @override
  void initState() {
    super.initState();
    try {
      _subscription = nativeBridge.sensorStream('orientation').listen(
        (v) {
          if (mounted) setState(() => _values = v);
        },
        onError: (e) {
          if (mounted) setState(() => _error = e.toString());
        },
      );
    } catch (e) {
      _error = e.toString();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  double get _pitch => _values.length > 1 ? _values[1] : 0;
  double get _roll => _values.length > 2 ? _values[2] : 0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final flat = _pitch.abs() < 0.8 && _roll.abs() < 0.8;
    return ToolScaffold(
      title: '水平仪',
      body: _error.isNotEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('无法读取传感器：$_error')))
          : Column(
              children: [
                Expanded(
                  child: Center(
                    child: CustomPaint(
                      painter: _BubbleLevelPainter(pitch: _pitch, roll: _roll, ok: flat, okColor: cs.primary, badColor: cs.error),
                      size: const Size(320, 320),
                    ),
                  ),
                ),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            Column(children: [
                              const Text('前后俯仰'),
                              Text('${_pitch.toStringAsFixed(1)}°', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: cs.primary)),
                            ]),
                            Column(children: [
                              const Text('左右横滚'),
                              Text('${_roll.toStringAsFixed(1)}°', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: cs.primary)),
                            ]),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(flat ? '✓ 已放平' : '未放平', style: TextStyle(fontWeight: FontWeight.w700, color: flat ? cs.primary : cs.error)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _BubbleLevelPainter extends CustomPainter {
  _BubbleLevelPainter({required this.pitch, required this.roll, required this.ok, required this.okColor, required this.badColor});

  final double pitch;
  final double roll;
  final bool ok;
  final Color okColor;
  final Color badColor;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 10;
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFF4B5563);
    canvas.drawCircle(c, r, frame);
    canvas.drawCircle(c, r * 0.55, frame..strokeWidth = 1.5);
    canvas.drawCircle(c, 14, frame..strokeWidth = 2);

    final clampedPitch = pitch.clamp(-45.0, 45.0) / 45.0;
    final clampedRoll = roll.clamp(-45.0, 45.0) / 45.0;
    final bubbleOffset = Offset(clampedRoll * r * 0.82, -clampedPitch * r * 0.82);

    final bubble = Paint()..color = (ok ? okColor : badColor).withValues(alpha: 0.85);
    canvas.drawCircle(c + bubbleOffset, 22, bubble);
    final shine = Paint()..color = Colors.white.withValues(alpha: 0.45);
    canvas.drawCircle(c + bubbleOffset + const Offset(-6, -7), 7, shine);

    final cross = Paint()
      ..color = const Color(0xFF9CA3AF)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(c.dx - 16, c.dy), Offset(c.dx + 16, c.dy), cross);
    canvas.drawLine(Offset(c.dx, c.dy - 16), Offset(c.dx, c.dy + 16), cross);
  }

  @override
  bool shouldRepaint(_BubbleLevelPainter oldDelegate) => true;
}

// ---------------------------------------------------------------------------
// 指南针
// ---------------------------------------------------------------------------

class CompassToolPage extends StatefulWidget {
  const CompassToolPage({super.key});

  @override
  State<CompassToolPage> createState() => _CompassToolPageState();
}

class _CompassToolPageState extends State<CompassToolPage> {
  List<double> _values = [];
  String _error = '';
  dynamic _subscription;

  static const _dirNames = [
    '北', '北东北', '东北', '东东北', '东', '东东南', '东南', '南东南',
    '南', '南西南', '西南', '西西南', '西', '西西北', '西北', '北西北',
  ];

  @override
  void initState() {
    super.initState();
    try {
      _subscription = nativeBridge.sensorStream('orientation').listen(
        (v) {
          if (mounted) setState(() => _values = v);
        },
        onError: (e) {
          if (mounted) setState(() => _error = e.toString());
        },
      );
    } catch (e) {
      _error = e.toString();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  double get _azimuth => _values.isNotEmpty ? _values[0] : 0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final az = _azimuth;
    final dirIdx = ((az / 22.5).round() % 16 + 16) % 16;
    return ToolScaffold(
      title: '指南针',
      body: _error.isNotEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('无法读取传感器：$_error')))
          : Column(
              children: [
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: 320,
                      height: 320,
                      child: CustomPaint(
                        painter: _CompassPainter(azimuth: az, primary: cs.primary, error: cs.error),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 28),
                  child: Column(
                    children: [
                      Text('${az.toStringAsFixed(0)}°', style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
                      Text('朝向：${_dirNames[dirIdx]}', style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  _CompassPainter({required this.azimuth, required this.primary, required this.error});

  final double azimuth;
  final Color primary;
  final Color error;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 8;

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-azimuth * math.pi / 180);

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFF4B5563);
    canvas.drawCircle(Offset.zero, r, ring);

    final tick = Paint()
      ..strokeWidth = 2
      ..color = const Color(0xFF6B7280);
    final tickBig = Paint()
      ..strokeWidth = 3
      ..color = const Color(0xFF10161F);
    for (var i = 0; i < 24; i++) {
      final a = i * 15 * math.pi / 180;
      final big = i % 6 == 0;
      final outer = Offset(math.sin(a) * r, -math.cos(a) * r);
      final inner = Offset(math.sin(a) * (r - (big ? 22 : 12)), -math.cos(a) * (r - (big ? 22 : 12)));
      canvas.drawLine(inner, outer, big ? tickBig : tick);
    }

    void label(String text, double angle, {Color color = const Color(0xFF10161F), double size = 20, double dist = 0.74}) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: color)),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(math.sin(angle * math.pi / 180) * r * dist, -math.cos(angle * math.pi / 180) * r * dist);
      canvas.rotate(angle * math.pi / 180);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    label('北', 0, color: error);
    label('东', 90);
    label('南', 180);
    label('西', 270);
    label('东北', 45, size: 13, dist: 0.62);
    label('东南', 135, size: 13, dist: 0.62);
    label('西南', 225, size: 13, dist: 0.62);
    label('西北', 315, size: 13, dist: 0.62);

    canvas.restore();

    // 指针（固定朝屏幕上方）
    final needle = Paint()
      ..color = error
      ..style = PaintingStyle.fill;
    final north = Path()
      ..moveTo(c.dx, c.dy - r * 0.9)
      ..lineTo(c.dx - 10, c.dy)
      ..lineTo(c.dx + 10, c.dy)
      ..close();
    canvas.drawPath(north, needle);
    final south = Path()
      ..moveTo(c.dx, c.dy + r * 0.9)
      ..lineTo(c.dx - 10, c.dy)
      ..lineTo(c.dx + 10, c.dy)
      ..close();
    canvas.drawPath(south, Paint()..color = const Color(0xFF6B7280));
    canvas.drawCircle(c, 6, Paint()..color = primary);
  }

  @override
  bool shouldRepaint(_CompassPainter oldDelegate) => true;
}
