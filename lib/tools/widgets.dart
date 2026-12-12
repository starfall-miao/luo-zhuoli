import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 工具页通用 UI 组件：统一外观、减少样板代码。

/// 工具页统一脚手架。
class ToolScaffold extends StatelessWidget {
  const ToolScaffold({super.key, required this.title, required this.body, this.fab, this.actions});

  final String title;
  final Widget body;
  final Widget? fab;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: body,
      floatingActionButton: fab,
    );
  }
}

/// 带标题的输入卡片。
class InputCard extends StatelessWidget {
  const InputCard({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.maxLines = 4,
    this.minLines,
    this.suffix,
    this.onChanged,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final int maxLines;
  final int? minLines;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: Theme.of(context).textTheme.titleSmall)),
                if (suffix != null) suffix!,
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              maxLines: maxLines,
              minLines: minLines,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: InputDecoration(
                hintText: hint,
                isDense: true,
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.3),
              ),
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

/// 结果展示卡片：内容 + 复制按钮。
class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.label, required this.text, this.selectable = true});

  final String label;
  final String text;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: Theme.of(context).textTheme.titleSmall)),
                IconButton(
                  tooltip: '复制',
                  icon: Icon(Icons.copy_outlined, size: 18, color: cs.primary),
                  onPressed: text.isEmpty
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(milliseconds: 800)),
                          );
                        },
                ),
              ],
            ),
            const SizedBox(height: 4),
            SelectableText(
              text.isEmpty ? '（空）' : text,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// 主操作按钮。
class ToolButton extends StatelessWidget {
  const ToolButton({super.key, required this.label, required this.onPressed, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: icon == null ? null : Icon(icon, size: 18),
      label: Text(label),
    );
  }
}

/// 小节标题。
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}

/// 键值信息行。
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.monospace = false});

  final String label;
  final String value;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          Expanded(
            child: Text(
              value,
              style: monospace ? const TextStyle(fontFamily: 'monospace', fontSize: 13) : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// 轻提示。
void toolToast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    duration: const Duration(milliseconds: 1200),
  ));
}

/// 字节大小人性化。
String humanSize(num bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var v = bytes.toDouble();
  var i = -1;
  do {
    v /= 1024;
    i++;
  } while (v >= 1024 && i < units.length - 1);
  return '${v.toStringAsFixed(v >= 100 ? 0 : 1)} ${units[i]}';
}
