import 'package:flutter/material.dart';

import 'models/models.dart';
import 'services/native_bridge.dart';
import 'services/privilege_engine.dart';

/// 全局服务定位：避免各页面与 main.dart 形成循环导入。
final nativeBridge = NativeBridge();
final privilegeEngine = PrivilegeEngine(nativeBridge);

/// 全局默认权限通道（由设置页 / 终端页修改）。
PrivilegeMode gPreferredMode = PrivilegeMode.root;

/// 全局外观状态：主题模式、皮肤 ID、自定义主色（null=用皮肤色）、字体缩放。
final ValueNotifier<ThemeMode> gThemeMode = ValueNotifier(ThemeMode.system);
final ValueNotifier<String> gSkinId = ValueNotifier('luo');
final ValueNotifier<int?> gCustomSeed = ValueNotifier<int?>(null);
final ValueNotifier<double> gTextScale = ValueNotifier<double>(1.0);
