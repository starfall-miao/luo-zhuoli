import 'package:flutter/material.dart';

import '../../service_locator.dart';

/// 设备管理员：激活 / 移除 / 立即锁屏 / 清除数据。
class DeviceAdminPage extends StatefulWidget {
  const DeviceAdminPage({super.key});

  @override
  State<DeviceAdminPage> createState() => _DeviceAdminPageState();
}

class _DeviceAdminPageState extends State<DeviceAdminPage> {
  bool? _active;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final active = await nativeBridge.isAdminActive();
    if (!mounted) return;
    setState(() => _active = active);
  }

  Future<void> _request() async {
    final ok = await nativeBridge.requestDeviceAdmin();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? '设备管理员已激活' : '未激活（已取消或系统不允许）')),
    );
    _refresh();
  }

  Future<void> _remove() async {
    final ok = await nativeBridge.removeDeviceAdmin();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? '已移除设备管理员' : '移除失败')),
    );
    _refresh();
  }

  Future<void> _lock() async {
    final ok = await nativeBridge.lockScreen();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? '已发送锁屏指令' : '锁屏失败（未激活设备管理员？）')),
    );
  }

  Future<void> _wipe() async {
    final cs = Theme.of(context).colorScheme;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清除全部数据？'),
        content: const Text('这将恢复出厂设置并清除设备上所有数据。此操作不可恢复！'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cs.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认清除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await nativeBridge.wipeDevice();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(done ? '已发送清除数据请求' : '清除失败（未激活设备管理员？）')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final active = _active;
    return Scaffold(
      appBar: AppBar(title: const Text('设备管理员')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Card(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    active == true ? Icons.verified_user : Icons.shield_outlined,
                    color: active == true ? cs.primary : cs.onSurfaceVariant,
                    size: 40,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          active == null ? '检测中…' : active ? '已激活设备管理员' : '未激活设备管理员',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '设备管理员（Device Admin）可执行立即锁屏、强制清除数据等系统级操作。',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (active != true)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: FilledButton.icon(
                onPressed: _request,
                icon: const Icon(Icons.admin_panel_settings_outlined),
                label: const Text('激活设备管理员'),
              ),
            )
          else ...[
            ListTile(
              leading: Icon(Icons.lock_outline, color: cs.primary),
              title: const Text('立即锁屏'),
              subtitle: const Text('立即锁定屏幕'),
              onTap: _lock,
            ),
            ListTile(
              leading: Icon(Icons.lock_reset, color: cs.primary),
              title: const Text('移除设备管理员'),
              subtitle: const Text('取消本应用的管理员权限'),
              onTap: _remove,
            ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: cs.error),
              title: Text('清除全部数据', style: TextStyle(color: cs.error)),
              subtitle: const Text('恢复出厂设置（危险操作，会弹出二次确认）'),
              onTap: _wipe,
            ),
          ],
        ],
      ),
    );
  }
}
