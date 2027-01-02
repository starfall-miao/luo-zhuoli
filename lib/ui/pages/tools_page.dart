import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/app_theme.dart';
import '../../tools/tool_registry.dart';
import '../../tools/widgets.dart';

/// 工具箱页：FlClash 风格搜索 + 分类胶囊 + 卡片网格 + 收纳盒 + 最近使用。
class ToolsPage extends StatefulWidget {
  const ToolsPage({super.key});

  @override
  State<ToolsPage> createState() => _ToolsPageState();
}

class _ToolsPageState extends State<ToolsPage> {
  static const _favKey = 'luo_tool_favorites';
  static const _recentKey = 'luo_tool_recent';

  String _query = '';
  String _selectedCategory = 'all';
  final Set<String> _favorites = {};
  final List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final fav = prefs.getString(_favKey);
      final rec = prefs.getString(_recentKey);
      if (!mounted) return;
      setState(() {
        if (fav != null && fav.isNotEmpty) {
          _favorites.addAll((jsonDecode(fav) as List<Object?>).map((e) => e.toString()));
        }
        if (rec != null && rec.isNotEmpty) {
          _recent
            ..clear()
            ..addAll((jsonDecode(rec) as List<Object?>).map((e) => e.toString()));
        }
      });
    } catch (_) {
      // 忽略损坏的本地数据
    }
  }

  Future<void> _saveList(String key, List<String> values) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(values));
    } catch (_) {}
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
    await _saveList(_favKey, _favorites.toList());
  }

  void _open(ToolEntry tool) {
    setState(() {
      _recent.remove(tool.name);
      _recent.insert(0, tool.name);
      if (_recent.length > 8) _recent.removeLast();
    });
    _saveList(_recentKey, _recent);
    Navigator.of(context).push(MaterialPageRoute(builder: tool.builder));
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

  List<ToolEntry> get _recentTools {
    final map = <String, ToolEntry>{};
    for (final c in toolCategories) {
      for (final t in c.tools) {
        map[t.name] = t;
      }
    }
    return [for (final n in _recent) if (map.containsKey(n)) map[n]!];
  }

  int get _totalTools => toolCategories.fold<int>(0, (a, c) => a + c.tools.length);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final searching = _query.trim().isNotEmpty;
    final results = searchTools(_query);
    final showFavorites = !searching && _selectedCategory == 'favorites';
    final showRecent = !searching && _selectedCategory == 'recent';
    final favorites = _favoriteTools;
    final recent = _recentTools;
    final categories = (_selectedCategory == 'all')
        ? toolCategories
        : ((_selectedCategory == 'favorites' || _selectedCategory == 'recent')
            ? const <ToolCategory>[]
            : toolCategories.where((c) => c.id == _selectedCategory).toList());

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: '搜索工具（$_totalTools 个）',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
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
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _chip('all', '全部', icon: Icons.grid_view_rounded),
                const SizedBox(width: 6),
                _chip('favorites', '收纳盒（${_favorites.length}）', icon: Icons.star_outline_rounded),
                if (_recent.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  _chip('recent', '最近使用', icon: Icons.history_rounded),
                ],
                for (final c in toolCategories) ...[
                  const SizedBox(width: 6),
                  _chip(c.id, c.name, icon: c.icon),
                ],
              ],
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
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          leading: _ToolIcon(icon: tool.icon, size: 36),
                          title: Text(tool.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${tool.subtitle} · ${cat.name}', style: const TextStyle(fontSize: 11.5)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: fav ? '移出收纳盒' : '加入收纳盒',
                                icon: Icon(fav ? Icons.star_rounded : Icons.star_outline_rounded, size: 20, color: fav ? cs.primary : cs.onSurfaceVariant),
                                onPressed: () => _toggleFavorite(tool),
                              ),
                              Icon(Icons.chevron_right_rounded, size: 20, color: cs.onSurfaceVariant),
                            ],
                          ),
                          onTap: () => _open(tool),
                          onLongPress: () => _toggleFavorite(tool),
                        );
                      },
                    ))
              : showFavorites
                  ? (favorites.isEmpty
                      ? _emptyHint(context, '收纳盒还是空的。\n在工具箱里长按任意工具即可收藏到这里。')
                      : _grid(context, favorites))
                  : showRecent
                      ? (recent.isEmpty
                          ? _emptyHint(context, '还没有使用过工具。')
                          : _grid(context, recent))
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
                                      Text(
                                        c.name,
                                        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: cs.onSurface, fontWeight: FontWeight.w800),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${c.tools.length}',
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),
                                GridView.count(
                                  crossAxisCount: 4,
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  mainAxisSpacing: 10,
                                  crossAxisSpacing: 10,
                                  childAspectRatio: 0.82,
                                  children: [
                                    for (final t in c.tools)
                                      _ToolTile(
                                        entry: t,
                                        onTap: () => _open(t),
                                        onLongPress: () => _toggleFavorite(t),
                                      ),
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

  Widget _chip(String id, String label, {required IconData icon}) {
    return ChoiceChip(
      label: Text(label),
      avatar: Icon(icon, size: 15),
      selected: _selectedCategory == id,
      onSelected: (_) => setState(() => _selectedCategory = id),
    );
  }

  Widget _emptyHint(BuildContext context, String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
      ),
    );
  }

  Widget _grid(BuildContext context, List<ToolEntry> tools) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.82,
          children: [
            for (final t in tools)
              _ToolTile(entry: t, onTap: () => _open(t), onLongPress: () => _toggleFavorite(t)),
          ],
        ),
      ],
    );
  }
}

class _ToolIcon extends StatelessWidget {
  const _ToolIcon({required this.icon, this.size = 40});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, color: cs.primary, size: size * 0.52),
    );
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
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: AppShape.card(cs, radius: 18),
        child: InkWell(
          customBorder: AppShape.all(18),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ToolIcon(icon: entry.icon, size: 38),
                const SizedBox(height: 7),
                Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
