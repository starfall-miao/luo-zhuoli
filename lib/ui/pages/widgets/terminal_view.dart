import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import 'terminal_line.dart';

/// 终端输出视图：等宽字体、按行类型着色、自动滚动到底部。
class TerminalView extends StatefulWidget {
  const TerminalView({super.key, required this.lines});

  final List<TermLine> lines;

  @override
  State<TerminalView> createState() => _TerminalViewState();
}

class _TerminalViewState extends State<TerminalView> {
  final ScrollController _controller = ScrollController();

  @override
  void didUpdateWidget(covariant TerminalView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lines.length != oldWidget.lines.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller.hasClients) {
          _controller.animateTo(
            _controller.position.maxScrollExtent,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _color(TermLineType type, ColorScheme cs) {
    switch (type) {
      case TermLineType.command:
        return cs.primary;
      case TermLineType.output:
        return cs.onSurface;
      case TermLineType.error:
        return cs.error;
      case TermLineType.system:
        return cs.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(
        color: Color.alphaBlend(
          cs.primary.withValues(alpha: cs.brightness == Brightness.dark ? 0.06 : 0.015),
          cs.brightness == Brightness.dark ? const Color(0xFF0F1218) : const Color(0xFFF7F8FC),
        ),
        shape: AppShape.all(20, side: BorderSide(color: AppSurface.border(cs))),
      ),
      child: widget.lines.isEmpty
          ? Center(child: Text('输入命令开始', style: TextStyle(color: cs.onSurfaceVariant)))
          : ListView.builder(
              controller: _controller,
              itemCount: widget.lines.length,
              itemBuilder: (_, i) {
                final l = widget.lines[i];
                return SelectableText(
                  l.text,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.35,
                    color: _color(l.type, cs),
                  ),
                );
              },
            ),
    );
  }
}
