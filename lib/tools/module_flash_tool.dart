import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// Magisk 模块刷入 + 风险扫描。
///
/// 扫描通过 `unzip` 命令行读取 zip 内的脚本内容（无需引入额外依赖），
/// 刷入调用 Magisk/KernelSU 自带的 `--install-module`。
class ModuleFlashToolPage extends StatefulWidget {
  const ModuleFlashToolPage({super.key});

  @override
  State<ModuleFlashToolPage> createState() => _ModuleFlashToolPageState();
}

class _ModuleFlashToolPageState extends State<ModuleFlashToolPage> {
  String? _zipPath;
  int _zipBytes = 0;
  bool _scanning = false;
  bool _flashing = false;
  bool _scanned = false;

  int _entryCount = 0;
  bool _hasModuleProp = false;
  bool _hasCustomize = false;
  bool _hasSystemDir = false;
  String _moduleId = '';
  String _moduleName = '';
  String _moduleVersion = '';
  String _moduleAuthor = '';
  String _moduleDesc = '';
  final List<(String, String, String)> _findings = []; // (级别, 说明, 来源)
  final List<String> _scripts = [];

  static final _rules = <(RegExp, String, String)>[
    (RegExp(r'rm\s+-rf\s+/(system|vendor|data|sdcard|sbin|product|odm|system_ext)\b'), '尝试递归删除系统目录', '高'),
    (RegExp(r'\bmkfs\.'), '格式化文件系统', '高'),
    (RegExp(r'\bdd\s+if='), '底层镜像写入（dd）', '高'),
    (RegExp(r'\bfastboot\b'), '调用 fastboot 刷写', '高'),
    (RegExp(r'\bwipe\s+data\b'), '清除用户数据', '高'),
    (RegExp(r'chmod\s+-R\s+777\s+/'), '把根目录递归设为 777', '高'),
    (RegExp(r'mount\s+-o\s+rw,remount'), '重新挂载为可写', '中'),
    (RegExp(r'setenforce\s+0'), '临时关闭 SELinux', '中'),
    (RegExp(r'(curl|wget)[^\n]*\|\s*(sh|bash)'), '网络下载并执行脚本', '中'),
    (RegExp(r'base64\s+-d'), 'Base64 解码（可能隐藏载荷）', '中'),
    (RegExp(r'\bpm\s+(uninstall|disable|clear)\b'), '卸载/停用/清除应用', '中'),
    (RegExp(r'settings\s+put\s+global'), '修改全局设置', '低'),
  ];

  Future<void> _pick() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    final path = res?.files.single.path;
    if (path == null) return;
    final f = File(path);
    if (!setStateSafely(path, f.existsSync() ? f.lengthSync() : 0)) return;
    _scan();
  }

  bool setStateSafely(String path, int size) {
    setState(() {
      _zipPath = path;
      _zipBytes = size;
      _scanned = false;
      _entryCount = 0;
      _hasModuleProp = false;
      _hasCustomize = false;
      _hasSystemDir = false;
      _moduleId = '';
      _moduleName = '';
      _moduleVersion = '';
      _moduleAuthor = '';
      _moduleDesc = '';
      _findings.clear();
      _scripts.clear();
    });
    return true;
  }

  Future<String> _sh(String cmd, {bool root = false}) async {
    final r = await nativeBridge.runShell(cmd, useRoot: root);
    if ((r['exitCode'] ?? '-1') == '0') return r['stdout'] ?? '';
    // 无 root 时退回普通 shell 再试一次
    if (root) {
      final r2 = await nativeBridge.runShell(cmd);
      return r2['stdout'] ?? '';
    }
    return r['stdout'] ?? '';
  }

  Future<void> _scan() async {
    final path = _zipPath;
    if (path == null) return;
    setState(() {
      _scanning = true;
      _findings.clear();
      _scripts.clear();
    });
    final quoted = _quote(path);

    // 1. 列出 zip 条目
    final listing = await _sh('unzip -l $quoted');
    var entryCount = 0;
    for (final l in listing.split('\n')) {
      if (RegExp(r'^\s*\d+\s+\d{4}-\d{2}-\d{2}').hasMatch(l)) entryCount++;
    }
    var hasModuleProp = false;
    var hasCustomize = false;
    var hasSystem = false;
    final scripts = <String>[];
    for (final line in listing.split('\n')) {
      final m = RegExp(r'\s(\S+)\s*$').firstMatch(line.trim());
      if (m == null) continue;
      final name = m.group(1)!;
      if (name == 'module.prop') hasModuleProp = true;
      if (name == 'customize.sh') hasCustomize = true;
      if (name.startsWith('system/')) hasSystem = true;
      if (name.endsWith('.sh') && scripts.length < 12) scripts.add(name);
    }

    // 2. 读取 module.prop
    var modId = '', modName = '', modVer = '', modAuthor = '', modDesc = '';
    if (hasModuleProp) {
      final prop = await _sh('unzip -p $quoted module.prop');
      for (final line in prop.split('\n')) {
        final idx = line.indexOf('=');
        if (idx <= 0) continue;
        final k = line.substring(0, idx).trim();
        final v = line.substring(idx + 1).trim();
        switch (k) {
          case 'id':
            modId = v;
          case 'name':
            modName = v;
          case 'version':
            modVer = v;
          case 'author':
            modAuthor = v;
          case 'description':
            modDesc = v;
        }
      }
    }

    // 3. 扫描脚本内容
    final findings = <(String, String, String)>[];
    for (final script in scripts) {
      final content = await _sh('unzip -p $quoted $script');
      if (content.isEmpty) continue;
      for (final (pattern, label, level) in _rules) {
        final m = pattern.firstMatch(content);
        if (m != null) {
          findings.add((level, label, script));
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _entryCount = entryCount;
      _hasModuleProp = hasModuleProp;
      _hasCustomize = hasCustomize;
      _hasSystemDir = hasSystem;
      _moduleId = modId;
      _moduleName = modName;
      _moduleVersion = modVer;
      _moduleAuthor = modAuthor;
      _moduleDesc = modDesc;
      _findings.addAll(findings);
      _scripts.addAll(scripts);
      _scanning = false;
      _scanned = true;
    });
  }

  Future<void> _flash() async {
    final path = _zipPath;
    if (path == null || _flashing) return;
    if (!_scanned) {
      toolToast(context, '请先扫描模块');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认刷入模块？'),
        content: Text(
          '将调用 Magisk / KernelSU 安装以下模块：\n\n'
          '${_moduleName.isEmpty ? '(未知模块)' : _moduleName} ${_moduleVersion.isEmpty ? '' : 'v$_moduleVersion'}\n\n'
          '刷入前建议先备份重要数据；刷入后通常需要重启生效。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('刷入')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _flashing = true);
    final done = await nativeBridge.flashMagiskModule(path);
    if (!mounted) return;
    setState(() => _flashing = false);
    toolToast(context, done ? '刷入成功，重启后生效' : '刷入失败（需要 root 且设备装有 Magisk/KernelSU）');
  }

  String _quote(String s) => "'${s.replaceAll("'", "'\\''")}'";

  Color _levelColor(ColorScheme cs, String level) {
    switch (level) {
      case '高':
        return cs.error;
      case '中':
        return const Color(0xFFD97706);
      default:
        return cs.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '模块刷入与扫描',
      actions: [
        IconButton(tooltip: '重新扫描', icon: const Icon(Icons.refresh), onPressed: _zipPath == null || _scanning ? null : _scan),
      ],
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: _scanning || _flashing ? null : _pick,
              icon: const Icon(Icons.folder_zip_outlined),
              label: Text(_zipPath == null ? '选择模块 zip 文件' : '重新选择 zip'),
            ),
          ),
          if (_zipPath != null)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_zipPath!.split('/').last, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('大小 ${humanSize(_zipBytes)}', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          if (_scanning)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_scanned) ...[
            const SectionLabel('模块信息'),
            Card(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    InfoRow('模块名称', _moduleName.isEmpty ? '（未读取到 module.prop）' : _moduleName),
                    InfoRow('模块 ID', _moduleId.isEmpty ? '—' : _moduleId, monospace: true),
                    InfoRow('版本', _moduleVersion.isEmpty ? '—' : _moduleVersion),
                    InfoRow('作者', _moduleAuthor.isEmpty ? '—' : _moduleAuthor),
                    InfoRow('描述', _moduleDesc.isEmpty ? '—' : _moduleDesc),
                    InfoRow('zip 条目数', '$_entryCount'),
                    InfoRow('含 system 目录', _hasSystemDir ? '是（会挂载覆盖系统文件）' : '否'),
                    InfoRow('customize.sh', _hasCustomize ? '有（安装时执行）' : '无'),
                    InfoRow('脚本文件', _scripts.isEmpty ? '无' : _scripts.join('、'), monospace: true),
                  ],
                ),
              ),
            ),
            const SectionLabel('风险扫描'),
            if (_findings.isEmpty)
              Card(
                margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: ListTile(
                  leading: Icon(Icons.verified_outlined, color: cs.primary),
                  title: const Text('未发现高风险特征'),
                  subtitle: const Text('仍建议确认模块来源可信；本扫描仅覆盖常见危险命令模式。'),
                ),
              )
            else
              for (final (level, label, script) in _findings)
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.warning_amber_rounded, color: _levelColor(cs, level)),
                    title: Text(label),
                    subtitle: Text('来源：$script'),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _levelColor(cs, level).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(level, style: TextStyle(color: _levelColor(cs, level), fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                  ),
                ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: FilledButton.icon(
                onPressed: _flashing ? null : _flash,
                icon: _flashing
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.system_update_alt),
                label: Text(_flashing ? '刷入中…' : '刷入该模块'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text(
                '刷入依赖 Magisk / KernelSU 的 --install-module 命令，需要 root。扫描结果仅供参考。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
