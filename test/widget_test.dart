import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:luo_zhuoli/main.dart';

void main() {
  testWidgets('应用能正常启动并显示底部导航', (WidgetTester tester) async {
    // 测试环境没有原生插件实现，屏蔽平台通道调用，避免 MissingPluginException。
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('luo_zhuoli/native');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        switch (call.method) {
          case 'runShell':
            return {'stdout': '', 'stderr': '', 'exitCode': '0'};
          case 'getDeviceInfo':
          case 'getInstalledApps':
          case 'listFiles':
          case 'listMagiskModules':
          case 'getAppPermissions':
            return <String, Object>{};
          default:
            return false;
        }
      },
    );

    await tester.pumpWidget(const LuoZhuoliApp());
    // 用固定 pump 而非 pumpAndSettle：首页加载指示器有持续动画，不会 settle。
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // 底部导航 5 个入口存在（'概览' 同时出现在 AppBar 标题，故用 findsWidgets）
    expect(find.text('概览'), findsWidgets);
    expect(find.text('应用'), findsOneWidget);
    expect(find.text('终端'), findsOneWidget);
    expect(find.text('设备'), findsOneWidget);
    expect(find.text('工具'), findsOneWidget);
  });
}
