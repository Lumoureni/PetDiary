import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhuayin_diary/panels/p_settings.dart';
import 'package:zhuayin_diary/panels/panel_router.dart';
import 'package:zhuayin_diary/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> openPanel(
    WidgetTester tester,
    Store store,
    Future<void> Function(BuildContext, Store) show,
  ) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => show(context, store),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('P-11 智能提醒设置', () {
    testWidgets('修改各项保存后 Store 字段正确且持久化往返', (tester) async {
      final store = Store();
      await openPanel(tester, store, showReminderSettingsSheet);

      // 提醒开关
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      // 提醒时间 / 免打扰起止
      await tester.enterText(find.byType(TextField).at(0), '09:30');
      await tester.enterText(find.byType(TextField).at(1), '23:00');
      await tester.enterText(find.byType(TextField).at(2), '07:30');
      // 提前天数
      await tester.tap(find.text('7'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(store.remindEnabled, isFalse);
      expect(store.remindTime, '09:30');
      expect(store.remindAdvanceDays, 7);
      expect(store.dndStart, '23:00');
      expect(store.dndEnd, '07:30');
      // 面板已关闭
      expect(find.text('保存'), findsNothing);

      await store.save();
      final reloaded = Store();
      await reloaded.load();
      expect(reloaded.remindEnabled, isFalse);
      expect(reloaded.remindTime, '09:30');
      expect(reloaded.remindAdvanceDays, 7);
      expect(reloaded.dndStart, '23:00');
      expect(reloaded.dndEnd, '07:30');
    });

    testWidgets('时间格式非法时不关闭面板并提示字段', (tester) async {
      final store = Store();
      final beforeTime = store.remindTime;
      await openPanel(tester, store, showReminderSettingsSheet);

      await tester.enterText(find.byType(TextField).at(0), '9点');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('保存'), findsOneWidget);
      expect(find.text('请填写正确的提醒时间（HH:mm）'), findsOneWidget);
      expect(store.remindTime, beforeTime);

      // 等首条 Toast 消失后再测免打扰起始非法
      await tester.pump(const Duration(milliseconds: 1800));
      await tester.enterText(find.byType(TextField).at(0), '08:00');
      await tester.enterText(find.byType(TextField).at(1), 'abc');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('保存'), findsOneWidget);
      expect(find.text('请填写正确的免打扰起始时间（HH:mm）'), findsOneWidget);
      expect(store.remindTime, beforeTime);
    });
  });

  group('P-12 隐私与数据', () {
    testWidgets('退出登录二次确认后 loggedIn=false', (tester) async {
      final store = Store();
      store.login('13800000000');
      expect(store.loggedIn, isTrue);

      await openPanel(tester, store, showPrivacySheet);
      expect(find.text('内测版本的数据全部保存在本机，不会上传服务器。'), findsOneWidget);

      await tester.tap(find.text('退出登录'));
      await tester.pumpAndSettle();

      // 确认弹层出现；点「确认退出」
      expect(find.text('确认退出'), findsOneWidget);
      await tester.tap(find.text('确认退出'));
      await tester.pumpAndSettle();

      expect(store.loggedIn, isFalse);
    });

    testWidgets('取消退出登录则保持登录态', (tester) async {
      final store = Store();
      store.login('13800000000');

      await openPanel(tester, store, showPrivacySheet);
      await tester.tap(find.text('退出登录'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(store.loggedIn, isTrue);
    });

    testWidgets('数据导出行进入 P-13，账号注销行进入 P-14', (tester) async {
      final store = Store();
      store.login('13800000000');

      await openPanel(tester, store, showPrivacySheet);
      await tester.tap(find.text('数据导出'));
      await tester.pumpAndSettle();
      expect(find.text('复制'), findsOneWidget);
      expect(find.text('隐私与数据'), findsNothing);

      // 关掉 P-13，再从入口进 P-14
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('账号注销'));
      await tester.pumpAndSettle();
      expect(find.text('确认注销'), findsOneWidget);
      expect(find.text('注销后本机数据将被清空且不可恢复'), findsOneWidget);
    });
  });

  group('P-13 数据导出', () {
    testWidgets('导出 JSON 含 pets/todos 等键，复制写入剪贴板', (tester) async {
      final store = Store();
      store.login('13800000000');

      final copied = <String?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            final args = Map<String, dynamic>.from(call.arguments as Map);
            copied.add(args['text'] as String?);
          }
          return null;
        },
      );

      await openPanel(tester, store, showExportResultSheet);
      expect(find.byType(SelectableText), findsOneWidget);

      final map = jsonDecode(store.exportAllJson()) as Map<String, dynamic>;
      expect(map.containsKey('pets'), isTrue);
      expect(map.containsKey('todos'), isTrue);
      expect(map.containsKey('records'), isTrue);
      expect(map.containsKey('bills'), isTrue);
      expect(map.containsKey('inventory'), isTrue);
      expect((map['pets'] as List).length, greaterThan(0));
      expect((map['todos'] as List).length, greaterThan(0));

      await tester.tap(find.text('复制'));
      await tester.pumpAndSettle();

      expect(copied, hasLength(1));
      final copiedMap = jsonDecode(copied.single!) as Map<String, dynamic>;
      expect(copiedMap.containsKey('pets'), isTrue);
      expect(copiedMap.containsKey('todos'), isTrue);
    });
  });

  group('P-14 账号注销', () {
    testWidgets('输入非「注销」Store 不变，输入正确后数据清空且 loggedIn=false', (tester) async {
      final store = Store();
      store.login('13800000000');
      final petsBefore = store.pets.length;
      final todosBefore = store.todos.length;
      expect(petsBefore, greaterThan(0));

      await openPanel(tester, store, showDeleteAccountSheet);
      expect(find.text('注销后本机数据将被清空且不可恢复'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '确定');
      await tester.tap(find.text('确认注销'));
      await tester.pumpAndSettle();

      // 面板不关闭，Store 不变
      expect(find.text('确认注销'), findsOneWidget);
      expect(store.pets.length, petsBefore);
      expect(store.todos.length, todosBefore);
      expect(store.loggedIn, isTrue);

      await tester.enterText(find.byType(TextField), '注销');
      await tester.tap(find.text('确认注销'));
      await tester.pumpAndSettle();

      expect(find.text('确认注销'), findsNothing);
      expect(store.pets, isEmpty);
      expect(store.todos, isEmpty);
      expect(store.records, isEmpty);
      expect(store.bills, isEmpty);
      expect(store.inventory, isEmpty);
      expect(store.loggedIn, isFalse);
    });
  });

  group('PanelRouter 注册', () {
    test('registerSettingsPanels 注册 P-11/P-12，不含 P-13/P-14', () {
      registerSettingsPanels();
      expect(PanelRouter.isRegistered('P-11'), isTrue);
      expect(PanelRouter.isRegistered('P-12'), isTrue);
      expect(PanelRouter.isRegistered('P-13'), isFalse);
      expect(PanelRouter.isRegistered('P-14'), isFalse);
    });
  });
}
