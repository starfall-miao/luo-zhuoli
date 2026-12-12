import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import 'widgets.dart';

/// 编码转换工具集：Base64 / URL / Hex / Unicode / 摩斯密码 / ROT13 / HTML 实体。
/// 每个工具 = 编码规格（双向转换函数）+ 通用页面。

class CodecSpec {
  const CodecSpec(this.name, this.desc, this.encode, this.decode);

  final String name;
  final String desc;
  final String Function(String s) encode;
  final String Function(String s) decode; // 抛异常则页面显示错误
}

class CodecToolPage extends StatefulWidget {
  const CodecToolPage({super.key, required this.spec});

  final CodecSpec spec;

  @override
  State<CodecToolPage> createState() => _CodecToolPageState();
}

class _CodecToolPageState extends State<CodecToolPage> {
  final _input = TextEditingController();
  String _encoded = '';
  String _decoded = '';
  String _decodeError = '';
  String _encodeError = '';

  void _recompute(String s) {
    setState(() {
      _encodeError = '';
      _decodeError = '';
      if (s.isEmpty) {
        _encoded = '';
        _decoded = '';
        return;
      }
      try {
        _encoded = widget.spec.encode(s);
      } catch (e) {
        _encoded = '';
        _encodeError = e.toString();
      }
      try {
        _decoded = widget.spec.decode(s);
      } catch (e) {
        _decoded = '';
        _decodeError = e.toString();
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: widget.spec.name,
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Text(widget.spec.desc, style: Theme.of(context).textTheme.bodySmall),
          ),
          InputCard(
            label: '输入',
            controller: _input,
            hint: '输入内容，同时尝试编码与解码',
            onChanged: _recompute,
            suffix: IconButton(
              icon: const Icon(Icons.clear, size: 18),
              onPressed: () {
                _input.clear();
                _recompute('');
              },
            ),
          ),
          ResultCard(label: '编码结果', text: _encodeError.isEmpty ? _encoded : '⚠ $_encodeError'),
          ResultCard(label: '解码结果', text: _decodeError.isEmpty ? _decoded : '⚠ 无法解码：$_decodeError'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 各编码规格
// ---------------------------------------------------------------------------

final base64Spec = CodecSpec(
  'Base64 编解码',
  '文本与 Base64 互转（UTF-8 安全）。',
  (s) => base64Encode(utf8.encode(s)),
  (s) => utf8.decode(base64Decode(s.trim())),
);

final urlSpec = CodecSpec(
  'URL 编解码',
  'URL 百分号编码（encodeURIComponent 语义）。',
  (s) => Uri.encodeComponent(s),
  (s) => Uri.decodeComponent(s.trim()),
);

final hexSpec = CodecSpec(
  'Hex 十六进制',
  '文本与十六进制字节串互转。',
  (s) => utf8.encode(s).map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
  (s) {
    final hex = s.trim().replaceAll(RegExp(r'[\s,]+'), '');
    if (hex.length.isOdd || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(hex)) {
      throw const FormatException('不是合法的十六进制串');
    }
    return utf8.decode([for (var i = 0; i < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)], allowMalformed: true);
  },
);

final unicodeSpec = CodecSpec(
  'Unicode 转义',
  '文本与 \\uXXXX 转义序列互转。',
  (s) => s.runes.map((r) => r > 0xFFFF ? '\\u{${r.toRadixString(16)}}' : '\\u${r.toRadixString(16).padLeft(4, '0')}').join(),
  (s) {
    final out = StringBuffer();
    var rest = s.trim();
    final re = RegExp(r'\\u\{([0-9a-fA-F]+)\}|\\u([0-9a-fA-F]{4})');
    while (rest.isNotEmpty) {
      final m = re.firstMatch(rest);
      if (m == null) {
        out.write(rest);
        break;
      }
      if (m.start > 0) out.write(rest.substring(0, m.start));
      final code = int.parse(m.group(1) ?? m.group(2)!, radix: 16);
      out.write(String.fromCharCode(code));
      rest = rest.substring(m.end);
    }
    return out.toString();
  },
);

const _morseTable = <String, String>{
  'A': '.-', 'B': '-...', 'C': '-.-.', 'D': '-..', 'E': '.', 'F': '..-.', 'G': '--.',
  'H': '....', 'I': '..', 'J': '.---', 'K': '-.-', 'L': '.-..', 'M': '--', 'N': '-.',
  'O': '---', 'P': '.--.', 'Q': '--.-', 'R': '.-.', 'S': '...', 'T': '-',
  'U': '..-', 'V': '...-', 'W': '.--', 'X': '-..-', 'Y': '-.--', 'Z': '--..',
  '0': '-----', '1': '.----', '2': '..---', '3': '...--', '4': '....-',
  '5': '.....', '6': '-....', '7': '--...', '8': '---..', '9': '----.',
  '.': '.-.-.-', ',': '--..--', '?': '..--..', '!': '-.-.--', '/': '-..-.',
  '(': '-.--.', ')': '-.--.-', ':': '---...', '=': '-...-', '+': '.-.-.',
  '-': '-....-', '"': '.-..-.', '@': '.--.-.', "'": '.----.',
};
final _morseReverse = {for (final e in _morseTable.entries) e.value: e.key};

final morseSpec = CodecSpec(
  '摩斯密码',
  '字母数字与摩斯电码互转；空格分隔字符，/ 分隔单词。',
  (s) => s.toUpperCase().split(' ').map((word) {
        return word.charactersMapped().map((c) => _morseTable[c] ?? '').where((m) => m.isNotEmpty).join(' ');
      }).where((w) => w.isNotEmpty).join(' / '),
  (s) {
    final words = s.trim().split(RegExp(r'\s*/\s*'));
    return words.map((w) {
      return w.trim().split(RegExp(r'\s+')).map((code) {
        final c = _morseReverse[code];
        if (c == null && code.isNotEmpty) throw FormatException('未知电码「$code」');
        return c ?? '';
      }).join();
    }).join(' ');
  },
);

final rot13Spec = CodecSpec(
  'ROT13',
  '经典的字母位移 13 位变换，编码即解码。',
  _rot13,
  _rot13,
);

String _rot13(String s) {
  const upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  return String.fromCharCodes(s.runes.map((r) {
    if (r >= 65 && r <= 90) return upper.codeUnitAt((r - 65 + 13) % 26);
    if (r >= 97 && r <= 122) return upper.toLowerCase().codeUnitAt((r - 97 + 13) % 26);
    return r;
  }));
}

extension _CharMap on String {
  Iterable<String> charactersMapped() => split('');
}

final htmlEntitySpec = CodecSpec(
  'HTML 实体',
  '文本与 HTML 实体（&amp; 等 / 数字实体）互转。',
  (s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;'),
  (s) => s
      .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)))
      .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m.group(1)!)))
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&'),
);

// ---------------------------------------------------------------------------
// 哈希计算
// ---------------------------------------------------------------------------

class HashToolPage extends StatefulWidget {
  const HashToolPage({super.key});

  @override
  State<HashToolPage> createState() => _HashToolPageState();
}

class _HashToolPageState extends State<HashToolPage> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bytes = utf8.encode(_input.text);
    final algorithms = <String, String>{
      'MD5': md5.convert(bytes).toString(),
      'SHA-1': sha1.convert(bytes).toString(),
      'SHA-224': sha224.convert(bytes).toString(),
      'SHA-256': sha256.convert(bytes).toString(),
      'SHA-384': sha384.convert(bytes).toString(),
      'SHA-512': sha512.convert(bytes).toString(),
    };
    return ToolScaffold(
      title: '哈希计算',
      body: ListView(
        children: [
          InputCard(
            label: '输入文本',
            controller: _input,
            hint: '实时计算下方哈希值',
            onChanged: (_) => setState(() {}),
          ),
          const SectionLabel('摘要结果'),
          for (final e in algorithms.entries) ResultCard(label: e.key, text: e.value),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 进制转换
// ---------------------------------------------------------------------------

class BaseConvertToolPage extends StatefulWidget {
  const BaseConvertToolPage({super.key});

  @override
  State<BaseConvertToolPage> createState() => _BaseConvertToolPageState();
}

class _BaseConvertToolPageState extends State<BaseConvertToolPage> {
  final _input = TextEditingController();
  int _from = 10;

  static const _baseNames = {
    2: '二进制 BIN',
    8: '八进制 OCT',
    10: '十进制 DEC',
    16: '十六进制 HEX',
    32: 'Base32',
    36: 'Base36',
  };

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    BigInt? value;
    var error = '';
    final raw = _input.text.trim();
    if (raw.isNotEmpty) {
      try {
        value = BigInt.parse(raw.toLowerCase(), radix: _from);
      } catch (_) {
        error = '无法按 $_baseNames[_from] 解析「$raw」（仅支持整数）';
      }
    }
    return ToolScaffold(
      title: '进制转换',
      body: ListView(
        children: [
          InputCard(
            label: '输入数值（$_baseNames[_from]）',
            controller: _input,
            hint: '例如：255 / 0xFF / 1010',
            onChanged: (_) => setState(() {}),
          ),
          SectionLabel('原进制'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (final b in _baseNames.keys)
                  ChoiceChip(
                    label: Text(_baseNames[b]!),
                    selected: _from == b,
                    onSelected: (_) => setState(() => _from = b),
                  ),
              ],
            ),
          ),
          const SectionLabel('转换结果'),
          if (error.isNotEmpty) ResultCard(label: '错误', text: '⚠ $error'),
          if (value != null && error.isEmpty)
            for (final b in _baseNames.keys) ResultCard(label: _baseNames[b]!, text: value!.toRadixString(b).toUpperCase()),
        ],
      ),
    );
  }
}
