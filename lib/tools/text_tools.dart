import 'dart:convert';

import 'package:flutter/material.dart';

import 'widgets.dart';

/// 文本处理工具集：JSON / 文本对比 / 正则测试 / 字数统计 / 文本批处理。

class JsonToolPage extends StatefulWidget {
  const JsonToolPage({super.key});

  @override
  State<JsonToolPage> createState() => _JsonToolPageState();
}

class _JsonToolPageState extends State<JsonToolPage> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var pretty = '';
    var minified = '';
    var error = '';
    if (_input.text.trim().isNotEmpty) {
      try {
        final obj = jsonDecode(_input.text);
        pretty = const JsonEncoder.withIndent('  ').convert(obj);
        minified = jsonEncode(obj);
      } catch (e) {
        error = e.toString();
      }
    }
    return ToolScaffold(
      title: 'JSON 工具',
      body: ListView(
        children: [
          InputCard(label: 'JSON 输入', controller: _input, hint: '粘贴 JSON 文本', onChanged: (_) => setState(() {})),
          if (error.isNotEmpty) ResultCard(label: '解析错误', text: '⚠ $error'),
          if (error.isEmpty && pretty.isNotEmpty) ...[
            ResultCard(label: '格式化（缩进 2）', text: pretty),
            ResultCard(label: '压缩（单行）', text: minified),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 文本对比（行级 LCS diff）
// ---------------------------------------------------------------------------

class TextDiffToolPage extends StatefulWidget {
  const TextDiffToolPage({super.key});

  @override
  State<TextDiffToolPage> createState() => _TextDiffToolPageState();
}

class _TextDiffToolPageState extends State<TextDiffToolPage> {
  final _left = TextEditingController();
  final _right = TextEditingController();
  List<(int, String, String)>? _diff; // (0=相同, 1=新增, -1=删除, 内容, 来源标记)

  @override
  void dispose() {
    _left.dispose();
    _right.dispose();
    super.dispose();
  }

  void _compute() {
    final a = _left.text.split('\n');
    final b = _right.text.split('\n');
    if (a.length * b.length > 400 * 400) {
      setState(() => _diff = [(0, '内容过大（>400 行 × 400 行），请减少行数', '')]);
      return;
    }
    // LCS 动态规划表
    final n = a.length, m = b.length;
    final dp = List.generate(n + 1, (_) => List.filled(m + 1, 0));
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        dp[i][j] = a[i] == b[j] ? dp[i + 1][j + 1] + 1 : dp[i + 1][j] > dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1];
      }
    }
    final out = <(int, String, String)>[];
    var i = 0, j = 0;
    while (i < n && j < m) {
      if (a[i] == b[j]) {
        out.add((0, a[i], ''));
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        out.add((-1, a[i], '删除'));
        i++;
      } else {
        out.add((1, b[j], '新增'));
        j++;
      }
    }
    while (i < n) {
      out.add((-1, a[i], '删除'));
      i++;
    }
    while (j < m) {
      out.add((1, b[j], '新增'));
      j++;
    }
    setState(() => _diff = out);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final added = _diff?.where((d) => d.$1 == 1).length ?? 0;
    final removed = _diff?.where((d) => d.$1 == -1).length ?? 0;
    return ToolScaffold(
      title: '文本对比',
      actions: [
        IconButton(
          tooltip: '对比',
          icon: const Icon(Icons.compare_arrows),
          onPressed: _compute,
        ),
      ],
      body: ListView(
        children: [
          InputCard(label: '原文', controller: _left, hint: '左侧文本'),
          InputCard(label: '修改后', controller: _right, hint: '右侧文本'),
          if (_diff != null)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Row(
                      children: [
                        Text('差异结果', style: Theme.of(context).textTheme.titleSmall),
                        const Spacer(),
                        Text('+ $added', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 12),
                        Text('- $removed', style: TextStyle(color: cs.error, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  if (_diff!.length > 600)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('结果行数过多，仅显示前 600 行'),
                    ),
                  for (final d in _diff!.take(600))
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(8, 1, 8, 1),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: d.$1 == 1
                            ? cs.primary.withValues(alpha: 0.10)
                            : d.$1 == -1
                                ? cs.error.withValues(alpha: 0.10)
                                : null,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${d.$1 == 1 ? '+ ' : d.$1 == -1 ? '- ' : '  '}${d.$2.isEmpty ? '（空行）' : d.$2}',
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 正则测试
// ---------------------------------------------------------------------------

class RegexToolPage extends StatefulWidget {
  const RegexToolPage({super.key});

  @override
  State<RegexToolPage> createState() => _RegexToolPageState();
}

class _RegexToolPageState extends State<RegexToolPage> {
  final _pattern = TextEditingController(text: r'\d+');
  final _text = TextEditingController(text: '订单号 12345 已于 2026-06-30 发货');
  bool _multiLine = false;
  bool _caseInsensitive = false;
  bool _dotAll = false;

  @override
  void dispose() {
    _pattern.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    RegExp? regex;
    var error = '';
    if (_pattern.text.isNotEmpty) {
      try {
        regex = RegExp(
          _pattern.text,
          multiLine: _multiLine,
          caseSensitive: !_caseInsensitive,
          dotAll: _dotAll,
        );
      } catch (e) {
        error = e.toString();
      }
    }
    final matches = regex == null ? <RegExpMatch>[] : regex.allMatches(_text.text).toList();

    return ToolScaffold(
      title: '正则测试',
      body: ListView(
        children: [
          InputCard(label: '正则表达式', controller: _pattern, hint: r'如 \d+(\.\d+)?', maxLines: 1, onChanged: (_) => setState(() {})),
          InputCard(label: '测试文本', controller: _text, hint: '待匹配文本', onChanged: (_) => setState(() {})),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Wrap(
              spacing: 4,
              children: [
                FilterChip(label: const Text('多行 m'), selected: _multiLine, onSelected: (v) => setState(() => _multiLine = v)),
                FilterChip(label: const Text('忽略大小写 i'), selected: _caseInsensitive, onSelected: (v) => setState(() => _caseInsensitive = v)),
                FilterChip(label: const Text('点号通配 s'), selected: _dotAll, onSelected: (v) => setState(() => _dotAll = v)),
              ],
            ),
          ),
          if (error.isNotEmpty) ResultCard(label: '表达式错误', text: '⚠ $error'),
          if (error.isEmpty) ResultCard(label: '匹配数', text: '${matches.length}'),
          if (error.isEmpty && _text.text.isNotEmpty)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: _HighlightText(source: _text.text, matches: matches, highlight: cs.primary),
              ),
            ),
          for (final (idx, m) in matches.indexed)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('匹配 #${idx + 1}：${m.group(0)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    for (var g = 1; g <= m.groupCount; g++)
                      Text('  组 $g：${m.group(g) ?? '（空）'}', style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HighlightText extends StatelessWidget {
  const _HighlightText({required this.source, required this.matches, required this.highlight});

  final String source;
  final List<RegExpMatch> matches;
  final Color highlight;

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) return SelectableText(source);
    final spans = <TextSpan>[];
    var last = 0;
    for (final m in matches) {
      if (m.start > last) spans.add(TextSpan(text: source.substring(last, m.start)));
      spans.add(TextSpan(
        text: source.substring(m.start, m.end),
        style: TextStyle(backgroundColor: highlight.withValues(alpha: 0.35), fontWeight: FontWeight.w700),
      ));
      last = m.end;
    }
    if (last < source.length) spans.add(TextSpan(text: source.substring(last)));
    return SelectableText.rich(
      TextSpan(style: const TextStyle(fontFamily: 'monospace', fontSize: 13), children: spans),
    );
  }
}

// ---------------------------------------------------------------------------
// 字数统计
// ---------------------------------------------------------------------------

class WordCountToolPage extends StatefulWidget {
  const WordCountToolPage({super.key});

  @override
  State<WordCountToolPage> createState() => _WordCountToolPageState();
}

class _WordCountToolPageState extends State<WordCountToolPage> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _input.text;
    final cjk = RegExp(r'[\u4e00-\u9fff]').allMatches(s).length;
    final words = s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length + cjk;
    final lines = s.isEmpty ? 0 : '\n'.allMatches(s).length + 1;
    final paragraphs = s.split(RegExp(r'\n\s*\n')).where((p) => p.trim().isNotEmpty).length;
    return ToolScaffold(
      title: '字数统计',
      body: ListView(
        children: [
          InputCard(label: '文本', controller: _input, hint: '实时统计', maxLines: 10, onChanged: (_) => setState(() {})),
          const SectionLabel('统计结果'),
          Card(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  InfoRow('总字符数', '${s.characters_}'),
                  InfoRow('不含空白', '${s.replaceAll(RegExp(r'\s'), '').length}'),
                  InfoRow('汉字数', '$cjk'),
                  InfoRow('单词数（含汉字）', '$words'),
                  InfoRow('行数', '$lines'),
                  InfoRow('段落数', '$paragraphs'),
                  InfoRow('UTF-8 字节', '${utf8.encode(s).length} B'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension _CharsLen on String {
  int get characters_ => runes.length;
}

// ---------------------------------------------------------------------------
// 文本批处理
// ---------------------------------------------------------------------------

class TextProcessToolPage extends StatefulWidget {
  const TextProcessToolPage({super.key});

  @override
  State<TextProcessToolPage> createState() => _TextProcessToolPageState();
}

class _TextProcessToolPageState extends State<TextProcessToolPage> {
  final _input = TextEditingController();
  final _find = TextEditingController();
  final _replace = TextEditingController();
  bool _upper = false, _lower = false, _capitalize = false, _trim = false;
  bool _removeEmpty = false, _dedupe = false, _sort = false, _reverseLines = false, _removeSpaces = false;
  bool _useRegexFind = false;

  @override
  void dispose() {
    _input.dispose();
    _find.dispose();
    _replace.dispose();
    super.dispose();
  }

  String get _output {
    var lines = _input.text.split('\n');
    if (_trim) lines = lines.map((l) => l.trim()).toList();
    if (_removeEmpty) lines = lines.where((l) => l.trim().isNotEmpty).toList();
    if (_dedupe) lines = lines.toSet().toList();
    if (_sort) lines = [...lines]..sort();
    if (_reverseLines) lines = lines.reversed.toList();
    var s = lines.join('\n');
    if (_upper) s = s.toUpperCase();
    if (_lower) s = s.toLowerCase();
    if (_capitalize) {
      s = s.split(' ').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
    }
    if (_removeSpaces) s = s.replaceAll(' ', '');
    final f = _find.text;
    if (f.isNotEmpty) {
      try {
        s = _useRegexFind
            ? s.replaceAll(RegExp(f), _replace.text)
            : s.replaceAll(f, _replace.text);
      } catch (_) {}
    }
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final toggles = <(String, bool, void Function(bool))>[
      ('转大写', _upper, (v) => _upper = v),
      ('转小写', _lower, (v) => _lower = v),
      ('首字母大写', _capitalize, (v) => _capitalize = v),
      ('去除首尾空白', _trim, (v) => _trim = v),
      ('删除空行', _removeEmpty, (v) => _removeEmpty = v),
      ('行去重', _dedupe, (v) => _dedupe = v),
      ('行排序', _sort, (v) => _sort = v),
      ('行倒序', _reverseLines, (v) => _reverseLines = v),
      ('删除全部空格', _removeSpaces, (v) => _removeSpaces = v),
    ];
    return ToolScaffold(
      title: '文本批处理',
      body: ListView(
        children: [
          InputCard(label: '输入文本', controller: _input, hint: '按下方选项处理', maxLines: 8, onChanged: (_) => setState(() {})),
          const SectionLabel('处理选项'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              runSpacing: -4,
              children: [
                for (final (label, value, set) in toggles)
                  FilterChip(label: Text(label), selected: value, onSelected: (v) => setState(() => set(v))),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Card(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _find, decoration: const InputDecoration(labelText: '查找', isDense: true))),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: _replace, decoration: const InputDecoration(labelText: '替换为', isDense: true))),
                    ],
                  ),
                  Row(
                    children: [
                      StatefulBuilder(
                        builder: (context, setInner) => SwitchListTile(
                          value: _useRegexFind,
                          onChanged: (v) {
                            setInner(() {});
                            setState(() => _useRegexFind = v);
                          },
                          title: const Text('查找内容按正则解析'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          ResultCard(label: '处理结果', text: _output),
        ],
      ),
    );
  }
}
