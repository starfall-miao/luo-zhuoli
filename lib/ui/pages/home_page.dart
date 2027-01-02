import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/models.dart';
import '../../service_locator.dart';
import '../../theme/app_theme.dart';
import '../../tools/tool_registry.dart';
import '../widgets/app_ui.dart';
import 'widgets/perm_card.dart';

/// 概览页（仪表盘）：FlClash 风格主状态卡 + 系统脉搏 + 权限状态 + 快捷操作。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _favKey = 'luo_tool_favorites';

  bool _loading = true;
  Map<String, String> _device = {};
  List<ToolEntry> _favorites = [];
  Timer? _pulseTimer;

  double _memPct = 0;
  double _load1 = 0;
  final List<double> _memHistory = [];
  bool _pulseReady = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _loadDevice();
    _loadFavorites();
    _readPulse();
    _pulseTimer = Timer.periodic(const Duration(seconds: 3), (_) => _readPulse());
  }

  @override
  void dispose() {
    _pulseTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    await privilegeEngine.refresh();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadDevice() async {
    final info = await nativeBridge.getDeviceInfo();
    if (mounted) setState(() => _device = info.map((k, v) => MapEntry(k.toString(), v.toString())));
  }

  Future<void> _loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_favKey);
      if (raw == null || raw.isEmpty) return;
      final names = (jsonDecode(raw) as List<Object?>).map((e) => e.toString()).toSet();
      final list = <ToolEntry>[];
      for (final c in toolCategories) {
        for (final t in c.tools) {
          if (names.contains(t.name)) list.add(t);
        }
      }
      if (mounted) setState(() => _favorites = list);
    } catch (_) {
      // 忽略损坏的收藏数据
    }
  }

  int? _extractKb(String raw, String key) {
    for (final line in raw.split('\n')) {
      if (line.startsWith('$key:')) {
        final m = RegExp(r'(\d+)').firstMatch(line.substring(key.length + 1));
        if (m != null) return int.tryParse(m.group(1)!);
      }
    }
    return null;
  }

  Future<void> _readPulse() async {
    try {
      final mem = await nativeBridge.readFile('/proc/meminfo');
      final load = await nativeBridge.readFile('/proc/loadavg');
      final total = _extractKb(mem, 'MemTotal');
      final avail = _extractKb(mem, 'MemAvailable');
      final l = double.tryParse(load.trim().split(RegExp(r'\s+')).firstOrNull ?? '') ?? 0;
      if (total != null && total > 0 && avail != null) {
        final pct = ((total - avail) / total * 100).clamp(0.0, 100.0);
        if (!mounted) return;
        setState(() {
          _memPct = pct;
          _load1 = l;
          _pulseReady = true;
          _memHistory.add(pct);
          if (_memHistory.length > 28) _memHistory.removeAt(0);
        });
      }
    } catch (_) {
      // 忽略读取失败（部分设备权限受限）
    }
  }

  /// 在异步操作后安全弹出提示：先捕获 messenger，再检查 mounted。
  void _toast(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  bool get _anyPrivilege => privilegeEngine.status.rootAvailable || privilegeEngine.status.shizukuGranted;

  String _modeLabel(PrivilegeMode m) {
    switch (m) {
      case PrivilegeMode.root:
        return 'Root';
      case PrivilegeMode.shizuku:
        return 'Shizuku';
      case PrivilegeMode.shell:
        return 'Shell';
    }
  }

  void _openTool(ToolEntry t) {
    Navigator.of(context).push(MaterialPageRoute(builder: t.builder));
  }

  @override
  Widget build(BuildContext context) {
    final s = privilegeEngine.status;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 4, bottom: 24),
        children: [
          _buildHero(context, s),
          _buildPulse(context),
          if (_loading) const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: LinearProgressIndicator(minHeight: 2)),
          const AppSectionTitle('权限状态'),
          PermCard(
            title: 'Root (su)',
            subtitle: s.rootAvailable ? '已获取 root 权限' : '未检测到 root / 未授权',
            granted: s.rootAvailable,
            icon: Icons.shield_outlined,
            actionLabel: s.rootAvailable ? '测试' : '授权',
            onAction: () async {
              if (!s.rootAvailable) {
                await privilegeEngine.requestRoot();
              } else {
                final r = await privilegeEngine.exec('id');
                _toast(r.stdout.trim().isEmpty ? r.stderr : r.stdout.trim());
              }
              _refresh();
            },
          ),
          PermCard(
            title: 'Shizuku',
            subtitle: !s.shizukuInstalled
                ? '未安装 / 未运行'
                : (!s.shizukuBinderAlive
                    ? 'Binder 未连接'
                    : (s.shizukuGranted ? '已授权（自定义 API）' : '已连接，等待授权')),
            granted: s.shizukuGranted,
            icon: Icons.api_outlined,
            actionLabel: s.shizukuGranted ? '测试' : '授权',
            onAction: () async {
              if (!s.shizukuGranted) {
                await privilegeEngine.requestShizuku();
              } else {
                final r = await privilegeEngine.exec('id', mode: PrivilegeMode.shizuku);
                _toast(r.stdout.trim().isEmpty ? r.stderr : r.stdout.trim());
              }
              _refresh();
            },
          ),
          PermCard(
            title: '设备管理员',
            subtitle: s.adminActive ? '已激活' : '未激活',
            granted: s.adminActive,
            icon: Icons.admin_panel_settings_outlined,
            actionLabel: s.adminActive ? '状态' : '激活',
            onAction: () async {
              if (!s.adminActive) {
                await privilegeEngine.requestAdmin();
              }
              _refresh();
            },
          ),
          PermCard(
            title: '悬浮窗权限',
            subtitle: s.overlayGranted ? '已授予' : '未授予',
            granted: s.overlayGranted,
            icon: Icons.picture_in_picture_alt_outlined,
            actionLabel: s.overlayGranted ? null : '授予',
            onAction: s.overlayGranted
                ? null
                : () async {
                    await privilegeEngine.requestOverlayPermission();
                    _refresh();
                  },
          ),
          PermCard(
            title: '无障碍服务',
            subtitle: s.accessibilityEnabled ? '已启用' : '未启用',
            granted: s.accessibilityEnabled,
            icon: Icons.accessibility_new_outlined,
            actionLabel: s.accessibilityEnabled ? null : '开启',
            onAction: s.accessibilityEnabled
                ? null
                : () async {
                    await privilegeEngine.openAccessibilitySettings();
                  },
          ),
          const AppSectionTitle('快捷操作'),
          _buildQuickActions(context),
          if (_favorites.isNotEmpty) ...[
            AppSectionTitle(
              '常用工具',
              trailing: TextButton(
                onPressed: () => _toast('在「工具箱」长按任意工具可收藏或取消'),
                child: const Text('如何收藏'),
              ),
            ),
            SizedBox(
              height: 88,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _favorites.length > 8 ? 8 : _favorites.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final t = _favorites[i];
                  return _FavoriteTile(entry: t, onTap: () => _openTool(t));
                },
              ),
            ),
          ],
          if (_device.isNotEmpty) ...[
            const AppSectionTitle('设备概览'),
            _buildDeviceCard(context),
          ],
        ],
      ),
    );
  }

  Widget _buildHero(BuildContext context, PermissionStatus s) {
    final cs = Theme.of(context).colorScheme;
    final okColor = AppColors.ok(cs);
    final count = [
      s.rootAvailable,
      s.shizukuGranted,
      s.adminActive,
      s.overlayGranted,
      s.accessibilityEnabled,
    ].where((e) => e).length;
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.alphaBlend(cs.primary.withValues(alpha: cs.brightness == Brightness.dark ? 0.28 : 0.20), AppSurface.card(cs)),
        AppSurface.card(cs),
      ],
    );
    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      radius: 26,
      gradient: gradient,
      border: BorderSide(color: cs.primary.withValues(alpha: 0.22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('当前执行通道', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      _modeLabel(privilegeEngine.preferredMode),
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 30, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    StatusPill(
                      label: _anyPrivilege ? '已就绪 · $count/5 权限可用' : '仅 Shell 通道 · $count/5 权限可用',
                      color: _anyPrivilege ? okColor : AppColors.warn(cs),
                      dense: true,
                    ),
                  ],
                ),
              ),
              _HeroActionButton(loading: _loading, onTap: _refresh),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _HeroMetric(label: 'Root', icon: Icons.shield_outlined, ok: s.rootAvailable),
              _HeroMetric(label: 'Shizuku', icon: Icons.api_outlined, ok: s.shizukuGranted),
              _HeroMetric(label: '管理员', icon: Icons.admin_panel_settings_outlined, ok: s.adminActive),
              _HeroMetric(label: '悬浮窗', icon: Icons.picture_in_picture_alt_outlined, ok: s.overlayGranted),
              _HeroMetric(label: '无障碍', icon: Icons.accessibility_new_outlined, ok: s.accessibilityEnabled),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPulse(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('系统脉搏', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      _pulseReady ? '${_memPct.round()}%' : '—',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 26, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      _pulseReady ? '内存占用 · 负载 ${_load1.toStringAsFixed(2)}' : '正在读取系统状态…',
                      style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 126,
                height: 46,
                child: CustomPaint(
                  painter: _SparklinePainter(_memHistory, cs.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _pulseReady ? (_memPct / 100).clamp(0.0, 1.0) : 0,
              minHeight: 6,
              backgroundColor: cs.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final actions = <(String, IconData, VoidCallback)>[
      ('重启', Icons.restart_alt, () => _run('reboot')),
      ('软重启', Icons.refresh, () => _run('setprop ctl.restart zygote')),
      ('锁屏', Icons.lock_outline, () async {
        final ok = await privilegeEngine.exec('input keyevent 26');
        _toast(ok.isSuccess ? '已发送锁屏指令' : '失败：${ok.stderr}');
      }),
      ('截图', Icons.screenshot_outlined, () => _run('screencap -p /sdcard/luo_screen.png')),
      ('SELinux', Icons.gpp_good_outlined, () => _run('getenforce')),
      ('内存信息', Icons.memory_outlined, () => _run('cat /proc/meminfo | head -3')),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.18,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: actions
          .map((a) => _QuickAction(label: a.$1, icon: a.$2, onTap: a.$3))
          .toList(),
    );
  }

  Widget _buildDeviceCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brand = _device['brand'] ?? '';
    final model = _device['model'] ?? '';
    final android = _device['androidVersion'] ?? '';
    final battery = _device['batteryLevel'] ?? '';
    final ram = _device['totalRam'] ?? '';
    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(Icons.phone_android_rounded, color: cs.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$brand $model'.trim().isEmpty ? '未知设备' : '$brand $model'.trim(),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    if (android.isNotEmpty) 'Android $android',
                    if (battery.isNotEmpty) '电量 $battery%',
                    if (ram.isNotEmpty) '内存 $ram',
                  ].join(' · '),
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _run(String cmd) async {
    final r = await privilegeEngine.exec(cmd);
    _toast(r.isSuccess ? '已执行：$cmd' : '失败：${r.stderr.trim()}');
  }
}

class _HeroActionButton extends StatelessWidget {
  const _HeroActionButton({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: '刷新权限状态',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: loading ? null : onTap,
          child: Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cs.primary.withValues(alpha: 0.16),
              border: Border.all(color: cs.primary.withValues(alpha: 0.55), width: 2),
              boxShadow: [
                BoxShadow(color: cs.primary.withValues(alpha: 0.25), blurRadius: 18, spreadRadius: 1),
              ],
            ),
            child: loading
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Icon(Icons.refresh_rounded, size: 30, color: cs.primary),
          ),
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.label, required this.icon, required this.ok});

  final String label;
  final IconData icon;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = ok ? AppColors.ok(cs) : cs.onSurfaceVariant.withValues(alpha: 0.65);
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: ok ? cs.onSurface : cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: AppShape.card(cs, radius: 18),
        child: InkWell(
          customBorder: AppShape.all(18),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: cs.primary, size: 20),
              ),
              const SizedBox(height: 7),
              Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FavoriteTile extends StatelessWidget {
  const _FavoriteTile({required this.entry, required this.onTap});

  final ToolEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: 78,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: AppShape.card(cs, radius: 18),
          child: InkWell(
            customBorder: AppShape.all(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(entry.icon, color: cs.primary, size: 22),
                  const SizedBox(height: 6),
                  Text(
                    entry.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    var minV = values.reduce(math.min);
    var maxV = values.reduce(math.max);
    if (maxV - minV < 1e-6) {
      maxV += 1;
      minV -= 1;
    }
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height * (1 - (values[i] - minV) / (maxV - minV));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0.0)],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fillPath, fill);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) => true;
}
