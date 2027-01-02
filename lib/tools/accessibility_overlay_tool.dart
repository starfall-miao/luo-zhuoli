import 'package:flutter/material.dart';

import '../service_locator.dart';
import '../theme/app_theme.dart';
import '../ui/widgets/app_ui.dart';
import 'widgets.dart';

/// 无障碍与悬浮窗管理：查看/开关无障碍服务，按应用管理 SYSTEM_ALERT_WINDOW。
class AccessibilityOverlayToolPage extends StatefulWidget {
  const AccessibilityOverlayToolPage({super.key});

  @override
  State<AccessibilityOverlayToolPage> createState() => _AccessibilityOverlayToolPageState();
}

class _AccessibilityOverlayToolPageState extends State<AccessibilityOverlayToolPage> {
  static const _ourComponent =
      'com.luozhuoli.luo_zhuoli/com.luozhuoli.luo_zhuoli.LuoAccessibilityService';

  bool _loading = true;
  bool _busy = false;
  String _enabledRaw = '';
  List<Map<Object?, Object?>> _apps = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final r = await nativeBridge.runShell('settings get secure enabled_accessibility_services', useRoot: true);
    final apps = await nativeBridge.getInstalledApps();
    apps.sort((a, b) => '${a['appName']}'.toLowerCase().compareTo('${b['appName']}'.toLowerCase()));
    if (!mounted) return;
    setState(() {
      _enabledRaw = (r['stdout'] ?? '').trim();
      _apps = apps;
      _loading = false;
    });
  }

  List<String> get _enabledList {
    if (_enabledRaw.isEmpty || _enabledRaw == 'null') return [];
    return _enabledRaw.split(':').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  bool get _oursEnabled => _enabledList.contains(_ourComponent);

  Future<void> _setOurs(bool enable) async {
    if (_busy) return;
    setState(() => _busy = true);
    final list = [..._enabledList];
    if (enable) {
      if (!list.contains(_ourComponent)) list.add(_ourComponent);
    } else {
      list.remove(_ourComponent);
    }
    final joined = list.join(':');
    final put = list.isEmpty
        ? 'settings delete secure enabled_accessibility_services'
        : "settings put secure enabled_accessibility_services '$joined'";
    final r = await nativeBridge.runShell('$put; settings put secure accessibility_enabled ${list.isEmpty ? 0 : 1}', useRoot: true);
    if (!mounted) return;
    setState(() => _busy = false);
    toolToast(context, (r['exitCode'] ?? '-1') == '0' ? (enable ? '已启用本应用无障碍服务' : '已停用本应用无障碍服务') : '操作失败（需要 root / Shizuku）');
    await _refresh();
  }

  Future<void> _overlayDialog(Map<Object?, Object?> app) async {
    final pkg = '${app['packageName']}';
    final r = await nativeBridge.runShell('cmd appops get $pkg SYSTEM_ALERT_WINDOW', useRoot: true);
    final out = '${r['stdout'] ?? ''}${r['stderr'] ?? ''}'.trim();
    final m = RegExp(r'SYSTEM_ALERT_WINDOW:\s*([a-z]+)').firstMatch(out);
    final state = m?.group(1) ?? 'default';
    if (!mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('悬浮窗 · ${app['appName']}'),
        content: Text('$pkg\n\n当前状态：${state == 'allow' ? '允许' : state == 'deny' || state == 'ignore' ? '拒绝' : '默认（未设置）'}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'default'), child: const Text('默认')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'deny'), child: const Text('拒绝')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'allow'), child: const Text('允许')),
        ],
      ),
    );
    if (choice == null) return;
    final res = await nativeBridge.runShell('cmd appops set $pkg SYSTEM_ALERT_WINDOW $choice', useRoot: true);
    if (!mounted) return;
    toolToast(context, (res['exitCode'] ?? '-1') == '0' ? '已设置为 $choice' : '操作失败（需要 root / Shizuku）');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _query.toLowerCase();
    final filtered = _apps
        .where((a) => q.isEmpty || '${a['appName']}'.toLowerCase().contains(q) || '${a['packageName']}'.toLowerCase().contains(q))
        .take(80)
        .toList();
    return ToolScaffold(
      title: '无障碍与悬浮窗',
      actions: [IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _refresh)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                const AppSectionTitle('无障碍服务'),
                AppCard(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '本应用无障碍服务：${_oursEnabled ? '已启用' : '未启用'}',
                              style: TextStyle(fontWeight: FontWeight.w700, color: _oursEnabled ? AppColors.ok(cs) : cs.onSurfaceVariant),
                            ),
                          ),
                          Switch(
                            value: _oursEnabled,
                            onChanged: _busy ? null : (v) => _setOurs(v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('当前已启用的无障碍服务：', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 4),
                      SelectableText(
                        _enabledList.isEmpty ? '（无）' : _enabledList.join('\n'),
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => nativeBridge.openAccessibilitySettings(),
                            icon: const Icon(Icons.open_in_new, size: 16),
                            label: const Text('打开无障碍设置'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('以 root/Shizuku 修改 enabled_accessibility_services 可直接启停本应用服务；系统可能要求重新进入无障碍设置确认。', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                const AppSectionTitle('悬浮窗管理（按应用）'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: '搜索应用',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                for (final a in filtered)
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.picture_in_picture_alt_outlined, size: 20, color: cs.primary),
                    title: Text('${a['appName']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${a['packageName']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    trailing: Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                    onTap: () => _overlayDialog(a),
                  ),
              ],
            ),
    );
  }
}
