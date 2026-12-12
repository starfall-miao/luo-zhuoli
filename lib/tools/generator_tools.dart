import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'widgets.dart';

/// 生成与随机工具集：密码 / UUID / 随机数 / 骰子 / 抽签。

class PasswordToolPage extends StatefulWidget {
  const PasswordToolPage({super.key});

  @override
  State<PasswordToolPage> createState() => _PasswordToolPageState();
}

class _PasswordToolPageState extends State<PasswordToolPage> {
  final _rng = Random.secure();
  double _length = 16;
  bool _lower = true, _upper = true, _digit = true, _symbol = true, _excludeAmbiguous = true;
  List<String> _results = [];

  static const _lowerChars = 'abcdefghijklmnopqrstuvwxyz';
  static const _upperChars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const _digitChars = '0123456789';
  static const _symbolChars = r'!@#$%^&*()-_=+[]{};:,.?/';
  static const _ambiguous = 'Il1O0oB8S5Z2G6q9';

  String _pool() {
    var p = '';
    if (_lower) p += _lowerChars;
    if (_upper) p += _upperChars;
    if (_digit) p += _digitChars;
    if (_symbol) p += _symbolChars;
    if (_excludeAmbiguous) {
      p = p.split('').where((c) => !_ambiguous.contains(c)).join();
    }
    return p;
  }

  String _generate(String pool) {
    final sb = StringBuffer();
    for (var i = 0; i < _length.round(); i++) {
      sb.write(pool[_rng.nextInt(pool.length)]);
    }
    return sb.toString();
  }

  void _regen() {
    final pool = _pool();
    if (pool.isEmpty) {
      setState(() => _results = []);
      toolToast(context, '请至少选择一种字符类型');
      return;
    }
    setState(() => _results = [for (var i = 0; i < 5; i++) _generate(pool)]);
  }

  @override
  Widget build(BuildContext context) {
    final pool = _pool();
    final entropy = pool.isEmpty ? 0.0 : _length * (log(pool.length) / log(2));
    return ToolScaffold(
      title: '密码生成器',
      actions: [IconButton(icon: const Icon(Icons.refresh), tooltip: '重新生成', onPressed: _regen)],
      body: ListView(
        children: [
          Card(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text('长度'),
                      Expanded(
                        child: Slider(
                          value: _length,
                          min: 4,
                          max: 64,
                          divisions: 60,
                          label: '${_length.round()}',
                          onChanged: (v) => setState(() => _length = v),
                        ),
                      ),
                      SizedBox(width: 34, child: Text('${_length.round()}', textAlign: TextAlign.end)),
                    ],
                  ),
                  if (_results.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: FilledButton.icon(
                        onPressed: _regen,
                        icon: const Icon(Icons.casino_outlined),
                        label: const Text('生成 5 组密码'),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SectionLabel('字符集'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              children: [
                FilterChip(label: const Text('小写 a-z'), selected: _lower, onSelected: (v) => setState(() => _lower = v)),
                FilterChip(label: const Text('大写 A-Z'), selected: _upper, onSelected: (v) => setState(() => _upper = v)),
                FilterChip(label: const Text('数字 0-9'), selected: _digit, onSelected: (v) => setState(() => _digit = v)),
                FilterChip(label: const Text('符号 !@#'), selected: _symbol, onSelected: (v) => setState(() => _symbol = v)),
                FilterChip(label: const Text('排除易混淆'), selected: _excludeAmbiguous, onSelected: (v) => _excludeAmbiguous = v),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Text(
              '当前可用字符 ${pool.length} 种，长度 ${_length.round()} 位，熵约 ${entropy.toStringAsFixed(1)} bit',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SectionLabel('生成结果（点击复制）'),
          for (final p in _results)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: ListTile(
                title: Text(p, style: const TextStyle(fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: IconButton(
                  icon: const Icon(Icons.copy_outlined, size: 18),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: p));
                    toolToast(context, '已复制');
                  },
                ),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: p));
                  toolToast(context, '已复制');
                },
              ),
            ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UUID
// ---------------------------------------------------------------------------

class UuidToolPage extends StatefulWidget {
  const UuidToolPage({super.key});

  @override
  State<UuidToolPage> createState() => _UuidToolPageState();
}

class _UuidToolPageState extends State<UuidToolPage> {
  final _rng = Random.secure();
  List<String> _results = [];

  String _v4() {
    final b = List<int>.generate(16, (_) => _rng.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40; // version 4
    b[8] = (b[8] & 0x3f) | 0x80; // variant 10
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  void _regen() => setState(() => _results = [for (var i = 0; i < 8; i++) _v4()]);

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: 'UUID 生成器',
      actions: [IconButton(icon: const Icon(Icons.refresh), tooltip: '重新生成', onPressed: _regen)],
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: _regen,
              icon: const Icon(Icons.casino_outlined),
              label: _results.isEmpty ? const Text('生成 8 个 UUID v4') : const Text('重新生成'),
            ),
          ),
          for (final u in _results)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: ListTile(
                dense: true,
                title: Text(u, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: u));
                  toolToast(context, '已复制');
                },
              ),
            ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 随机数
// ---------------------------------------------------------------------------

class RandomToolPage extends StatefulWidget {
  const RandomToolPage({super.key});

  @override
  State<RandomToolPage> createState() => _RandomToolPageState();
}

class _RandomToolPageState extends State<RandomToolPage> {
  final _min = TextEditingController(text: '1');
  final _max = TextEditingController(text: '100');
  final _count = TextEditingController(text: '5');
  bool _unique = false;
  final _rng = Random.secure();
  List<int> _results = [];
  String _error = '';

  void _generate() {
    final min = int.tryParse(_min.text.trim());
    final max = int.tryParse(_max.text.trim());
    final n = int.tryParse(_count.text.trim()) ?? 1;
    if (min == null || max == null || min > max) {
      setState(() => _error = '范围无效：需满足 最小值 ≤ 最大值');
      return;
    }
    final range = max - min + 1;
    if (_unique && n > range) {
      setState(() => _error = '不重复模式下，数量不能超过范围大小（$range）');
      return;
    }
    final out = <int>[];
    if (_unique) {
      final all = List<int>.generate(range, (i) => min + i);
      all.shuffle(_rng);
      out.addAll(all.take(n));
    } else {
      for (var i = 0; i < n; i++) {
        out.add(min + _rng.nextInt(range));
      }
    }
    setState(() {
      _error = '';
      _results = out;
    });
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: '随机数生成',
      actions: [IconButton(icon: const Icon(Icons.casino_outlined), tooltip: '生成', onPressed: _generate)],
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                Expanded(child: TextField(controller: _min, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '最小值', border: OutlineInputBorder(), isDense: true))),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('~')),
                Expanded(child: TextField(controller: _max, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '最大值', border: OutlineInputBorder(), isDense: true))),
                const SizedBox(width: 6),
                SizedBox(
                  width: 84,
                  child: TextField(controller: _count, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '数量', border: OutlineInputBorder(), isDense: true)),
                ),
              ],
            ),
          ),
          SwitchListTile(
            title: const Text('结果不重复'),
            value: _unique,
            onChanged: (v) => setState(() => _unique = v),
          ),
          if (_error.isNotEmpty) ResultCard(label: '错误', text: '⚠ $_error'),
          if (_results.isNotEmpty)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final v in _results)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('$v', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 骰子
// ---------------------------------------------------------------------------

class DiceToolPage extends StatefulWidget {
  const DiceToolPage({super.key});

  @override
  State<DiceToolPage> createState() => _DiceToolPageState();
}

class _DiceToolPageState extends State<DiceToolPage> {
  int _count = 2;
  final _rng = Random.secure();
  List<int> _dice = [1, 1];
  bool _rolling = false;

  Future<void> _roll() async {
    if (_rolling) return;
    setState(() => _rolling = true);
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      setState(() => _dice = [for (var d = 0; d < _count; d++) 1 + _rng.nextInt(6)]);
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
    setState(() => _rolling = false);
  }

  @override
  Widget build(BuildContext context) {
    final total = _dice.fold<int>(0, (a, b) => a + b);
    return ToolScaffold(
      title: '掷骰子',
      fab: FloatingActionButton.extended(
        onPressed: _rolling ? null : _roll,
        icon: const Icon(Icons.casino),
        label: const Text('掷一把'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(
              spacing: 6,
              children: [
                for (var n = 1; n <= 6; n++)
                  ChoiceChip(label: Text('$n 个'), selected: _count == n, onSelected: (_) => setState(() { _count = n; _dice = List.filled(n, 1); })),
              ],
            ),
          ),
          const Spacer(),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 14,
            children: [for (final d in _dice) _DiceFace(value: d, rolling: _rolling)],
          ),
          const SizedBox(height: 24),
          Text(
            _dice.length > 1 ? '合计：$total 点' : '$_dice 点',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _DiceFace extends StatelessWidget {
  const _DiceFace({required this.value, required this.rolling});

  final int value;
  final bool rolling;

  static const _pipPos = <int, List<(double, double)>>{
    1: [(0.5, 0.5)],
    2: [(0.26, 0.26), (0.74, 0.74)],
    3: [(0.26, 0.26), (0.5, 0.5), (0.74, 0.74)],
    4: [(0.26, 0.26), (0.74, 0.26), (0.26, 0.74), (0.74, 0.74)],
    5: [(0.26, 0.26), (0.74, 0.26), (0.5, 0.5), (0.26, 0.74), (0.74, 0.74)],
    6: [(0.26, 0.26), (0.74, 0.26), (0.26, 0.5), (0.74, 0.5), (0.26, 0.74), (0.74, 0.74)],
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: rolling ? cs.primary.withValues(alpha: 0.25) : cs.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.primary.withValues(alpha: 0.5), width: 2),
      ),
      child: CustomPaint(painter: _DicePainter(value, cs.primary)),
    );
  }
}

class _DicePainter extends CustomPainter {
  _DicePainter(this.value, this.color);

  final int value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final (x, y) in _DiceFace._pipPos[value] ?? const <(double, double)>[]) {
      canvas.drawCircle(Offset(x * size.width, y * size.height), size.width * 0.08, paint);
    }
  }

  @override
  bool shouldRepaint(_DicePainter oldDelegate) => oldDelegate.value != value;
}

// ---------------------------------------------------------------------------
// 抽签 / 抽奖
// ---------------------------------------------------------------------------

class LotteryToolPage extends StatefulWidget {
  const LotteryToolPage({super.key});

  @override
  State<LotteryToolPage> createState() => _LotteryToolPageState();
}

class _LotteryToolPageState extends State<LotteryToolPage> {
  final _items = TextEditingController(text: '张三\n李四\n王五\n赵六\n钱七');
  final _rng = Random.secure();
  int _pickCount = 1;
  List<String> _result = [];
  String _current = '';
  bool _running = false;

  Future<void> _draw() async {
    final pool = _items.text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (pool.isEmpty) {
      toolToast(context, '请先输入候选名单');
      return;
    }
    if (_pickCount > pool.length) {
      toolToast(context, '抽取数量不能超过候选数');
      return;
    }
    setState(() => _running = true);
    for (var i = 0; i < 14; i++) {
      await Future<void>.delayed(Duration(milliseconds: 50 + i * 14));
      setState(() => _current = pool[_rng.nextInt(pool.length)]);
    }
    final picked = [...pool]..shuffle(_rng);
    setState(() {
      _running = false;
      _result = picked.take(_pickCount).toList();
    });
  }

  @override
  void dispose() {
    _items.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '随机抽签',
      body: ListView(
        children: [
          InputCard(label: '候选名单（每行一个）', controller: _items, hint: '输入所有候选', maxLines: 8),
          const SectionLabel('抽取数量'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              children: [
                for (var n = 1; n <= 6; n++)
                  ChoiceChip(label: Text('$n'), selected: _pickCount == n, onSelected: (_) => setState(() => _pickCount = n)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: FilledButton.icon(
              onPressed: _running ? null : _draw,
              icon: const Icon(Icons.celebration_outlined),
              label: const Text('开始抽取'),
            ),
          ),
          if (_running || _current.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: Column(
                children: [
                  Text(_running ? '抽取中… $_current' : '恭喜以下候选：', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  if (!_running)
                    for (final r in _result)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          '🎉 $r',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: cs.primary),
                        ),
                      ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
