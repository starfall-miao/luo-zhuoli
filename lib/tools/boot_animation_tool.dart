import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 开机动画制作：选择图片 → 生成 bootanimation.zip，可打包为 Magisk 模块刷入。
class BootAnimationToolPage extends StatefulWidget {
  const BootAnimationToolPage({super.key});

  @override
  State<BootAnimationToolPage> createState() => _BootAnimationToolPageState();
}

class _BootAnimationToolPageState extends State<BootAnimationToolPage> {
  final List<String> _images = [];
  final _width = TextEditingController(text: '1080');
  final _height = TextEditingController(text: '2400');
  final _fps = TextEditingController(text: '24');
  final _loop = TextEditingController(text: '0');
  bool _loading = true;
  bool _busy = false;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _loadScreen();
  }

  @override
  void dispose() {
    _width.dispose();
    _height.dispose();
    _fps.dispose();
    _loop.dispose();
    super.dispose();
  }

  Future<void> _loadScreen() async {
    final info = await nativeBridge.getScreenInfo();
    if (!mounted) return;
    final w = info['widthPx'];
    final h = info['heightPx'];
    setState(() {
      if (w is num && w > 0) _width.text = '${w.round()}';
      if (h is num && h > 0) _height.text = '${h.round()}';
      _loading = false;
    });
  }

  Future<void> _pickImages() async {
    final res = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.image,
    );
    if (res == null) return;
    final paths = res.files.map((f) => f.path).whereType<String>().toList();
    if (paths.isEmpty) return;
    setState(() {
      _images
        ..clear()
        ..addAll(paths);
      _status = '已选择 ${paths.length} 张图片';
    });
  }

  Future<Directory> _outDir() async {
    var root = '/storage/emulated/0';
    try {
      final r = await nativeBridge.getDefaultStorageRoot();
      if (r.isNotEmpty) root = r;
    } catch (_) {}
    final dir = Directory('$root/Android/data/com.luozhuoli.luo_zhuoli/files/bootanim');
    try {
      if (!dir.existsSync()) dir.createSync(recursive: true);
    } catch (_) {}
    return dir;
  }

  Future<Uint8List?> _makeBootZip() async {
    if (_images.isEmpty) return null;
    final w = int.tryParse(_width.text.trim()) ?? 1080;
    final h = int.tryParse(_height.text.trim()) ?? 2400;
    final fps = (int.tryParse(_fps.text.trim()) ?? 24).clamp(1, 120);
    final loop = int.tryParse(_loop.text.trim()) ?? 0;
    final archive = Archive();
    final descText = '$w $h $fps\n${loop <= 0 ? 'p 0 0 part0' : 'p $loop 0 part0'}\n';
    final desc = utf8.encode(descText);
    archive.add(ArchiveFile('desc.txt', desc.length, desc));
    for (var i = 0; i < _images.length; i++) {
      final path = _images[i];
      final bytes = File(path).readAsBytesSync();
      final ext = path.contains('.') ? path.split('.').last.toLowerCase() : 'png';
      final name = 'part0/${(i + 1).toString().padLeft(5, '0')}.$ext';
      archive.add(ArchiveFile(name, bytes.length, bytes));
    }
    return ZipEncoder().encodeBytes(archive);
  }

  Future<void> _build() async {
    if (_busy) return;
    if (_images.isEmpty) {
      toolToast(context, '请先选择图片');
      return;
    }
    setState(() {
      _busy = true;
      _status = '正在打包 bootanimation.zip…';
    });
    try {
      final bytes = await _makeBootZip();
      if (bytes == null) return;
      final dir = await _outDir();
      final f = File('${dir.path}/bootanimation.zip');
      f.writeAsBytesSync(bytes);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = '已生成：${f.path}\n大小 ${humanSize(bytes.length)} · ${_images.length} 帧 · ${_fps.text.trim()} fps · ${_width.text.trim()}×${_height.text.trim()}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = '生成失败：$e';
      });
    }
  }

  Future<void> _buildModuleAndFlash() async {
    if (_busy) return;
    if (_images.isEmpty) {
      toolToast(context, '请先选择图片');
      return;
    }
    setState(() {
      _busy = true;
      _status = '正在生成 Magisk 开机动画模块…';
    });
    try {
      final boot = await _makeBootZip();
      if (boot == null) return;
      final archive = Archive();
      final prop = utf8.encode(
        'id=luo_bootanim\n'
        'name=落·卓理 开机动画\n'
        'version=v1\n'
        'versionCode=1\n'
        'author=落·卓理\n'
        'description=自定义开机动画（由落·卓理生成）\n',
      );
      archive.add(ArchiveFile('module.prop', prop.length, prop));
      archive.add(ArchiveFile('system/media/bootanimation.zip', boot.length, boot));
      final modBytes = ZipEncoder().encodeBytes(archive);
      final dir = await _outDir();
      final f = File('${dir.path}/luo_boot_animation_module.zip');
      f.writeAsBytesSync(modBytes);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = '已生成 Magisk 模块：${f.path}';
      });
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('刷入开机动画模块？'),
          content: const Text('将调用 Magisk / KernelSU 安装该模块，重启后生效。刷入前请确保知道自己设备的开机动画路径（本模块使用 system/media/bootanimation.zip 覆盖方式）。'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('暂不刷入')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('刷入')),
          ],
        ),
      );
      if (ok != true) return;
      final done = await nativeBridge.flashMagiskModule(f.path);
      if (!mounted) return;
      toolToast(context, done ? '模块已刷入，重启后生效' : '刷入失败（需要 root + Magisk/KernelSU）');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = '生成失败：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: '开机动画制作',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Text('选择帧图片（按选择顺序播放），生成标准 bootanimation.zip；也可一键打包为 Magisk 模块刷入（重启生效）。'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _pickImages,
                          icon: const Icon(Icons.collections_outlined, size: 18),
                          label: Text(_images.isEmpty ? '选择帧图片' : '已选 ${_images.length} 张 · 重选'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionLabel('参数'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(child: _numField(_width, '宽度')),
                      const SizedBox(width: 8),
                      Expanded(child: _numField(_height, '高度')),
                      const SizedBox(width: 8),
                      Expanded(child: _numField(_fps, 'FPS')),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: _numField(_loop, '循环次数（0=无限循环）'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _build,
                          icon: const Icon(Icons.archive_outlined, size: 18),
                          label: const Text('生成 zip'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _buildModuleAndFlash,
                          icon: const Icon(Icons.system_update_alt, size: 18),
                          label: const Text('生成并刷入模块'),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_busy) const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
                if (_status.isNotEmpty)
                  Card(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: SelectableText(_status, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                    ),
                  ),
                const SectionLabel('说明'),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Text('frame 图片会按顺序写入 part0/00001.png…；宽度/高度为动画分辨率（一般填设备屏幕分辨率）。不同厂商的开机动画路径可能不同，部分设备需额外适配（如 /product/media/bootanimation.zip）。'),
                ),
              ],
            ),
    );
  }

  Widget _numField(TextEditingController c, String label) {
    return TextField(
      controller: c,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, isDense: true, border: const OutlineInputBorder()),
    );
  }
}
