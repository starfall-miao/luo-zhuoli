import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 屏幕滤镜：通过悬浮窗叠加半透明色层（需悬浮窗权限），由原生前台服务维持。
class ScreenFilterToolPage extends StatefulWidget {
  const ScreenFilterToolPage({super.key});

  @override
  State<ScreenFilterToolPage> createState() => _ScreenFilterToolPageState();
}

class _ScreenFilterToolPageState extends State<ScreenFilterToolPage> {
  static const _presets = <(String, Color)>[
    ('暖黄护眼', Color(0xFFFFAA00)),
    ('琥珀', Color(0xFFFF8800)),
    ('晨光', Color(0xFFFFD54F)),
    ('柔绿', Color(0xFF43A047)),
    ('夜空蓝', Color(0xFF2962FF)),
    ('暗红', Color(0xFFFF1744)),
    ('极暗', Color(0xFF000000)),
  ];

  int _colorValue = 0xFFFFAA00;
  double _alpha = 0.25;
  bool _active = false;
  bool _hasOverlayPermission = false;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    final perm = await nativeBridge.checkOverlayPermission();
    final active = await nativeBridge.isScreenFilterActive();
    if (!mounted) return;
    setState(() {
      _hasOverlayPermission = perm;
      _active = active;
      _checking = false;
    });
  }

  Future<void> _apply() async {
    if (!_hasOverlayPermission) {
      toolToast(context, '请先授予悬浮窗权限');
      return;
    }
    final ok = await nativeBridge.startScreenFilter(_colorValue, _alpha);
    if (!mounted) return;
    setState(() => _active = ok);
    toolToast(context, ok ? (_active ? '滤镜已开启' : '滤镜已更新') : '开启失败');
  }

  Future<void> _stop() async {
    await nativeBridge.stopScreenFilter();
    if (!mounted) return;
    setState(() => _active = false);
    toolToast(context, '滤镜已关闭');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolScaffold(
      title: '屏幕滤镜',
      actions: [
        IconButton(
          tooltip: '刷新状态',
          icon: const Icon(Icons.refresh),
          onPressed: _refreshStatus,
        ),
      ],
      body: _checking
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                if (!_hasOverlayPermission)
                  Card(
                    color: cs.errorContainer.withValues(alpha: 0.45),
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('需要悬浮窗权限', style: TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          const Text('屏幕滤镜以系统悬浮层实现，需要「显示在其他应用上层」权限。'),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            icon: const Icon(Icons.open_in_new, size: 18),
                            label: const Text('去授权'),
                            onPressed: () async {
                              await nativeBridge.requestOverlayPermission();
                              if (!mounted) return;
                              await Future<void>.delayed(const Duration(milliseconds: 600));
                              await _refreshStatus();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                const SectionLabel('滤镜颜色'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final (name, color) in _presets)
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            setState(() => _colorValue = color.toARGB32());
                            if (_active) _apply();
                          },
                          child: Container(
                            width: 74,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: _colorValue == color.toARGB32() ? 0.45 : 0.18),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _colorValue == color.toARGB32() ? cs.primary : cs.outlineVariant,
                                width: _colorValue == color.toARGB32() ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                ),
                                const SizedBox(height: 4),
                                Text(name, style: const TextStyle(fontSize: 10.5)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SectionLabel('不透明度'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      const Icon(Icons.opacity, size: 18),
                      Expanded(
                        child: Slider(
                          value: _alpha,
                          min: 0.05,
                          max: 0.7,
                          divisions: 65,
                          label: '${(_alpha * 100).round()}%',
                          onChanged: (v) => setState(() => _alpha = v),
                          onChangeEnd: (_) {
                            if (_active) _apply();
                          },
                        ),
                      ),
                      SizedBox(width: 46, child: Text('${(_alpha * 100).round()}%', textAlign: TextAlign.end)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          icon: Icon(_active ? Icons.tune : Icons.play_arrow),
                          label: Text(_active ? '更新滤镜' : '开启滤镜'),
                          onPressed: _apply,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.stop),
                          label: const Text('关闭滤镜'),
                          onPressed: _active ? _stop : null,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Text(
                    _active ? '滤镜运行中（通知栏可查看）。切换页面后仍保持生效。' : '滤镜未开启。开启后页面会覆盖一层半透明色，可降低蓝光与亮度。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SectionLabel('说明'),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Text(
                    '• 叠加层不拦截触摸（FLAG_NOT_TOUCHABLE），不影响操作。\n'
                    '• 颜色与透明度可随滑杆实时调整。\n'
                    '• 关闭滤镜会停止前台服务并移除叠加层。',
                  ),
                ),
              ],
            ),
    );
  }
}
