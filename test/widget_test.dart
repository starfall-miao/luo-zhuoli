import 'package:flutter_test/flutter_test.dart';

import 'package:luo_zhuoli/main.dart';

void main() {
  testWidgets('应用能正常启动并显示标题', (WidgetTester tester) async {
    await tester.pumpWidget(const LuoZhuoliApp());
    await tester.pumpAndSettle();

    // 底部导航 5 个入口存在
    expect(find.text('概览'), findsOneWidget);
    expect(find.text('应用'), findsOneWidget);
    expect(find.text('终端'), findsOneWidget);
    expect(find.text('设备'), findsOneWidget);
    expect(find.text('工具'), findsOneWidget);
  });
}
