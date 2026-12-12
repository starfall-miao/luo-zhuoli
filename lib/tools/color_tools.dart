import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

import 'widgets.dart';

/// 图像与颜色工具集：取色器 / 图片取色。

/// Color 通道在新版 Flutter 为 0..1 浮点，换回 0..255 整数。
int _r255(Color c) => (c.r * 255.0).round();
int _g255(Color c) => (c.g * 255.0).round();
int _b255(Color c) => (c.b * 255.0).round();

class ColorPickerToolPage extends StatefulWidget {
  const ColorPickerToolPage({super.key});

  @override
  State<ColorPickerToolPage> createState() => _ColorPickerToolPageState();
}

class _ColorPickerToolPageState extends State<ColorPickerToolPage> {
  HSVColor _hsv = HSVColor.fromAHSV(1, 210, 0.78, 0.92);

  Color get _color => _hsv.toColor();

  String get _hex {
    final c = _color;
    String h(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '#${h(_r255(c))}${h(_g255(c))}${h(_b255(c))}';
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    toolToast(context, '已复制 $text');
  }

  @override
  Widget build(BuildContext context) {
    final c = _color;
    return ToolScaffold(
      title: '取色器',
      body: ListView(
        children: [
          Container(
            height: 110,
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_hex, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: c.computeLuminance() > 0.5 ? Colors.black : Colors.white)),
                  Text(
                    'RGB(${_r255(c)}, ${_g255(c)}, ${_b255(c)}) · H${_hsv.hue.toStringAsFixed(0)} S${(_hsv.saturation * 100).toStringAsFixed(0)}% V${(_hsv.value * 100).toStringAsFixed(0)}%',
                    style: TextStyle(fontSize: 12, color: c.computeLuminance() > 0.5 ? Colors.black54 : Colors.white70),
                  ),
                ],
              ),
            ),
          ),
          const SectionLabel('色彩区域（点击 / 拖动选择）'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  onPanDown: (d) => _pickFromArea(d.localPosition, constraints.maxWidth),
                  onPanUpdate: (d) => _pickFromArea(d.localPosition, constraints.maxWidth),
                  child: Container(
                    height: 210,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          _hsv.withSaturation(0).withValue(1).toColor(),
                          _hsv.withSaturation(1).withValue(1).toColor(),
                          _hsv.withSaturation(1).withValue(0).toColor(),
                        ],
                        stops: const [0, 0.55, 1],
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          left: (_hsv.saturation * (constraints.maxWidth - 28)).clamp(0.0, constraints.maxWidth - 28),
                          top: ((1 - _hsv.value) * (210 - 28)).clamp(0.0, 210 - 28),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 4)],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SectionLabel('色相'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  onPanDown: (d) => _pickFromHue(d.localPosition, constraints.maxWidth),
                  onPanUpdate: (d) => _pickFromHue(d.localPosition, constraints.maxWidth),
                  child: Container(
                    height: 30,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      gradient: LinearGradient(colors: [
                        for (var h = 0; h <= 360; h += 30) HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor(),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: [
                Expanded(child: Text('色相 ${_hsv.hue.toStringAsFixed(0)}°', style: Theme.of(context).textTheme.bodySmall)),
                TextButton(onPressed: () => _copy(_hex), child: const Text('复制 HEX')),
                TextButton(
                  onPressed: () => _copy('rgb(${_r255(c)}, ${_g255(c)}, ${_b255(c)})'),
                  child: const Text('复制 RGB'),
                ),
              ],
            ),
          ),
          const SectionLabel('常用颜色'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final preset in [
                  const Color(0xFFE53935), const Color(0xFFFF7043), const Color(0xFFFFCA28), const Color(0xFF66BB6A),
                  const Color(0xFF26A69A), const Color(0xFF29B6F6), const Color(0xFF5C6BC0), const Color(0xFFAB47BC),
                  const Color(0xFFEC407A), const Color(0xFF8D6E63), const Color(0xFF78909C), const Color(0xFF212121),
                  const Color(0xFFFFFFFF), const Color(0xFF101418),
                ])
                  GestureDetector(
                    onTap: () => setState(() => _hsv = HSVColor.fromColor(preset)),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: preset,
                        shape: BoxShape.circle,
                        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  void _pickFromArea(Offset local, double width) {
    setState(() {
      final saturation = (local.dx / width).clamp(0.0, 1.0);
      final value = (1 - local.dy / 210).clamp(0.0, 1.0);
      _hsv = _hsv.withSaturation(saturation).withValue(value);
    });
  }

  void _pickFromHue(Offset local, double width) {
    setState(() {
      _hsv = _hsv.withHue((local.dx / width * 360).clamp(0.0, 359.9));
    });
  }
}

// ---------------------------------------------------------------------------
// 图片取色
// ---------------------------------------------------------------------------

class ImageColorToolPage extends StatefulWidget {
  const ImageColorToolPage({super.key});

  @override
  State<ImageColorToolPage> createState() => _ImageColorToolPageState();
}

class _ImageColorToolPageState extends State<ImageColorToolPage> {
  String? _path;
  List<(Color, int)> _colors = [];
  bool _loading = false;

  Future<void> _pick() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = result?.files.single.path;
    if (path == null) return;
    setState(() {
      _path = path;
      _loading = true;
      _colors = [];
    });
    try {
      final bytes = File(path).readAsBytesSync();
      final image = img.decodeImage(bytes);
      if (image == null) {
        if (mounted) {
          setState(() {
            _loading = false;
            _colors = [];
          });
          toolToast(context, '无法解码图片');
        }
        return;
      }
      final histogram = <int, int>{};
      final total = image.width * image.height;
      final step = math.max(1, (math.sqrt(total) / 220).ceil());
      for (var y = 0; y < image.height; y += step) {
        for (var x = 0; x < image.width; x += step) {
          final p = image.getPixel(x, y);
          final r = p.r.toInt(), g = p.g.toInt(), b = p.b.toInt();
          // 4bit/通道量化：相近颜色归为一桶
          final key = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
          histogram[key] = (histogram[key] ?? 0) + 1;
        }
      }
      final sorted = histogram.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      var sumR = 0, sumG = 0, sumB = 0, count = 0;
      final colors = <(Color, int)>[];
      for (final e in sorted) {
        final r = ((e.key >> 8) & 0xF) * 17;
        final g = ((e.key >> 4) & 0xF) * 17;
        final b = (e.key & 0xF) * 17;
        sumR += r * e.value;
        sumG += g * e.value;
        sumB += b * e.value;
        count += e.value;
        colors.add((Color.fromARGB(255, r, g, b), e.value));
        if (colors.length >= 14) break;
      }
      if (mounted) {
        setState(() {
          _colors = colors;
          _loading = false;
        });
      }
      if (count > 0 && mounted) {
        final avg = Color.fromARGB(255, sumR ~/ count, sumG ~/ count, sumB ~/ count);
        setState(() => _colors.add((avg, -1))); // -1 标记平均色
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        toolToast(context, '读取失败：$e');
      }
    }
  }

  String _toHex(Color c) => '#${_r255(c).toRadixString(16).padLeft(2, '0').toUpperCase()}${_g255(c).toRadixString(16).padLeft(2, '0').toUpperCase()}${_b255(c).toRadixString(16).padLeft(2, '0').toUpperCase()}';

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: '图片取色',
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: _loading ? null : _pick,
              icon: const Icon(Icons.image_outlined),
              label: Text(_path == null ? '选择图片' : '重新选择'),
            ),
          ),
          if (_path != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  File(_path!),
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(height: 180, child: Center(child: Text('图片无法显示'))),
                ),
              ),
            ),
          if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (_colors.isNotEmpty) ...[
            const SectionLabel('主要颜色（点击复制）'),
            for (final (color, _) in _colors)
              Card(
                margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: ListTile(
                  dense: true,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
                  ),
                  title: Text(_toHex(color), style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600)),
                  subtitle: Text('RGB(${_r255(color)}, ${_g255(color)}, ${_b255(color)})'),
                  onTap: () => toolToast(context, '已复制 ${_toHex(color)}'),
                ),
              ),
          ],
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
