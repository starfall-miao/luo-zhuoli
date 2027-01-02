import 'package:flutter/material.dart';

import 'accessibility_overlay_tool.dart';
import 'android_id_tool.dart';
import 'app_guard_tool.dart';
import 'app_manage_tools.dart';
import 'app_permission_tool.dart';
import 'boot_animation_tool.dart';
import 'battery_manage_tool.dart';
import 'codec_tools.dart';
import 'color_tools.dart';
import 'convert_tools.dart';
import 'device_tools.dart';
import 'env_check_tool.dart';
import 'file_tools.dart';
import 'generator_tools.dart';
import 'magisk_tools.dart';
import 'module_batch_tool.dart';
import 'module_flash_tool.dart';
import 'network_tools.dart';
import 'permission_status_tool.dart';
import 'qrcode_tool.dart';
import 'scene_tools.dart';
import 'scheduled_backup_tool.dart';
import 'screen_filter_tool.dart';
import 'text_tools.dart';
import 'webdav_backup_tool.dart';
import 'user_manage_tool.dart';
import 'volume_key_tool.dart';
import 'virtual_memory_tool.dart';

/// 工具注册表：所有工具的元数据 + 分类，工具箱主页据此渲染与搜索。

class ToolEntry {
  const ToolEntry(this.name, this.subtitle, this.icon, this.builder);

  final String name;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder builder;
}

class ToolCategory {
  const ToolCategory(this.id, this.name, this.icon, this.tools);

  final String id;
  final String name;
  final IconData icon;
  final List<ToolEntry> tools;
}

final toolCategories = <ToolCategory>[
  ToolCategory(
    'common',
    '常用工具',
    Icons.flashlight_on_outlined,
    [
      ToolEntry('手电筒', '闪光灯常亮开关', Icons.flashlight_on_outlined, (_) => const FlashlightToolPage()),
      ToolEntry('屏幕检测', '坏点/漏光/均匀性纯色测试', Icons.fullscreen_outlined, (_) => const ScreenTestToolPage()),
      ToolEntry('振动测试', '强度与时长可调', Icons.vibration_outlined, (_) => const VibrateToolPage()),
      ToolEntry('网速测试', '下载速率测量', Icons.speed_outlined, (_) => const SpeedTestToolPage()),
      ToolEntry('屏幕滤镜', '护眼叠加层，颜色/透明度可调', Icons.color_lens_outlined, (_) => const ScreenFilterToolPage()),
    ],
  ),
  ToolCategory(
    'measure',
    '测量校准',
    Icons.straighten_outlined,
    [
      ToolEntry('直尺', '按屏幕物理尺寸刻度', Icons.straighten_outlined, (_) => const RulerToolPage()),
      ToolEntry('水平仪', '气泡式，俯仰/横滚读数', Icons.crop_square_outlined, (_) => const LevelToolPage()),
      ToolEntry('指南针', '方位角 + 16 向朝向', Icons.explore_outlined, (_) => const CompassToolPage()),
    ],
  ),
  ToolCategory(
    'codec',
    '编码转换',
    Icons.code_outlined,
    [
      ToolEntry('Base64', '文本与 Base64 互转', Icons.swap_horiz_outlined, (_) => CodecToolPage(spec: base64Spec)),
      ToolEntry('URL 编解码', '百分号编码转换', Icons.link_outlined, (_) => CodecToolPage(spec: urlSpec)),
      ToolEntry('Hex 十六进制', '字节串互转', Icons.tag_outlined, (_) => CodecToolPage(spec: hexSpec)),
      ToolEntry('Unicode 转义', '\\uXXXX 互转', Icons.translate_outlined, (_) => CodecToolPage(spec: unicodeSpec)),
      ToolEntry('摩斯密码', '电码双向转换', Icons.graphic_eq_outlined, (_) => CodecToolPage(spec: morseSpec)),
      ToolEntry('ROT13', '字母位移变换', Icons.font_download_outlined, (_) => CodecToolPage(spec: rot13Spec)),
      ToolEntry('HTML 实体', '实体与数字实体互转', Icons.code_outlined, (_) => CodecToolPage(spec: htmlEntitySpec)),
      ToolEntry('哈希计算', 'MD5 / SHA 系列', Icons.fingerprint_outlined, (_) => const HashToolPage()),
      ToolEntry('进制转换', 'BIN/OCT/DEC/HEX 等', Icons.calculate_outlined, (_) => const BaseConvertToolPage()),
    ],
  ),
  ToolCategory(
    'text',
    '文本处理',
    Icons.text_fields_outlined,
    [
      ToolEntry('JSON 工具', '格式化 / 压缩 / 校验', Icons.data_object_outlined, (_) => const JsonToolPage()),
      ToolEntry('文本对比', '行级差异高亮', Icons.compare, (_) => const TextDiffToolPage()),
      ToolEntry('正则测试', '实时匹配与分组', Icons.rule_outlined, (_) => const RegexToolPage()),
      ToolEntry('字数统计', '字符/汉字/行/字节', Icons.format_list_numbered_outlined, (_) => const WordCountToolPage()),
      ToolEntry('文本批处理', '大小写/排序/去重/替换', Icons.playlist_add_check, (_) => const TextProcessToolPage()),
    ],
  ),
  ToolCategory(
    'convert',
    '换算转换',
    Icons.sync_alt_outlined,
    [
      ToolEntry('时间戳转换', '秒/毫秒 ↔ 日期时间', Icons.schedule_outlined, (_) => const TimestampToolPage()),
      ToolEntry('单位换算', '长度/重量/面积/体积/速度/数据/温度', Icons.square_foot_outlined, (_) => const UnitConvertToolPage()),
      ToolEntry('人民币大写', '金额转中文大写', Icons.currency_yen_outlined, (_) => const RmbUpperToolPage()),
    ],
  ),
  ToolCategory(
    'generate',
    '生成随机',
    Icons.casino_outlined,
    [
      ToolEntry('密码生成器', '字符集可控，熵值评估', Icons.password_outlined, (_) => const PasswordToolPage()),
      ToolEntry('UUID 生成器', '随机 UUID v4', Icons.tag_outlined, (_) => const UuidToolPage()),
      ToolEntry('随机数', '范围内批量生成', Icons.numbers_outlined, (_) => const RandomToolPage()),
      ToolEntry('掷骰子', '1-6 颗骰子动画', Icons.casino_outlined, (_) => const DiceToolPage()),
      ToolEntry('随机抽签', '名单抽奖', Icons.celebration_outlined, (_) => const LotteryToolPage()),
    ],
  ),
  ToolCategory(
    'image',
    '图像颜色',
    Icons.palette_outlined,
    [
      ToolEntry('二维码生成', '容错率/颜色可调，可存 PNG', Icons.qr_code_2_outlined, (_) => const QrGenerateToolPage()),
      ToolEntry('取色器', 'HSV 面板 + HEX/RGB', Icons.colorize_outlined, (_) => const ColorPickerToolPage()),
      ToolEntry('图片取色', '提取图片主色调', Icons.gradient_outlined, (_) => const ImageColorToolPage()),
    ],
  ),
  ToolCategory(
    'network',
    '网络工具',
    Icons.lan_outlined,
    [
      ToolEntry('Ping', '系统 ping，实时输出', Icons.network_check, (_) => const PingToolPage()),
      ToolEntry('端口扫描', '常用端口表 / 自定义', Icons.radar_outlined, (_) => const PortScanToolPage()),
      ToolEntry('局域网扫描', '网段设备发现', Icons.hub_outlined, (_) => const LanScanToolPage()),
      ToolEntry('IP 信息', '本机接口 + 公网 IP', Icons.my_location_outlined, (_) => const IpInfoToolPage()),
    ],
  ),
  ToolCategory(
    'device',
    '设备硬件',
    Icons.memory_outlined,
    [
      ToolEntry('传感器', '列表 + 实时数据曲线', Icons.sensors_outlined, (_) => const SensorListToolPage()),
      ToolEntry('电池信息', '电量/电压/温度/健康', Icons.battery_full_outlined, (_) => const BatteryToolPage()),
      ToolEntry('电池优化', 'Doze 白名单管理', Icons.battery_saver_outlined, (_) => const BatteryManageToolPage()),
      ToolEntry('虚拟内存', 'Swap/zram 与 swappiness', Icons.swap_vert_outlined, (_) => const VirtualMemoryToolPage()),
    ],
  ),
  ToolCategory(
    'appmanage',
    '应用管理',
    Icons.apps_outlined,
    [
      ToolEntry('冻结与停用', 'pm disable-user 冻结/解冻', Icons.ac_unit_outlined, (_) => const AppFreezeToolPage()),
      ToolEntry('隐藏应用', 'pm hide/unhide 隐藏', Icons.visibility_off_outlined, (_) => const AppHideToolPage()),
      ToolEntry('组件查看', 'Activity/Service/Receiver/Provider', Icons.widgets_outlined, (_) => const AppComponentsToolPage()),
      ToolEntry('权限管理', '查看并授予/撤销应用权限', Icons.verified_user_outlined, (_) => const AppPermissionToolPage()),
      ToolEntry('缓存清理', '仅清缓存，不动数据', Icons.cleaning_services_outlined, (_) => const AppCacheToolPage()),
      ToolEntry('应用备份', '数据备份/恢复（tar）', Icons.inventory_2_outlined, (_) => const AppBackupToolPage()),
      ToolEntry('应用守护', 'Doze 白名单/后台常驻', Icons.shield_rounded, (_) => const AppGuardToolPage()),
    ],
  ),
  ToolCategory(
    'files',
    '文件管理',
    Icons.folder_outlined,
    [
      ToolEntry('文件管理器', '浏览/复制/移动/删除', Icons.folder_open_outlined, (_) => const FileManagerPage()),
      ToolEntry('APK 提取', '导出已安装应用安装包', Icons.android_outlined, (_) => const ApkExtractPage()),
    ],
  ),
  ToolCategory(
    'system',
    '系统高级',
    Icons.admin_panel_settings_outlined,
    [
      ToolEntry('Magisk 模块', '查看/开关/移除模块', Icons.extension_outlined, (_) => const MagiskModulesPage()),
      ToolEntry('模块刷入', '模块 zip 刷入 + 风险扫描', Icons.system_update_alt, (_) => const ModuleFlashToolPage()),
      ToolEntry('模块批量管理', '多选启用/禁用/移除模块', Icons.checklist_outlined, (_) => const ModuleBatchToolPage()),
      ToolEntry('hosts 编辑器', '读写系统 hosts', Icons.dns_outlined, (_) => const HostsToolPage()),
      ToolEntry('build.prop', '查看/修改系统属性', Icons.settings_suggest_outlined, (_) => const BuildPropPage()),
      ToolEntry('SELinux', '状态查看/模式切换', Icons.gpp_good_outlined, (_) => const SelinuxPage()),
      ToolEntry('logcat 日志', '日志查看/过滤/清空', Icons.receipt_long_outlined, (_) => const LogcatPage()),
      ToolEntry('重启菜单', '重启/恢复/引导/软重启', Icons.restart_alt_outlined, (_) => const RebootPage()),
      ToolEntry('内存清理', '缓存释放/结束后台', Icons.cleaning_services_outlined, (_) => const MemCleanPage()),
      ToolEntry('环境检测', 'root/Magisk/Xposed/模拟器', Icons.travel_explore_outlined, (_) => const EnvCheckToolPage()),
      ToolEntry('权限状态总览', '各系统权限/提权通道状态', Icons.shield_outlined, (_) => const PermissionStatusToolPage()),
      ToolEntry('多用户管理', '查看/创建/切换/删除系统用户', Icons.group_outlined, (_) => const UserManageToolPage()),
      ToolEntry('开机动画', '帧图片打包为 bootanimation.zip', Icons.movie_outlined, (_) => const BootAnimationToolPage()),
      ToolEntry('无障碍与悬浮窗', '无障碍服务开关 / 按应用悬浮窗权限', Icons.accessibility_new_outlined, (_) => const AccessibilityOverlayToolPage()),
      ToolEntry('安卓 ID', '查看/修改 ANDROID_ID（root）', Icons.fingerprint_outlined, (_) => const AndroidIdToolPage()),
      ToolEntry('音量键切歌', '长按音量键切上一首/下一首', Icons.music_note_outlined, (_) => const VolumeKeyToolPage()),
    ],
  ),
  ToolCategory(
    'backup',
    '备份与同步',
    Icons.cloud_outlined,
    [
      ToolEntry('WebDAV 云备份', '设置快照上传/恢复', Icons.cloud_upload_outlined, (_) => const WebdavBackupToolPage()),
      ToolEntry('定时备份', '按间隔自动备份设置', Icons.schedule_outlined, (_) => const ScheduledBackupToolPage()),
    ],
  ),
  ToolCategory(
    'scene',
    '情景模式',
    Icons.auto_awesome_outlined,
    [
      ToolEntry('情景模式', '预置 + 自定义指令集', Icons.auto_awesome_outlined, (_) => const SceneToolPage()),
    ],
  ),
];

/// 在全部分类中搜索。
List<(ToolCategory, ToolEntry)> searchTools(String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return [];
  final out = <(ToolCategory, ToolEntry)>[];
  for (final c in toolCategories) {
    for (final t in c.tools) {
      if (t.name.toLowerCase().contains(q) || t.subtitle.toLowerCase().contains(q) || c.name.toLowerCase().contains(q)) {
        out.add((c, t));
      }
    }
  }
  return out;
}
