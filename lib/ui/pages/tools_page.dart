import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../tools/tool_registry.dart';
import '../../tools/widgets.dart';

/// 工具箱页：分类浏览 + 全局搜索 + 收纳盒（长按工具收藏）。
class ToolsPage extends StatefulWidget {
  const ToolsPage({super.key});

  @override
  State<ToolsPage> createState() => _ToolsPageState();
}

class _ToolsPageState extends State<ToolsPage> {
  static const _prefsKey = 'luo_tool_favorites';

  String _query = '';
  String _selectedCategory = 'all';
  final Set<String> _favorites = {};

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<Object?>;
        if (mounted) setState(() => _favorites.addAll(list.map((e) => e.toString())));
      }
    } catch (_) {
      // 忽略损坏的本地数据
    }
  }

  Future<void> _toggleFavorite(ToolEntry t) async {
    final added = !_favorites.contains(t.name);
    setState(() {
      if (added) {
        _favorites.add(t.name);
      } else {
        _favorites.remove(t.name);
      }
    });
    toolToast(context, added ? '已加入收纳盒' : '已移出收纳盒');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(_favorites.toList()));
    } catch (_) {}
  }

  List<ToolEntry> get _favoriteTools {
    final out = <ToolEntry>[];
    for (final c in toolCategories) {
      for (final t in c.tools) {
        if (_favorites.contains(t.name)) out.add(t);
      }
    }
    return out;
  }

  int get _totalTools => toolCategories.fold<int>(0, (a, c) => a + c.tools.length);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final searching = _query.trim().isNotEmpty;
    final results = searchTools(_query);
    final showFavorites = !searching && _selectedCategory == 'favorites';
    final favorites = _favoriteTools;
    final categories = _selectedCategory == 'all'
        ? toolCategories
        : (_selectedCategory == 'favorites'
            ? const <ToolCategory>[]
            : toolCategories.where((c) => c.id == _selectedCategory).toList());

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: '搜索工具（$_totalTools 个）',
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
              itemCount: toolCategories.length + 2,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return ChoiceChip(
                    label: const Text('全部'),
                    showCheckmark: false,
                    selected: _selectedCategory == 'all',
                    onSelected: (_) => setState(() => _selectedCategory = 'all'),
                  );
                }
                if (i == 1) {
                  return ChoiceChip(
                    label: Text('收纳盒（${_favorites.length}）'),
                    showCheckmark: false,
                    avatar: const Icon(Icons.star_outline, size: 15),
                    selected: _selectedCategory == 'favorites',
                    onSelected: (_) => setState(() => _selectedCategory = 'favorites'),
                  );
                }
                final c = toolCategories[i - 2];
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
                        final fav = _favorites.contains(tool.name);
                        return ListTile(
                          dense: true,
                          leading: Icon(tool.icon, color: cs.primary),
                          title: Text(tool.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${tool.subtitle} · ${cat.name}', style: const TextStyle(fontSize: 11.5)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: fav ? '移出收纳盒' : '加入收纳盒',
                                icon: Icon(fav ? Icons.star : Icons.star_outline, size: 18, color: fav ? cs.primary : cs.onSurfaceVariant),
                                onPressed: () => _toggleFavorite(tool),
                              ),
                              const Icon(Icons.chevron_right, size: 18),
                            ],
                          ),
                          onTap: () => _open(tool),
                          onLongPress: () => _toggleFavorite(tool),
                        );
                      },
                    ))
              : showFavorites
                  ? (favorites.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text('收纳盒还是空的。\n在工具箱里长按任意工具即可收藏到这里。', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          children: [
                            GridView.count(
                              crossAxisCount: 4,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 0.86,
                              children: [
                                for (final t in favorites)
                                  _ToolTile(entry: t, onTap: () => _open(t), onLongPress: () => _toggleFavorite(t)),
                              ],
                            ),
                          ],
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
                              children: [
                                for (final t in c.tools)
                                  _ToolTile(entry: t, onTap: () => _open(t), onLongPress: () => _toggleFavorite(t)),
                              ],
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
  const _ToolTile({required this.entry, required this.onTap, this.onLongPress});

  final ToolEntry entry;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      onLongPress: onLongPress,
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
