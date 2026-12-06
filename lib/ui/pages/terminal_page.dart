import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../service_locator.dart';
import 'widgets/terminal_line.dart';
import 'widgets/terminal_view.dart';

/// 终端页：可切换权限通道执行命令。
class TerminalPage extends StatefulWidget {
  const TerminalPage({super.key});

  @override
  State<TerminalPage> createState() => _TerminalPageState();
}

class _TerminalPageState extends State<TerminalPage> {
  final TextEditingController _input = TextEditingController();
  final List<TermLine> _lines = [];
  PrivilegeMode _mode = PrivilegeMode.root;
  bool _running = false;

  static const _history = [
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

  Future<void> _run() async {
    final cmd = _input.text.trim();
    if (cmd.isEmpty || _running) return;
    setState(() {
      _lines.add(TermLine('\$ $cmd', TermLineType.command));
      _running = true;
    });
    _input.clear();

    final map = await nativeBridge.runShell(
      cmd,
      useRoot: _mode == PrivilegeMode.root,
      useShizuku: _mode == PrivilegeMode.shizuku,
    );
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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              const Text('通道'),
              const SizedBox(width: 8),
              SegmentedButton<PrivilegeMode>(
                segments: const [
                  ButtonSegment(value: PrivilegeMode.root, label: Text('Root')),
                  ButtonSegment(value: PrivilegeMode.shizuku, label: Text('Shizuku')),
                  ButtonSegment(value: PrivilegeMode.shell, label: Text('Shell')),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
              const Spacer(),
              IconButton(
                tooltip: '清屏',
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: () => setState(() => _lines.clear()),
              ),
            ],
          ),
        ),
        Expanded(child: TerminalView(lines: _lines)),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    onSubmitted: (_) => _run(),
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                    decoration: InputDecoration(
                      hintText: '输入命令…',
                      isDense: true,
                      suffixIcon: _running
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                            )
                          : IconButton(icon: const Icon(Icons.send), onPressed: _run),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: _history
                .map((c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(c, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                        onPressed: () {
                          _input.text = c;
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
