import 'package:flutter/material.dart';

import '../../tools/tool_registry.dart';

/// 全局工具搜索页：所有工具按分类列出，输入关键字即时过滤。
class ToolSearchPage extends StatefulWidget {
  const ToolSearchPage({super.key});

  @override
  State<ToolSearchPage> createState() => _ToolSearchPageState();
}

class _ToolSearchPageState extends State<ToolSearchPage> {
  String _query = '';

  void _open(ToolEntry tool) {
    Navigator.of(context).push(MaterialPageRoute(builder: tool.builder));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _query.trim();
    final results = q.isEmpty ? const <(ToolCategory, ToolEntry)>[] : searchTools(q);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextField(
            autofocus: true,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: '搜索全部工具…',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.4),
            ),
          ),
        ),
      ),
      body: q.isEmpty
          ? ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                for (final c in toolCategories) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 16, 2),
                    child: Row(
                      children: [
                        Icon(c.icon, size: 15, color: cs.primary),
                        const SizedBox(width: 6),
                        Text(
                          '${c.name} · ${c.tools.length}',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  for (final t in c.tools)
                    ListTile(
                      dense: true,
                      leading: Icon(t.icon, color: cs.primary, size: 20),
                      title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(t.subtitle, style: const TextStyle(fontSize: 11.5)),
                      trailing: Icon(Icons.chevron_right_rounded, size: 18, color: cs.onSurfaceVariant),
                      onTap: () => _open(t),
                    ),
                ],
              ],
            )
          : (results.isEmpty
              ? const Center(child: Text('没有匹配的工具'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 20),
                  itemCount: results.length,
                  itemBuilder: (_, i) {
                    final (cat, tool) = results[i];
                    return ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      leading: Icon(tool.icon, color: cs.primary, size: 20),
                      title: Text(tool.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${tool.subtitle} · ${cat.name}', style: const TextStyle(fontSize: 11.5)),
                      trailing: Icon(Icons.chevron_right_rounded, size: 18, color: cs.onSurfaceVariant),
                      onTap: () => _open(tool),
                    );
                  },
                )),
    );
  }
}
