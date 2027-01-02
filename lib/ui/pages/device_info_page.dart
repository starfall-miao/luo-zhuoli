import 'package:flutter/material.dart';

import '../../service_locator.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_ui.dart';

/// 设备信息页：FlClash 风格仪表盘——顶部设备卡 + 统计磁贴 + 分组详情。
class DeviceInfoPage extends StatefulWidget {
  const DeviceInfoPage({super.key});

  @override
  State<DeviceInfoPage> createState() => _DeviceInfoPageState();
}

class _DeviceInfoPageState extends State<DeviceInfoPage> {
  Map<String, String> _info = {};
  bool _loading = true;

  static const _labels = <String, String>{
    'brand': '品牌',
    'model': '型号',
    'device': '设备代号',
    'manufacturer': '厂商',
    'product': '产品',
    'board': '主板',
    'hardware': '硬件平台',
    'androidVersion': 'Android 版本',
    'sdkInt': 'SDK 级别',
    'buildId': 'Build ID',
    'display': '版本显示',
    'securityPatch': '安全补丁',
    'bootloader': 'Bootloader',
    'tags': '构建标签',
    'type': '构建类型',
    'locale': '语言区域',
    'timezone': '时区',
    'kernel': '内核版本',
    'abi': '主 ABI',
    'abiList': 'ABI 列表',
    'uptime': '开机时长',
    'bootCount': '启动次数',
    'batteryLevel': '电量',
    'batteryTechnology': '电池技术',
    'isCharging': '充电中',
    'batteryStatus': '充电状态',
    'batteryHealth': '电池健康',
    'batteryVoltage': '电压（mV）',
    'batteryTemperature': '温度（0.1℃）',
    'totalRam': '总内存',
    'availableRam': '可用内存',
    'lowMemory': '低内存状态',
    'totalStorage': '总存储',
    'availableStorage': '可用存储',
    'screenResolution': '屏幕分辨率',
    'density': '密度',
    'fingerprint': '设备指纹',
    'rootMethod': 'Root 方式',
  };

  static const _groups = <(String, List<String>)>[
    ('系统', [
      'androidVersion', 'sdkInt', 'buildId', 'display', 'securityPatch',
      'bootloader', 'tags', 'type', 'locale', 'timezone',
    ]),
    ('硬件', ['brand', 'model', 'device', 'manufacturer', 'product', 'board', 'hardware']),
    ('内核与运行', ['kernel', 'abi', 'abiList', 'uptime', 'bootCount']),
    ('电池', [
      'batteryLevel', 'batteryStatus', 'isCharging', 'batteryHealth',
      'batteryTechnology', 'batteryVoltage', 'batteryTemperature',
    ]),
    ('内存与存储', ['totalRam', 'availableRam', 'lowMemory', 'totalStorage', 'availableStorage']),
    ('其他', ['screenResolution', 'density', 'fingerprint', 'rootMethod']),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final info = await nativeBridge.getDeviceInfo();
    if (!mounted) return;
    setState(() {
      _info = info;
      _loading = false;
    });
  }

  String _v(String key) => _info[key] ?? '';

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final cs = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 6, bottom: 24),
        children: [
          _buildHero(context),
          _buildStats(context),
          for (final (title, keys) in _groups)
            if (keys.any((k) => _v(k).isNotEmpty)) ...[
              AppSectionTitle(title),
              AppCard(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  children: [
                    for (final k in keys)
                      if (_v(k).isNotEmpty)
                        _InfoLine(
                          label: _labels[k] ?? k,
                          value: _v(k),
                          valueColor: k == 'rootMethod' ? cs.primary : null,
                        ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }

  Widget _buildHero(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brand = _v('brand');
    final model = _v('model');
    final android = _v('androidVersion');
    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      radius: 26,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.alphaBlend(cs.primary.withValues(alpha: cs.brightness == Brightness.dark ? 0.26 : 0.18), AppSurface.card(cs)),
          AppSurface.card(cs),
        ],
      ),
      border: BorderSide(color: cs.primary.withValues(alpha: 0.2)),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(Icons.phone_android_rounded, color: cs.primary, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$brand $model'.trim().isEmpty ? '未知设备' : '$brand $model'.trim(),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (android.isNotEmpty) 'Android $android',
                    if (_v('sdkInt').isNotEmpty) 'SDK ${_v('sdkInt')}',
                    if (_v('abi').isNotEmpty) _v('abi'),
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStats(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final battery = int.tryParse(_v('batteryLevel'));
    final tiles = <(String, String, IconData, Color)>[
      ('电量', battery == null ? '—' : '$battery%', Icons.battery_charging_full_rounded, AppColors.ok(cs)),
      ('内存', _v('totalRam').isEmpty ? '—' : _v('totalRam'), Icons.memory_rounded, cs.primary),
      ('存储', _v('totalStorage').isEmpty ? '—' : _v('totalStorage'), Icons.sd_storage_rounded, AppColors.warn(cs)),
      ('屏幕', _v('screenResolution').isEmpty ? '—' : _v('screenResolution'), Icons.aspect_ratio_rounded, cs.primary),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 2.35,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: [
        for (final (label, value, icon, color) in tiles)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: AppShape.card(cs, radius: 18),
            child: Row(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                color: valueColor,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
