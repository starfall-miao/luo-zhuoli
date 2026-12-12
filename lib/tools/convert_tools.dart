import 'package:flutter/material.dart';

import 'widgets.dart';

/// 换算转换工具集：时间戳 / 单位换算 / 人民币大写。

class TimestampToolPage extends StatefulWidget {
  const TimestampToolPage({super.key});

  @override
  State<TimestampToolPage> createState() => _TimestampToolPageState();
}

class _TimestampToolPageState extends State<TimestampToolPage> {
  final _tsCtrl = TextEditingController();
  DateTime _dt = DateTime.now();

  String _format(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    String three(int v) => v.toString().padLeft(3, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}:${two(d.second)}.${three(d.millisecond)}';
  }

  @override
  void dispose() {
    _tsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    DateTime? parsed;
    var error = '';
    final raw = _tsCtrl.text.trim();
    if (raw.isNotEmpty) {
      final v = int.tryParse(raw);
      if (v == null) {
        error = '请输入纯数字时间戳';
      } else if (raw.length == 13) {
        parsed = DateTime.fromMillisecondsSinceEpoch(v);
      } else if (raw.length == 10) {
        parsed = DateTime.fromMillisecondsSinceEpoch(v * 1000);
      } else if (raw.length == 16) {
        parsed = DateTime.fromMicrosecondsSinceEpoch(v);
      } else {
        parsed = DateTime.fromMillisecondsSinceEpoch(v * 1000);
        error = '位数异常，已按秒处理';
      }
    }
    final utc = parsed?.toUtc();
    final diff = parsed == null ? null : DateTime.now().difference(parsed);
    String relative(Duration d) {
      if (d.isNegative) {
        final f = -d;
        return '未来 ${f.inDays} 天 ${f.inHours % 24} 时 ${f.inMinutes % 60} 分后';
      }
      return '${d.inDays} 天 ${d.inHours % 24} 时 ${d.inMinutes % 60} 分前';
    }

    return ToolScaffold(
      title: '时间戳转换',
      body: ListView(
        children: [
          InputCard(
            label: '时间戳（秒/毫秒/微秒自动识别）',
            controller: _tsCtrl,
            hint: '例如 1751241600 或 1751241600000',
            maxLines: 1,
            onChanged: (_) => setState(() {}),
            suffix: IconButton(
              tooltip: '取当前时间',
              icon: const Icon(Icons.schedule, size: 18),
              onPressed: () {
                final now = DateTime.now();
                setState(() {
                  _tsCtrl.text = '${now.millisecondsSinceEpoch ~/ 1000}';
                  _dt = now;
                });
              },
            ),
          ),
          if (error.isNotEmpty) ResultCard(label: '提示', text: error),
          if (parsed != null) ...[
            Card(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    InfoRow('本地时间', _format(parsed), monospace: true),
                    InfoRow('UTC 时间', _format(utc!), monospace: true),
                    InfoRow('ISO 8601', parsed.toIso8601String(), monospace: true),
                    InfoRow('相对时间', relative(diff!)),
                    InfoRow('星期', ['一', '二', '三', '四', '五', '六', '日'][parsed.weekday - 1]),
                  ],
                ),
              ),
            ),
          ],
          const SectionLabel('反向：选日期时间 → 时间戳'),
          Card(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('${_dt.year}-${_dt.month.toString().padLeft(2, '0')}-${_dt.day.toString().padLeft(2, '0')}',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      TextButton(
                        child: const Text('选择'),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _dt,
                            firstDate: DateTime(1970),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) setState(() => _dt = picked);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text('${_dt.hour.toString().padLeft(2, '0')}:${_dt.minute.toString().padLeft(2, '0')}',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      TextButton(
                        child: const Text('选择'),
                        onPressed: () async {
                          final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_dt));
                          if (picked != null) {
                            setState(() => _dt = DateTime(_dt.year, _dt.month, _dt.day, picked.hour, picked.minute));
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  InfoRow('Unix 秒', '${_dt.millisecondsSinceEpoch ~/ 1000}', monospace: true),
                  InfoRow('Unix 毫秒', '${_dt.millisecondsSinceEpoch}', monospace: true),
                  InfoRow('ISO 8601', _dt.toIso8601String(), monospace: true),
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
// 单位换算
// ---------------------------------------------------------------------------

class _UnitDef {
  const _UnitDef(this.name, this.factor);
  final String name;
  final double factor; // 相对基准单位的系数
}

const _unitCategories = <String, List<_UnitDef>>{
  '长度': [
    _UnitDef('纳米 nm', 1e-9), _UnitDef('微米 μm', 1e-6), _UnitDef('毫米 mm', 0.001),
    _UnitDef('厘米 cm', 0.01), _UnitDef('米 m', 1), _UnitDef('千米 km', 1000),
    _UnitDef('英寸 in', 0.0254), _UnitDef('英尺 ft', 0.3048), _UnitDef('码 yd', 0.9144),
    _UnitDef('英里 mi', 1609.344), _UnitDef('市寸', 1 / 30), _UnitDef('市尺', 1 / 3), _UnitDef('市里', 500),
  ],
  '重量': [
    _UnitDef('毫克 mg', 1e-6), _UnitDef('克 g', 0.001), _UnitDef('千克 kg', 1),
    _UnitDef('吨 t', 1000), _UnitDef('斤', 0.5), _UnitDef('两', 0.05),
    _UnitDef('盎司 oz', 0.028349523125), _UnitDef('磅 lb', 0.45359237), _UnitDef('英吨', 1016.0469088),
  ],
  '面积': [
    _UnitDef('平方毫米 mm²', 1e-6), _UnitDef('平方厘米 cm²', 1e-4), _UnitDef('平方米 m²', 1),
    _UnitDef('公顷 ha', 1e4), _UnitDef('平方千米 km²', 1e6), _UnitDef('亩', 2000 / 3),
    _UnitDef('平方英寸 in²', 0.00064516), _UnitDef('平方英尺 ft²', 0.09290304), _UnitDef('英亩', 4046.8564224),
  ],
  '体积': [
    _UnitDef('毫升 mL', 0.001), _UnitDef('升 L', 1), _UnitDef('立方米 m³', 1000),
    _UnitDef('立方厘米 cm³', 0.001), _UnitDef('加仑(美)', 3.785411784), _UnitDef('夸脱(美)', 0.946352946),
    _UnitDef('品脱(美)', 0.473176473), _UnitDef('液量盎司(美)', 0.0295735295625),
  ],
  '速度': [
    _UnitDef('米/秒 m/s', 1), _UnitDef('千米/时 km/h', 1 / 3.6), _UnitDef('英里/时 mph', 0.44704),
    _UnitDef('节 kn', 0.514444), _UnitDef('英尺/秒 ft/s', 0.3048), _UnitDef('马赫', 340.29),
  ],
  '数据存储': [
    _UnitDef('Bit', 1 / 8), _UnitDef('Byte', 1), _UnitDef('KB', 1024), _UnitDef('MB', 1024 * 1024),
    _UnitDef('GB', 1024 * 1024 * 1024), _UnitDef('TB', 1024 * 1024 * 1024 * 1024.0),
  ],
};

class UnitConvertToolPage extends StatefulWidget {
  const UnitConvertToolPage({super.key});

  @override
  State<UnitConvertToolPage> createState() => _UnitConvertToolPageState();
}

class _UnitConvertToolPageState extends State<UnitConvertToolPage> {
  String _category = '长度';
  int _fromIdx = 4, _toIdx = 5;
  final _value = TextEditingController(text: '1');

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTemp = _category == '温度';
    final units = isTemp
        ? const [_UnitDef('摄氏度 ℃', 1), _UnitDef('华氏度 ℉', 1), _UnitDef('开尔文 K', 1), _UnitDef('兰氏度 °R', 1)]
        : _unitCategories[_category]!;
    _fromIdx = _fromIdx.clamp(0, units.length - 1);
    _toIdx = _toIdx.clamp(0, units.length - 1);
    final v = double.tryParse(_value.text.trim());

    String result = '—';
    if (v != null) {
      if (isTemp) {
        result = _convertTemp(v, _fromIdx, _toIdx);
      } else {
        final base = v * units[_fromIdx].factor;
        final out = base / units[_toIdx].factor;
        result = out == 0 ? '0' : out.toStringAsPrecision(10).replaceAll(RegExp(r'\.?0+$'), '');
      }
    }
    return ToolScaffold(
      title: '单位换算',
      body: ListView(
        children: [
          SectionLabel('类别'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              children: [
                for (final c in [..._unitCategories.keys, '温度'])
                  ChoiceChip(
                    label: Text(c),
                    selected: _category == c,
                    onSelected: (_) => setState(() {
                      _category = c;
                      _fromIdx = 0;
                      _toIdx = 1;
                    }),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _value,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(labelText: '数值', border: OutlineInputBorder(), isDense: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.swap_horiz),
                  tooltip: '交换',
                  onPressed: () => setState(() {
                    final t = _fromIdx;
                    _fromIdx = _toIdx;
                    _toIdx = t;
                  }),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _fromIdx,
                    decoration: const InputDecoration(labelText: '从', border: OutlineInputBorder(), isDense: true),
                    items: [for (var i = 0; i < units.length; i++) DropdownMenuItem(value: i, child: Text(units[i].name, overflow: TextOverflow.ellipsis))],
                    onChanged: (v) => setState(() => _fromIdx = v ?? 0),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _toIdx,
                    decoration: const InputDecoration(labelText: '到', border: OutlineInputBorder(), isDense: true),
                    items: [for (var i = 0; i < units.length; i++) DropdownMenuItem(value: i, child: Text(units[i].name, overflow: TextOverflow.ellipsis))],
                    onChanged: (v) => setState(() => _toIdx = v ?? 1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text('$_value ${units[_fromIdx].name} =', style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 6),
                  SelectableText(
                    result,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary),
                  ),
                  Text(units[_toIdx].name, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  String _convertTemp(double v, int from, int to) {
    double celsius;
    switch (from) {
      case 1: celsius = (v - 32) * 5 / 9;
      case 2: celsius = v - 273.15;
      case 3: celsius = (v - 491.67) * 5 / 9;
      default: celsius = v;
    }
    double out;
    switch (to) {
      case 1: out = celsius * 9 / 5 + 32;
      case 2: out = celsius + 273.15;
      case 3: out = (celsius + 273.15) * 9 / 5;
      default: out = celsius;
    }
    return out.toStringAsPrecision(8).replaceAll(RegExp(r'\.?0+$'), '');
  }
}

// ---------------------------------------------------------------------------
// 人民币大写
// ---------------------------------------------------------------------------

class RmbUpperToolPage extends StatefulWidget {
  const RmbUpperToolPage({super.key});

  @override
  State<RmbUpperToolPage> createState() => _RmbUpperToolPageState();
}

class _RmbUpperToolPageState extends State<RmbUpperToolPage> {
  final _input = TextEditingController(text: '12345.67');

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  static const _digits = ['零', '壹', '贰', '叁', '肆', '伍', '陆', '柒', '捌', '玖'];
  static const _sectionUnits = ['', '万', '亿', '兆'];
  static const _groupUnits = ['', '拾', '佰', '仟'];

  String _convert(String raw) {
    var txt = raw.trim().replaceAll(RegExp(r'[^0-9.]'), '');
    if (txt.isEmpty) return '';
    final dot = txt.indexOf('.');
    var intPart = dot >= 0 ? txt.substring(0, dot) : txt;
    var decPart = dot >= 0 ? txt.substring(dot + 1) : '';
    if (intPart.isEmpty) intPart = '0';
    intPart = intPart.replaceFirst(RegExp(r'^0+'), '');
    if (intPart.isEmpty) intPart = '0';
    if (intPart.length > 16) return '数值过大（整数部分不超过 16 位）';
    decPart = decPart.length > 2 ? decPart.substring(0, 2) : decPart;

    // 整数部分
    var intUpper = '';
    final intDigits = intPart.split('').reversed.toList();
    final sections = <String>[];
    for (var i = 0; i < intDigits.length; i += 4) {
      final chunk = intDigits.sublist(i, i + 4 > intDigits.length ? intDigits.length : i + 4);
      var section = '';
      var zeroPending = false;
      var allZero = true;
      for (var j = 0; j < chunk.length; j++) {
        final d = int.parse(chunk[j]);
        if (d == 0) {
          zeroPending = true;
        } else {
          allZero = false;
          if (zeroPending && section.isNotEmpty) section = '零$section';
          zeroPending = false;
          section = '${_digits[d]}${_groupUnits[j]}$section';
        }
      }
      if (!allZero) {
        sections.add(section);
      } else {
        sections.add('');
      }
    }
    for (var i = 0; i < sections.length; i++) {
      if (sections[i].isNotEmpty) {
        intUpper = '${sections[i]}${_sectionUnits[i]}$intUpper';
      }
    }
    if (intUpper.isEmpty) intUpper = '零';

    // 小数部分
    var decUpper = '';
    if (decPart.isNotEmpty && decPart != '00') {
      final jiao = decPart[0] == '0' ? null : int.parse(decPart[0]);
      final fen = decPart.length < 2 || decPart[1] == '0' ? null : int.parse(decPart[1]);
      if (jiao != null) decUpper += '${_digits[jiao]}角';
      if (fen != null) decUpper += (jiao == null && intUpper != '零' ? '零' : '') + '${_digits[fen]}分';
    }
    if (intUpper == '零' && decUpper.isEmpty) return '零元整';
    if (decUpper.isEmpty) return '$intUpper元整';
    if (intUpper == '零') return decUpper;
    return '$intUpper元$decUpper';
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: '人民币大写',
      body: ListView(
        children: [
          InputCard(label: '金额', controller: _input, hint: '例如 12345.67', maxLines: 1, onChanged: (_) => setState(() {})),
          ResultCard(label: '大写金额', text: _convert(_input.text)),
          const SectionLabel('说明'),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Text('按银行业标准转换：零壹贰叁肆伍陆柒捌玖 + 拾佰仟万亿兆，角分精确到两位小数，多余位数自动截断。'),
          ),
        ],
      ),
    );
  }
}
