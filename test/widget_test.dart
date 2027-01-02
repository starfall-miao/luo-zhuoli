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
        case 'dhizukuStatus':
          return <String, Object>{};
        default:
          return false;
      }
    },
  );
}

Future<void> _disposeTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('应用能正常启动并显示底部导航', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _setupMockChannel(tester);

    await tester.pumpWidget(const LuoZhuoliApp());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // 底部导航 5 个入口（工具优先）
    expect(find.text('工具'), findsOneWidget);
    expect(find.text('应用'), findsOneWidget);
    expect(find.text('终端'), findsOneWidget);
    expect(find.text('设备'), findsOneWidget);
    expect(find.text('更多'), findsOneWidget);

    await _disposeTree(tester);
  });

  testWidgets('切换到应用页、终端页与更多页不报错', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _setupMockChannel(tester);

    await tester.pumpWidget(const LuoZhuoliApp());
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('应用'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('应用管理'), findsWidgets);

    await tester.tap(find.text('终端'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('终端'), findsWidgets);

    await tester.tap(find.text('更多'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('权限与提权'), findsOneWidget);

    await _disposeTree(tester);
  });
}
