import 'dart:async';

import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 系统权限状态总览：Root / Shizuku·Stellar / Dhizuku / 设备管理员 / 无障碍 / 悬浮窗 / 所有文件访问 / 通知。
class PermissionStatusToolPage extends StatefulWidget {
  const PermissionStatusToolPage({super.key});

  @override
  State<PermissionStatusToolPage> createState() => _PermissionStatusToolPageState();
}

class _PermissionStatusToolPageState extends State<PermissionStatusToolPage> with WidgetsBindingObserver {
  bool _loading = true;
  Map<String, bool> _status = {};
  String _shizukuManager = '';
  Map<String, Object?> _dhizuku = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 从系统设置 / 其它管理器返回时刷新权限状态
    if (state == AppLifecycleState.resumed && !_loading) {
      unawaited(Future<void>.delayed(const Duration(milliseconds: 400), () {
        if (mounted) _refresh();
      }));
    }
  }

  Future<void> _refresh() async {
    final root = await nativeBridge.isRootAvailable();
    final installed = await nativeBridge.shizukuInstalled();
    final alive = await nativeBridge.shizukuBinderAlive();
    final shizukuPerm = await nativeBridge.shizukuCheckPermission();
    final manager = await nativeBridge.shizukuManager();
    final dhizuku = await nativeBridge.dhizukuStatus();
    final admin = await nativeBridge.isAdminActive();
    final accessibility = await nativeBridge.isAccessibilityEnabled();
    final overlay = await nativeBridge.checkOverlayPermission();
    final allFiles = await nativeBridge.isAllFilesAccess();
    final notif = await nativeBridge.areNotificationsEnabled();
    if (!mounted) return;
    setState(() {
      _status = {
        'root': root,
        'shizukuInstalled': installed,
        'shizukuAlive': alive,
        'shizukuPerm': shizukuPerm,
        'admin': admin,
        'accessibility': accessibility,
        'overlay': overlay,
        'allFiles': allFiles,
        'notification': notif,
      };
      _shizukuManager = manager;
      _dhizuku = dhizuku;
      _loading = false;
    });
  }

  bool _get(String k) => _status[k] == true;

  bool _d(String k) => _dhizuku[k] == true;

  Future<void> _requestDhizuku() async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await nativeBridge.dhizukuRequestPermission();
    if (!mounted) return;
    setState(() => _busy = false);
    toolToast(context, ok ? 'Dhizuku 已授权' : 'Dhizuku 未授权（已取消或超时）');
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final manager = _shizukuManager;
    final shizukuInstalled = _get('shizukuInstalled');
    final shizukuOk = _get('shizukuAlive') && _get('shizukuPerm');
    final dhInstalled = _d('installed');
    final dhGranted = _d('permissionGranted');
    return ToolScaffold(
      title: '权限状态总览',
      actions: [IconButton(tooltip: '刷新', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _refresh)],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Text(
                    '支持 Root、Shizuku 及其兼容分支 Stellar、Dhizuku（设备所有者）。从系统设置或其它管理器返回会自动刷新。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                _row(
                  context,
                  title: 'Root（su）',
                  ok: _get('root'),
                  subtitle: _get('root') ? 'su 可用' : '未获取 root，或尚未授权',
                  actions: [
                    if (!_get('root'))
                      (
                        '申请 root',
                        () async {
                          await nativeBridge.grantRoot();
                          if (mounted) _refresh();
                        }
                      ),
                  ],
                ),
                _row(
                  context,
                  title: 'Shizuku / Stellar',
                  ok: shizukuOk,
                  subtitle: !shizukuInstalled
                      ? '未安装 Shizuku 或 Stellar'
                      : _get('shizukuAlive')
                          ? '$manager 已连接${_get('shizukuPerm') ? '并已授权' : '，但未授权'}'
                          : '已安装 $manager，服务未运行（需在 $manager 中启动服务）',
                  actions: [
                    if (shizukuInstalled && !_get('shizukuPerm'))
                      (
                        '请求授权',
                        () async {
                          await nativeBridge.shizukuRequestPermission();
                          if (mounted) _refresh();
                        }
                      ),
                    if (shizukuInstalled && manager.isNotEmpty)
                      (
                        '打开 $manager',
                        () async {
                          await nativeBridge.openApp(
                            manager == 'Stellar' ? 'roro.stellar.manager' : 'moe.shizuku.privileged.api',
                          );
                        }
                      ),
                  ],
                ),
                _row(
                  context,
                  title: 'Dhizuku（设备所有者）',
                  ok: dhGranted,
                  subtitle: !dhInstalled
                      ? '未安装 Dhizuku'
                      : !_d('initialized')
                          ? '已安装 Dhizuku，但尚未连接（需先在 Dhizuku 中完成设备所有者激活）'
                          : dhGranted
                              ? '已授权（设备所有者权限可用）'
                              : '已连接，等待授权',
                  actions: [
                    if (dhInstalled && _d('initialized') && !dhGranted)
                      ('请求授权', _requestDhizuku),
                    if (dhInstalled && !_d('initialized'))
                      (
                        '打开 Dhizuku',
                        () async {
                          await nativeBridge.openApp('com.rosan.dhizuku');
                        }
                      ),
                  ],
                ),
                _row(
                  context,
                  title: '设备管理员',
                  ok: _get('admin'),
                  subtitle: _get('admin') ? '已激活（可锁屏 / 清除数据）' : '未激活',
                  actions: [
                    (
                      _get('admin') ? '移除' : '激活',
                      () async {
                        if (_get('admin')) {
                          await nativeBridge.removeDeviceAdmin();
                        } else {
                          await nativeBridge.requestDeviceAdmin();
                        }
                        if (mounted) _refresh();
                      }
                    ),
                  ],
                ),
                _row(
                  context,
                  title: '无障碍服务',
                  ok: _get('accessibility'),
                  subtitle: _get('accessibility') ? '已开启' : '未开启（音量键切歌等需要）',
                  actions: [
                    if (!_get('accessibility'))
                      ('去开启', () => nativeBridge.openAccessibilitySettings()),
                  ],
                ),
                _row(
                  context,
                  title: '悬浮窗',
                  ok: _get('overlay'),
                  subtitle: _get('overlay') ? '已允许显示在其他应用上层' : '未授权（屏幕滤镜等需要）',
                  actions: [
                    if (!_get('overlay'))
                      ('去授权', () => nativeBridge.requestOverlayPermission()),
                  ],
                ),
                _row(
                  context,
                  title: '所有文件访问',
                  ok: _get('allFiles'),
                  subtitle: _get('allFiles') ? '已授权' : '未授权（文件管理器需要）',
                  actions: [
                    if (!_get('allFiles'))
                      ('去授权', () => nativeBridge.requestAllFilesAccess()),
                  ],
                ),
                _row(
                  context,
                  title: '通知',
                  ok: _get('notification'),
                  subtitle: _get('notification') ? '已开启通知' : '未开启（前台服务通知可能不可见）',
                  actions: const [],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(
                    children: [
                      Icon(Icons.shield_outlined, size: 16, color: cs.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '以上状态通过系统 API 实时读取，不会修改系统设置。Shizuku 与 Stellar 共用同一 Shizuku 兼容 API 通道。',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _row(
    BuildContext context, {
    required String title,
    required bool ok,
    required String subtitle,
    required List<(String, VoidCallback)> actions,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(
          children: [
            Icon(ok ? Icons.check_circle : Icons.radio_button_unchecked, color: ok ? cs.primary : cs.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
            for (final (label, onTap) in actions)
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: TextButton(
                  onPressed: _busy ? null : onTap,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(label, style: const TextStyle(fontSize: 12)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
