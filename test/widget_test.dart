import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:luo_zhuoli/main.dart';

/// 测试环境没有原生实现：屏蔽平台通道调用，避免 MissingPluginException。
void _setupMockChannel(WidgetTester tester) {
  const channel = MethodChannel('luo_zhuoli/native');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    channel,
    (call) async {
      switch (call.method) {
        case 'runShell':
          return {'stdout': '', 'stderr': '', 'exitCode': '0'};
        case 'readFile':
          return '';
        case 'getAppIcon':
          return null;
        case 'getDeviceInfo':
        case 'getInstalledApps':
        case 'listFiles':
        case 'listMagiskModules':
        case 'getAppPermissions':
        case 'getAppComponents':
        case 'getEnvCheck':
          return <String, Object>{};
        default:
          return false;
      }
    },
  );
}

Future<void> _disposeTree(WidgetTester tester) async {
  // 销毁树：取消首页「系统脉搏」的周期计时器，避免测试结束时有挂起计时器。
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('应用能正常启动并显示底部导航', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _setupMockChannel(tester);

    await tester.pumpWidget(const LuoZhuoliApp());
    // 用固定 pump 而非 pumpAndSettle：首页有持续的加载/计时器动画，不会 settle。
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // 底部导航 5 个入口存在（'概览' 同时出现在 AppBar 标题，故用 findsWidgets）
    expect(find.text('概览'), findsWidgets);
    expect(find.text('应用'), findsOneWidget);
    expect(find.text('终端'), findsOneWidget);
    expect(find.text('设备'), findsOneWidget);
    expect(find.text('工具'), findsOneWidget);

    await _disposeTree(tester);
  });

  testWidgets('切换到应用页与终端页不报错', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _setupMockChannel(tester);

    await tester.pumpWidget(const LuoZhuoliApp());
    await tester.pump(const Duration(milliseconds: 200));

    // 切到应用页
    await tester.tap(find.text('应用'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('应用管理'), findsWidgets);

    // 切到终端页
    await tester.tap(find.text('终端'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('终端'), findsWidgets);

    await _disposeTree(tester);
  });
}
