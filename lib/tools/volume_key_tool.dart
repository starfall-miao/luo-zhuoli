import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 音量键长按切歌：开启后长按音量 +/- 切换上一首/下一首（依赖无障碍服务）。
class VolumeKeyToolPage extends StatefulWidget {
  const VolumeKeyToolPage({super.key});

  @override
  State<VolumeKeyToolPage> createState() => _VolumeKeyToolPageState();
}

class _VolumeKeyToolPageState extends State<VolumeKeyToolPage> {
  static const _key = 'volume_key_track';

  bool _enabled = false;
  bool _accessibility = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final a11y = await nativeBridge.isAccessibilityEnabled();
    if (!mounted) return;
    setState(() {
      _enabled = prefs.getBool(_key) ?? false;
      _accessibility = a11y;
      _loading = false;
    });
  }

  Future<void> _toggle(bool v) async {
    setState(() => _enabled = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, v);
    if (mounted) toolToast(context, v ? '已开启：长按音量键切歌' : '已关闭音量键切歌');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '音量键切歌',
      actions: [IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Text('开启后：长按音量+ 下一首、长按音量- 上一首。功能通过本应用的无障碍服务拦截按键事件实现，需开启无障碍服务。'),
                ),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: SwitchListTile(
                    title: const Text('音量键长按切歌'),
                    subtitle: const Text('长按音量键切换媒体曲目'),
                    value: _enabled,
                    onChanged: _toggle,
                  ),
                ),
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _accessibility ? Icons.check_circle : Icons.error_outline,
                              color: _accessibility ? cs.primary : cs.error,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _accessibility ? '无障碍服务已开启' : '无障碍服务未开启（功能不会生效）',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            if (!_accessibility)
                              TextButton(
                                onPressed: () async {
                                  await nativeBridge.openAccessibilitySettings();
                                  await Future<void>.delayed(const Duration(milliseconds: 800));
                                  if (mounted) _load();
                                },
                                child: const Text('去开启'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SectionLabel('提示'),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Text('短按音量键行为不变；若系统或其它无障碍服务拦截按键，可能导致本功能失效。'),
                ),
              ],
            ),
    );
  }
}
