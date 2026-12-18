import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhuayin_diary/panels.dart';
import 'package:zhuayin_diary/panels/p_pet_profile.dart';
import 'package:zhuayin_diary/store.dart';

/// T3 宠物与资料域面板测试：P-09 / P-10 / P-15 / P-16 / P-21。
/// 走 Harness + 按钮打开面板，不依赖 spec 资产。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  /// 铺一个带 Scaffold 的最小 Harness，点按钮打开面板。
  Future<Store> openPanel(
    WidgetTester tester,
    Future<void> Function(BuildContext, Store) open, {
    Store? store,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final s = store ?? Store();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: TextButton(
              onPressed: () => open(ctx, s),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return s;
  }

  group('P-09 添加萌宠', () {
    testWidgets('缺出生日期不关面板', (tester) async {
      final store = await openPanel(tester, showAddPetSheet);
      await tester.enterText(find.byType(TextField).at(0), '豆豆');
      await tester.enterText(find.byType(TextField).at(1), '英短');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.byType(ZySheet), findsOneWidget, reason: '必填缺失时面板不应关闭');
      expect(find.text('请填写出生日期'), findsOneWidget);
      expect(store.pets.any((p) => p.name == '豆豆'), isFalse);
    });

    testWidgets('出生日期解析失败不关面板', (tester) async {
      final store = await openPanel(tester, showAddPetSheet);
      await tester.enterText(find.byType(TextField).at(0), '豆豆');
      await tester.enterText(find.byType(TextField).at(1), '英短');
      await tester.enterText(find.byType(TextField).at(2), '2024-13-99');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.byType(ZySheet), findsOneWidget);
      expect(find.text('出生日期格式应为 YYYY-MM-DD'), findsOneWidget);
      expect(store.pets.any((p) => p.name == '豆豆'), isFalse);
    });

    testWidgets('提交后新增宠物且 ageLabel 由 birthday 计算', (tester) async {
      final store = await openPanel(tester, showAddPetSheet);
      await tester.enterText(find.byType(TextField).at(0), '豆豆');
      await tester.enterText(find.byType(TextField).at(1), '英短');
      await tester.enterText(find.byType(TextField).at(2), '2024-01-15');
      await tester.enterText(find.byType(TextField).at(3), '4.6kg');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.byType(ZySheet), findsNothing, reason: '提交后面板应关闭');
      final p = store.pets.firstWhere((e) => e.name == '豆豆');
      expect(p.breed, '英短');
      expect(p.weight, '4.6kg');
      expect(p.birthday, DateTime(2024, 1, 15));
      expect(p.ageLabel, Pet.ageLabelFrom(DateTime(2024, 1, 15)));
    });
  });

  group('P-10 萌宠管理', () {
    testWidgets('「编辑」打开 P-21 编辑面板', (tester) async {
      final store = Store();
      await openPanel(tester, showPetManageSheet, store: store);
      await tester.tap(find.text('编辑'));
      await tester.pumpAndSettle();
      expect(find.text('编辑萌宠'), findsOneWidget);
    });

    testWidgets('设为默认后 pets.first 变化', (tester) async {
      final store = Store();
      store.addPet('乙', '美短', '', '4kg', birthday: DateTime(2023, 1, 1));
      expect(store.pets.first.name, '元宝');
      await openPanel(tester, showPetManageSheet, store: store);
      expect(find.text('设为默认'), findsNWidgets(2));
      await tester.tap(find.text('设为默认').last);
      await tester.pumpAndSettle();
      expect(store.pets.first.name, '乙');
    });

    testWidgets('删除需二次确认且生效', (tester) async {
      final store = Store();
      store.addPet('乙', '美短', '', '4kg', birthday: DateTime(2023, 1, 1));
      final before = store.pets.length;
      await openPanel(tester, showPetManageSheet, store: store);
      await tester.tap(find.text('删除').last);
      await tester.pumpAndSettle();
      expect(find.text('删除萌宠'), findsOneWidget, reason: '应弹出二次确认');
      expect(store.pets.length, before, reason: '确认前不应删除');
      await tester.tap(find.descendant(of: find.byType(ZyDialog), matching: find.text('删除')));
      await tester.pumpAndSettle();
      expect(store.pets.length, before - 1);
      expect(store.pets.any((p) => p.name == '乙'), isFalse);
    });

    testWidgets('最后一只删除被拒', (tester) async {
      final store = Store();
      expect(store.pets.length, 1);
      await openPanel(tester, showPetManageSheet, store: store);
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(find.byType(ZyDialog), findsNothing);
      expect(find.text('最后一只萌宠不可删除'), findsOneWidget);
      expect(store.pets.length, 1);
    });
  });

  group('P-21 宠物资料编辑', () {
    testWidgets('预填当前值，提交后 Store 更新', (tester) async {
      final store = Store();
      final pet = store.pets.first;
      await openPanel(
        tester,
        (ctx, s) => showPetEditSheet(ctx, s, pet),
        store: store,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
        '元宝',
        reason: '名称应预填',
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(3)).controller!.text,
        '4.2kg',
        reason: '体重应预填',
      );
      await tester.enterText(find.byType(TextField).at(0), '金宝');
      await tester.enterText(find.byType(TextField).at(1), '英短');
      await tester.enterText(find.byType(TextField).at(2), '2023-06-15');
      await tester.enterText(find.byType(TextField).at(3), '4.8kg');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.byType(ZySheet), findsNothing);
      expect(pet.name, '金宝');
      expect(pet.breed, '英短');
      expect(pet.weight, '4.8kg');
      expect(pet.birthday, DateTime(2023, 6, 15));
      expect(pet.ageLabel, Pet.ageLabelFrom(DateTime(2023, 6, 15)));
    });
  });

  group('P-15 帮助与反馈', () {
    testWidgets('空反馈拒提', (tester) async {
      final store = await openPanel(tester, showHelpSheet);
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();
      expect(find.byType(ZySheet), findsOneWidget, reason: '必填缺失时面板不应关闭');
      expect(find.text('请填写反馈内容'), findsOneWidget);
      expect(store.feedback, isEmpty);
    });

    testWidgets('提交后 feedback 有记录', (tester) async {
      final store = await openPanel(tester, showHelpSheet);
      await tester.enterText(find.byType(TextField).first, '希望增加用药提醒');
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();
      expect(find.byType(ZySheet), findsNothing);
      expect(store.feedback, ['希望增加用药提醒']);
    });
  });

  group('P-16 编辑资料', () {
    testWidgets('空昵称拒提', (tester) async {
      final store = await openPanel(tester, showProfileSheet);
      await tester.enterText(find.byType(TextField).first, '');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.byType(ZySheet), findsOneWidget, reason: '必填缺失时面板不应关闭');
      expect(find.text('请填写昵称'), findsOneWidget);
      expect(store.nickname, '梨梨');
    });

    testWidgets('提交后 nickname 更新', (tester) async {
      final store = await openPanel(tester, showProfileSheet);
      await tester.enterText(find.byType(TextField).first, '新昵称');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.byType(ZySheet), findsNothing);
      expect(store.nickname, '新昵称');
    });
  });
}
