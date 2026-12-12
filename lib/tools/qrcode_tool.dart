import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'widgets.dart';

/// 二维码生成工具：文本 → 二维码，支持容错率与颜色，可保存 PNG。

class QrGenerateToolPage extends StatefulWidget {
  const QrGenerateToolPage({super.key});

  @override
  State<QrGenerateToolPage> createState() => _QrGenerateToolPageState();
}

class _QrGenerateToolPageState extends State<QrGenerateToolPage> {
  final _text = TextEditingController(text: 'https://github.com/starfall-miao/luo-zhuoli');
  int _ecc = QrErrorCorrectLevel.M;
  Color _fg = const Color(0xFF101418);
  Color _bg = const Color(0xFFFFFFFF);
  final _boundaryKey = GlobalKey();

  static const _eccNames = {
    QrErrorCorrectLevel.L: '低 7%（L）',
    QrErrorCorrectLevel.M: '中 15%（M）',
    QrErrorCorrectLevel.Q: '较高 25%（Q）',
    QrErrorCorrectLevel.H: '高 30%（H）',
  };

  static const _fgSwatches = [
    Color(0xFF101418), Color(0xFF3B82F6), Color(0xFFDC2626),
    Color(0xFF059669), Color(0xFF7C3AED), Color(0xFFD97706),
  ];
  static const _bgSwatches = [
    Color(0xFFFFFFFF), Color(0xFFF8FAFC), Color(0xFFFEF3C7), Color(0xFFDBEAFE),
  ];

  Future<void> _savePng() async {
    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      final bytes = data.buffer.asUint8List();
      Directory? dir;
      try {
        final env = Platform.environment;
        // 应用外部专属目录（文件管理器可见）：/storage/emulated/0/Android/data/<pkg>/files
        final candidate = Directory('/storage/emulated/0/Android/data/${env['PACKAGE_NAME'] ?? 'com.luozhuoli.luo_zhuoli'}/files');
        if (!candidate.existsSync()) candidate.createSync(recursive: true);
        dir = candidate;
      } catch (_) {
        dir = Directory.systemTemp;
      }
      final file = File('${dir.path}/qr_${DateTime.now().millisecondsSinceEpoch}.png');
      file.writeAsBytesSync(bytes);
      if (mounted) toolToast(context, '已保存：${file.path}');
    } catch (e) {
      if (mounted) toolToast(context, '保存失败：$e');
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = _text.text;
    return ToolScaffold(
      title: '二维码生成',
      actions: [IconButton(icon: const Icon(Icons.save_alt), tooltip: '保存 PNG', onPressed: data.isEmpty ? null : _savePng)],
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          InputCard(label: '二维码内容', controller: _text, hint: '网址 / 文本 / 名片…', maxLines: 3, onChanged: (_) => setState(() {})),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Center(
              child: data.isEmpty
                  ? Container(
                      width: 240,
                      height: 240,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                      ),
                      child: const Text('输入内容后生成'),
                    )
                  : RepaintBoundary(
                      key: _boundaryKey,
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: _bg, borderRadius: BorderRadius.circular(14)),
                        child: QrImageView(
                          data: data,
                          version: QrVersions.auto,
                          errorCorrectionLevel: _ecc,
                          size: 224,
                          eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: _fg),
                          dataModuleStyle: QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: _fg),
                        ),
                      ),
                    ),
            ),
          ),
          const SectionLabel('容错率'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              children: [
                for (final e in _eccNames.entries)
                  ChoiceChip(label: Text(e.value), selected: _ecc == e.key, onSelected: (_) => setState(() => _ecc = e.key)),
              ],
            ),
          ),
          const SectionLabel('码点颜色'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (final c in _fgSwatches)
                  InkWell(
                    borderRadius: BorderRadius.circular(30),
                    onTap: () => setState(() => _fg = c),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: _fg == c ? Theme.of(context).colorScheme.primary : Colors.transparent, width: 3)),
                    ),
                  ),
              ],
            ),
          ),
          const SectionLabel('背景颜色'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (final c in _bgSwatches)
                  InkWell(
                    borderRadius: BorderRadius.circular(30),
                    onTap: () => setState(() => _bg = c),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: _bg == c ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outlineVariant, width: 3)),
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
