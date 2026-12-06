import 'models/models.dart';
import 'services/native_bridge.dart';
import 'services/privilege_engine.dart';

/// 全局服务定位：避免各页面与 main.dart 形成循环导入。
final nativeBridge = NativeBridge();
final privilegeEngine = PrivilegeEngine(nativeBridge);

/// 全局默认权限通道（由设置页 / 终端页修改）。
PrivilegeMode gPreferredMode = PrivilegeMode.root;
