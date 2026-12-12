import 'package:flutter/material.dart';

import '../../tools/tool_registry.dart';

/// 工具箱页：分类浏览 + 全局搜索，参照经典「工具箱」交互重构。
class ToolsPage extends StatefulWidget {
  const ToolsPage({super.key});

  @override
  State<ToolsPage> createState() => _ToolsPageState();
}

class _ToolsPageState extends State<ToolsPage> {
  String _query = '';
  String _selectedCategory = 'all';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final searching = _query.trim().isNotEmpty;
    final results = searchTools(_query);
    final categories = _selectedCategory == 'all'
        ? toolCategories
        : toolCategories.where((c) => c.id == _selectedCategory).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: '搜索工具（${toolCategories.fold<int>(0, (a, c) => a + c.tools.length)} 个）',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: const OutlineInputBorder(),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () => setState(() => _query = ''),
                    ),
            ),
          ),
        ),
        if (!searching)
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: toolCategories.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return ChoiceChip(
                    label: const Text('全部'),
                    showCheckmark: false,
                    selected: _selectedCategory == 'all',
                    onSelected: (_) => setState(() => _selectedCategory = 'all'),
                  );
                }
                final c = toolCategories[i - 1];
                return ChoiceChip(
                  label: Text(c.name),
                  showCheckmark: false,
                  avatar: Icon(c.icon, size: 15),
                  selected: _selectedCategory == c.id,
                  onSelected: (_) => setState(() => _selectedCategory = c.id),
                );
              },
            ),
          ),
        Expanded(
          child: searching
              ? (results.isEmpty
                  ? const Center(child: Text('没有匹配的工具'))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
                      itemCount: results.length,
                      itemBuilder: (_, i) {
                        final (cat, tool) = results[i];
                        return ListTile(
                          dense: true,
                          leading: Icon(tool.icon, color: cs.primary),
                          title: Text(tool.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${tool.subtitle} · ${cat.name}', style: const TextStyle(fontSize: 11.5)),
                          trailing: const Icon(Icons.chevron_right, size: 18),
                          onTap: () => _open(tool),
                        );
                      },
                    ))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: categories.length,
                  itemBuilder: (_, i) {
                    final c = categories[i];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 14, 0, 8),
                          child: Row(
                            children: [
                              Icon(c.icon, size: 16, color: cs.primary),
                              const SizedBox(width: 6),
                              Text(c.name, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: cs.primary)),
                              const SizedBox(width: 6),
                              Text('${c.tools.length}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                            ],
                          ),
                        ),
                        GridView.count(
                          crossAxisCount: 4,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.86,
                          children: [for (final t in c.tools) _ToolTile(entry: t, onTap: () => _open(t))],
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _open(ToolEntry tool) {
    Navigator.of(context).push(MaterialPageRoute(builder: tool.builder));
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.entry, required this.onTap});

  final ToolEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cs.primary.withValues(alpha: 0.14)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(entry.icon, color: cs.primary, size: 24),
            const SizedBox(height: 6),
            Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(
              entry.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
