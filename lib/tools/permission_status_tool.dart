import 'dart:async';

import 'package:flutter/material.dart';

import '../service_locator.dart';
import 'widgets.dart';

/// 系统权限状态总览：root / Shizuku / 设备管理员 / 无障碍 / 悬浮窗 / 所有文件访问 / 通知。
class PermissionStatusToolPage extends StatefulWidget {
  const PermissionStatusToolPage({super.key});

  @override
  State<PermissionStatusToolPage> createState() => _PermissionStatusToolPageState();
}

class _PermissionStatusToolPageState extends State<PermissionStatusToolPage> with WidgetsBindingObserver {
  bool _loading = true;
  Map<String, bool> _status = {};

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
    // 从系统设置页返回时刷新权限状态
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
      _loading = false;
    });
  }

  bool _get(String k) => _status[k] == true;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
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
                  child: Text('各项系统权限 / 提权通道的当前状态。从系统设置返回会自动刷新。', style: Theme.of(context).textTheme.bodySmall),
                ),
                _row(
                  context,
                  title: 'Root（su）',
                  ok: _get('root'),
                  subtitle: _get('root') ? 'su 可用' : '未获取 root，或尚未授权',
                  actionLabel: _get('root') ? null : '申请 root',
                  onAction: () async {
                    await nativeBridge.grantRoot();
                    if (mounted) _refresh();
                  },
                ),
                _row(
                  context,
                  title: 'Shizuku',
                  ok: _get('shizukuAlive') && _get('shizukuPerm'),
                  subtitle: !_get('shizukuInstalled')
                      ? '未安装 Shizuku'
                      : _get('shizukuAlive')
                          ? (_get('shizukuPerm') ? '已连接并已授权' : 'binder 就绪，但未授权')
                          : '已安装 Shizuku，但服务未运行',
                  actionLabel: _get('shizukuInstalled') && !_get('shizukuPerm') ? '请求授权' : null,
                  onAction: () async {
                    await nativeBridge.shizukuRequestPermission();
                    if (mounted) _refresh();
                  },
                ),
                _row(
                  context,
                  title: '设备管理员',
                  ok: _get('admin'),
                  subtitle: _get('admin') ? '已激活（可锁屏 / 清除数据）' : '未激活',
                  actionLabel: _get('admin') ? '移除' : '激活',
                  onAction: () async {
                    if (_get('admin')) {
                      await nativeBridge.removeDeviceAdmin();
                    } else {
                      await nativeBridge.requestDeviceAdmin();
                    }
                    if (mounted) _refresh();
                  },
                ),
                _row(
                  context,
                  title: '无障碍服务',
                  ok: _get('accessibility'),
                  subtitle: _get('accessibility') ? '已开启' : '未开启（部分自动化功能依赖它）',
                  actionLabel: _get('accessibility') ? null : '去开启',
                  onAction: () => nativeBridge.openAccessibilitySettings(),
                ),
                _row(
                  context,
                  title: '悬浮窗',
                  ok: _get('overlay'),
                  subtitle: _get('overlay') ? '已允许显示在其他应用上层' : '未授权（屏幕滤镜等需要）',
                  actionLabel: _get('overlay') ? null : '去授权',
                  onAction: () => nativeBridge.requestOverlayPermission(),
                ),
                _row(
                  context,
                  title: '所有文件访问',
                  ok: _get('allFiles'),
                  subtitle: _get('allFiles') ? '已授权' : '未授权（文件管理器需要）',
                  actionLabel: _get('allFiles') ? null : '去授权',
                  onAction: () => nativeBridge.requestAllFilesAccess(),
                ),
                _row(
                  context,
                  title: '通知',
                  ok: _get('notification'),
                  subtitle: _get('notification') ? '已开启通知' : '未开启（前台服务通知可能不可见）',
                  actionLabel: null,
                  onAction: null,
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Text('提示：Shizuku 需要先在 Shizuku 应用中启动服务；本应用「Shizuku」设置页可调整自定义 API 策略。'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: Row(
                    children: [
                      Icon(Icons.shield_outlined, size: 16, color: cs.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('以上状态通过系统 API 实时读取，不会修改系统设置。', style: Theme.of(context).textTheme.bodySmall),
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
    String? actionLabel,
    Future<void> Function()? onAction,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: ListTile(
        leading: Icon(ok ? Icons.check_circle : Icons.radio_button_unchecked, color: ok ? cs.primary : cs.onSurfaceVariant),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: actionLabel == null
            ? Icon(ok ? Icons.verified : Icons.error_outline, color: ok ? cs.primary : cs.onSurfaceVariant)
            : TextButton(
                onPressed: onAction == null ? null : () => onAction(),
                child: Text(actionLabel),
              ),
      ),
    );
  }
}
