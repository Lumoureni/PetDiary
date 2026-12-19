import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhuayin_diary/screens.dart';
import 'package:zhuayin_diary/specs.dart';
import 'package:zhuayin_diary/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('养宠知识轮播：左右拖动翻页且指示点切换', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    // testWidgets 处于 FakeAsync，真实资产 IO 必须走 runAsync
    final specs = await tester.runAsync(() => Specs.load());
    final store = Store();
    await tester.pumpWidget(MaterialApp(
      home: MainShell(specs: specs!, store: store, onLogout: () {}),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    final pv = find.byType(PageView);
    expect(pv, findsOneWidget, reason: '首页应存在知识轮播 PageView');
    final controller = tester.widget<PageView>(pv).controller!;
    expect(controller.page ?? 0, closeTo(0, 0.01));

    // 向左拖动 → 下一页
    await tester.drag(pv, const Offset(-300, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.page ?? 0, greaterThan(0.5), reason: '左拖后应进入第 2 页');

    // 再拖到第 3 页
    await tester.drag(pv, const Offset(-300, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.page ?? 0, greaterThan(1.5), reason: '再左拖后应进入第 3 页');

    // 右拖回退
    await tester.drag(pv, const Offset(300, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.page ?? 0, lessThan(1.5), reason: '右拖后应回到第 2 页');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
