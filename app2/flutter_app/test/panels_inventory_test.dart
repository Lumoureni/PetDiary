import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhuayin_diary/panels.dart';
import 'package:zhuayin_diary/panels/p_inventory.dart';
import 'package:zhuayin_diary/panels/panel_router.dart';
import 'package:zhuayin_diary/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> openPanel(WidgetTester tester, Future<void> Function(BuildContext) show) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => show(context),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Store freshStore() => Store()
    ..inventory.clear()
    ..consumableLogs.clear();

  group('P-18 新增消耗品', () {
    testWidgets('缺名称/数量不关面板并提示字段', (tester) async {
      final store = freshStore();
      await openPanel(tester, (ctx) => showAddInventorySheet(ctx, store));

      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('新增消耗品'), findsOneWidget, reason: '缺名称时面板不应关闭');
      expect(find.text('请填写名称'), findsOneWidget);
      expect(store.inventory, isEmpty);

      // 等首条 Toast 消失后再测缺数量
      await tester.pump(const Duration(milliseconds: 1800));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), '猫砂');
      await tester.enterText(find.byType(TextField).at(1), 'L');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('新增消耗品'), findsOneWidget, reason: '缺数量时面板不应关闭');
      expect(find.text('请填写正确的当前数量'), findsOneWidget);
      expect(store.inventory, isEmpty);
    });

    testWidgets('提交后 inventory 新增并关闭面板', (tester) async {
      final store = freshStore();
      await openPanel(tester, (ctx) => showAddInventorySheet(ctx, store));

      await tester.enterText(find.byType(TextField).at(0), '猫砂');
      await tester.enterText(find.byType(TextField).at(1), 'L');
      await tester.enterText(find.byType(TextField).at(2), '6');
      await tester.enterText(find.byType(TextField).at(3), '0.6');
      await tester.enterText(find.byType(TextField).at(4), 'https://m.tb.cn/x');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('新增消耗品'), findsNothing, reason: '提交后面板应关闭');
      expect(store.inventory, hasLength(1));
      final it = store.inventory.single;
      expect(it.name, '猫砂');
      expect(it.unit, 'L');
      expect(it.qty, 6);
      expect(it.dailyUse, 0.6);
      expect(it.link, 'https://m.tb.cn/x');
    });

    testWidgets('非法订单链接被拒：不关面板、Store 不变', (tester) async {
      final store = freshStore();
      await openPanel(tester, (ctx) => showAddInventorySheet(ctx, store));

      await tester.enterText(find.byType(TextField).at(0), '非法项');
      await tester.enterText(find.byType(TextField).at(1), 'g');
      await tester.enterText(find.byType(TextField).at(2), '1');
      await tester.enterText(find.byType(TextField).at(4), '不是链接');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('新增消耗品'), findsOneWidget);
      expect(find.text('订单链接格式不正确'), findsOneWidget);
      expect(store.inventory, isEmpty);
    });
  });

  group('P-17 库存提示（列表）', () {
    testWidgets('记录消耗后 qty 减少且 consumableLogs 有记录', (tester) async {
      final store = freshStore();
      store.addInventory('猫粮', 'g', 180, 60);
      final id = store.inventory.single.id;

      await openPanel(tester, (ctx) => showInventorySheet(ctx, store));
      expect(find.text('记录消耗'), findsOneWidget);

      await tester.tap(find.text('记录消耗'));
      await tester.pumpAndSettle();
      expect(find.text('消耗数量'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '30');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(store.inventory.single.qty, 150);
      expect(store.consumableLogs.any((e) => e.itemId == id && e.qty == 30), isTrue);
      // 列表刷新（ListenableBuilder）
      expect(find.text('猫粮（150g）'), findsOneWidget);
      expect(find.text('消耗数量'), findsNothing, reason: '小输入面板应已关闭');
    });

    testWidgets('qty=0 时按钮置灰、文案「已用完，去补充」', (tester) async {
      final store = freshStore();
      store.addInventory('水', 'ml', 0, 0.2);

      await openPanel(tester, (ctx) => showInventorySheet(ctx, store));
      expect(find.text('已用完，去补充'), findsOneWidget);
      expect(find.text('记录消耗'), findsNothing);

      final label = tester.widget<Text>(find.text('已用完，去补充'));
      expect(label.style?.color, Zy.weak, reason: '按钮应置灰');
    });

    testWidgets('显示「暂无预测」与天数（向上取整）', (tester) async {
      final store = freshStore();
      store.addInventory('无预测', 'g', 10, 0); // dailyUse=0 且无日志
      store.addInventory('有预测', 'g', 10, 3); // 10/3 向上取整 = 4

      await openPanel(tester, (ctx) => showInventorySheet(ctx, store));
      expect(find.text('暂无预测'), findsOneWidget);
      expect(find.text('还能用 4 天'), findsOneWidget);
    });
  });

  group('P-19 消耗品编辑', () {
    testWidgets('编辑保存生效', (tester) async {
      final store = freshStore();
      store.addInventory('旧名', 'g', 10, 3);
      final it = store.inventory.single;

      await openPanel(tester, (ctx) => showInventoryEditSheet(ctx, store, it));
      expect(find.text('编辑消耗品'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), '新名');
      await tester.enterText(find.byType(TextField).at(2), '20');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('编辑消耗品'), findsNothing, reason: '保存后面板应关闭');
      expect(store.inventory.single.name, '新名');
      expect(store.inventory.single.qty, 20);
    });

    testWidgets('删除二次确认后生效', (tester) async {
      final store = freshStore();
      store.addInventory('待删', 'g', 10, 3);
      final it = store.inventory.single;

      await openPanel(tester, (ctx) => showInventoryEditSheet(ctx, store, it));
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();

      // 二次确认弹层
      expect(find.text('删除后不可恢复，确定删除「待删」吗？'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.text('删除')));
      await tester.pumpAndSettle();

      expect(store.inventory, isEmpty);
      expect(store.consumableLogs.where((e) => e.itemId == it.id), isEmpty);
      expect(find.text('编辑消耗品'), findsNothing);
    });
  });

  group('P-22 协议全文', () {
    testWidgets('打开显示「占位稿」标注与骨架节标题', (tester) async {
      final store = freshStore();
      await openPanel(tester, (ctx) => showAgreementSheet(ctx, store, which: '用户协议'));

      expect(find.text('占位稿，以正式发布版为准（T-8）'), findsOneWidget);
      for (final s in ['概述', '信息收集', '信息使用', '数据存储', '用户权利', '联系方式']) {
        expect(find.text(s), findsOneWidget, reason: '缺少占位骨架小节：$s');
      }
    });
  });

  group('PanelRouter 注册', () {
    test('registerInventoryPanels 注册 P-17/P-20，不含 P-18/P-19/P-22', () {
      registerInventoryPanels();
      expect(PanelRouter.isRegistered('P-17'), isTrue);
      expect(PanelRouter.isRegistered('P-20'), isTrue);
      expect(PanelRouter.isRegistered('P-18'), isFalse);
      expect(PanelRouter.isRegistered('P-19'), isFalse);
      expect(PanelRouter.isRegistered('P-22'), isFalse);
    });
  });
}
