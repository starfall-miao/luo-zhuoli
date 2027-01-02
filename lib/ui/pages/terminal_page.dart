import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/models.dart';
import '../../service_locator.dart';
import '../widgets/app_ui.dart';
import 'widgets/terminal_line.dart';
import 'widgets/terminal_view.dart';

/// 终端页：可切换权限通道执行命令，支持历史回溯与输出复制。
class TerminalPage extends StatefulWidget {
  const TerminalPage({super.key});

  @override
  State<TerminalPage> createState() => _TerminalPageState();
}

class _TerminalPageState extends State<TerminalPage> {
  final TextEditingController _input = TextEditingController();
  final List<TermLine> _lines = [];
  final List<String> _submitted = [];
  int _historyIndex = -1;
  PrivilegeMode _mode = PrivilegeMode.root;
  bool _running = false;

  static const _quick = [
    'id',
    'getprop ro.build.version.release',
    'getenforce',
    'ls /data/data',
    'cat /proc/cpuinfo | head -5',
    'pm list packages | wc -l',
    'dumpsys battery',
  ];

  @override
  void initState() {
    super.initState();
    _mode = privilegeEngine.preferredMode;
    _lines.add(TermLine('落·卓理 终端 — 通道: ${_modeName(_mode)}', TermLineType.system));
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  String _modeName(PrivilegeMode m) {
    switch (m) {
      case PrivilegeMode.root:
        return 'root';
      case PrivilegeMode.shizuku:
        return 'shizuku';
      case PrivilegeMode.shell:
        return 'shell';
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _run() async {
    final cmd = _input.text.trim();
    if (cmd.isEmpty || _running) return;
    setState(() {
      _lines.add(TermLine('\$ $cmd', TermLineType.command));
      _running = true;
      _submitted.remove(cmd);
      _submitted.add(cmd);
      if (_submitted.length > 50) _submitted.removeAt(0);
      _historyIndex = -1;
    });
    _input.clear();

    final map = await nativeBridge.runShell(
      cmd,
      useRoot: _mode == PrivilegeMode.root,
      useShizuku: _mode == PrivilegeMode.shizuku,
    );
    if (!mounted) return;
    setState(() {
      if ((map['stdout'] ?? '').isNotEmpty) {
        _lines.add(TermLine(map['stdout']!, TermLineType.output));
      }
      if ((map['stderr'] ?? '').isNotEmpty) {
        _lines.add(TermLine(map['stderr']!, TermLineType.error));
      }
      _lines.add(TermLine('[exit ${map['exitCode']}]', TermLineType.system));
      _running = false;
    });
  }

  void _historyPrev() {
    if (_submitted.isEmpty) return;
    setState(() {
      if (_historyIndex == -1) {
        _historyIndex = _submitted.length - 1;
      } else if (_historyIndex > 0) {
        _historyIndex--;
      }
      _input.text = _submitted[_historyIndex];
      _input.selection = TextSelection.collapsed(offset: _input.text.length);
    });
  }

  void _historyNext() {
    if (_submitted.isEmpty || _historyIndex == -1) return;
    setState(() {
      if (_historyIndex < _submitted.length - 1) {
        _historyIndex++;
        _input.text = _submitted[_historyIndex];
      } else {
        _historyIndex = -1;
        _input.clear();
      }
      _input.selection = TextSelection.collapsed(offset: _input.text.length);
    });
  }

  Future<void> _copyAll() async {
    if (_lines.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _lines.map((l) => l.text).join('\n')));
    _toast('已复制全部输出');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        AppCard(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          radius: 18,
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<PrivilegeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: PrivilegeMode.root, label: Text('Root')),
                    ButtonSegment(value: PrivilegeMode.shizuku, label: Text('Shizuku')),
                    ButtonSegment(value: PrivilegeMode.shell, label: Text('Shell')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => setState(() => _mode = s.first),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: '复制全部输出',
                icon: Icon(Icons.copy_all_outlined, size: 20, color: cs.onSurfaceVariant),
                onPressed: _lines.isEmpty ? null : _copyAll,
              ),
              IconButton(
                tooltip: '清屏',
                icon: Icon(Icons.delete_sweep_outlined, size: 20, color: cs.onSurfaceVariant),
                onPressed: () => setState(() => _lines.clear()),
              ),
            ],
          ),
        ),
        Expanded(child: TerminalView(lines: _lines)),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Row(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _HistoryArrow(icon: Icons.keyboard_arrow_up_rounded, tooltip: '上一条命令', onTap: _historyPrev),
                    _HistoryArrow(icon: Icons.keyboard_arrow_down_rounded, tooltip: '下一条命令', onTap: _historyNext),
                  ],
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _input,
                    onSubmitted: (_) => _run(),
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                    decoration: InputDecoration(
                      hintText: '输入命令…',
                      isDense: true,
                      prefixIcon: Padding(
                        padding: const EdgeInsets.only(left: 14, right: 8),
                        child: Text('\$', style: TextStyle(fontFamily: 'monospace', fontSize: 15, fontWeight: FontWeight.w700, color: cs.primary)),
                      ),
                      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                      suffixIcon: _running
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : IconButton(icon: const Icon(Icons.send_rounded, size: 20), onPressed: _run),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: _quick
                .map((c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(c, style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          _input.text = c;
                          _input.selection = TextSelection.collapsed(offset: _input.text.length);
                        },
                      ),
                    ))
                .toList(),
          ),
        ),
      ],
    );
  }
}

class _HistoryArrow extends StatelessWidget {
  const _HistoryArrow({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: SizedBox(
        width: 28,
        height: 22,
        child: Icon(icon, size: 20, color: cs.onSurfaceVariant),
      ),
    );
  }
}
