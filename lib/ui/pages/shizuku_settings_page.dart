import 'package:flutter/material.dart';

import '../../service_locator.dart';
import '../widgets/app_ui.dart';

/// Shizuku 策略设置页：切换 official / custom / auto 三种模式。
///
/// 对应原生自定义 Shizuku 兼容 API + 拦截层，让"注册的 API 不重复、可自定义"
/// 在界面上可操作。
class ShizukuSettingsPage extends StatefulWidget {
  const ShizukuSettingsPage({super.key});

  @override
  State<ShizukuSettingsPage> createState() => _ShizukuSettingsPageState();
}

class _ShizukuSettingsPageState extends State<ShizukuSettingsPage> {
  String _strategy = 'auto';
  bool _loading = true;

  static const _options = <(String, String, String)>[
    ('auto', '自动（推荐）', '官方 Shizuku 可用则桥接官方，否则走自定义 API'),
    ('official', '仅官方', '只使用官方 Shizuku app（rikka.shizuku）'),
    ('custom', '仅自定义', '只使用落·卓理自定义注册的 API（com.luozhuoli.api）'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await nativeBridge.shizukuGetStrategy();
    if (!mounted) return;
    setState(() {
      _strategy = s;
      _loading = false;
    });
  }

  Future<void> _set(String v) async {
    setState(() => _strategy = v);
    await nativeBridge.shizukuSetStrategy(v);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已切换到「${_label(v)}」策略')),
      );
    }
    await privilegeEngine.refresh();
  }

  String _label(String v) =>
      _options.firstWhere((o) => o.$1 == v, orElse: () => _options.first).$2;

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      children: [
        AppCard(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.api_rounded, color: cs.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '落·卓理使用自定义命名的 Shizuku 兼容 API（com.luozhuoli.api.*），'
                  '不与官方或其它魔改版冲突。以下策略决定请求如何被拦截与路由。',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
                ),
              ),
            ],
          ),
        ),
        const AppSectionTitle('路由策略'),
        AppCard(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: RadioGroup<String>(
            groupValue: _strategy,
            onChanged: (v) {
              if (v != null) _set(v);
            },
            child: Column(
              children: _options.map((o) {
                return RadioListTile<String>(
                  value: o.$1,
                  title: Text(o.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(o.$3, style: const TextStyle(fontSize: 12)),
                  activeColor: cs.primary,
                );
              }).toList(),
            ),
          ),
        ),
        const AppSectionTitle('当前策略'),
        AppCard(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('生效策略', style: Theme.of(context).textTheme.bodySmall),
                  const Spacer(),
                  StatusPill(label: _label(_strategy), color: cs.primary, dense: true),
                ],
              ),
              const SizedBox(height: 14),
              Text('自定义 API 标识', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              const SelectableText(
                'com.luozhuoli.api.ILuoApiService',
                style: TextStyle(fontFamily: 'monospace', fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
