import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhuayin_diary/panels/p_core.dart';
import 'package:zhuayin_diary/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget harness(Store store, void Function(BuildContext) open, {Widget? extra}) {
    return MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(onPressed: () => open(context), child: const Text('open')),
                if (extra != null) extra,
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 随 Store 同步刷新的行列表（验证删除后列表同步）。id 作行标识，种子标题有重复。
  Widget liveRows(Store store, List<String> Function() ids) {
    return ListenableBuilder(
      listenable: store,
      builder: (_, __) =>
          Column(children: [for (final id in ids().take(3)) Text('row:$id')]),
    );
  }

  Future<void> flushToast(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();
  }

  group('P-01 添加待办', () {
    testWidgets('必填缺失不关面板且 Store 不变', (tester) async {
      final store = Store();
      final before = store.todos.length;
      await tester.pumpWidget(harness(store, (ctx) => showAddTodoSheet(ctx, store)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('添加待办'), findsOneWidget);

      // 类型未选、时间为空 → 不关闭、Store 不变
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('添加待办'), findsOneWidget);
      expect(store.todos.length, before);

      // 选了类型但时间仍为空 → 仍不关闭
      await tester.tap(find.text('洗澡'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('添加待办'), findsOneWidget);
      expect(store.todos.length, before);

      await flushToast(tester);
    });

    testWidgets('提交后 todos 新增且 repeatRule/planTime 正确', (tester) async {
      final store = Store();
      final before = store.todos.length;
      final now = DateTime.now();
      await tester.pumpWidget(harness(store, (ctx) => showAddTodoSheet(ctx, store)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('洗澡'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '今天 18:00');
      await tester.tap(find.text('每 N 天'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '3');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('添加待办'), findsNothing);
      expect(store.todos.length, before + 1);
      final t = store.todos.first;
      expect(t.title, '洗澡');
      expect(t.time, '今天 18:00');
      expect(t.petName, '元宝');
      expect(t.repeatRule, '每3天');
      expect(t.planTime, DateTime(now.year, now.month, now.day, 18));

      await flushToast(tester);
    });
  });

  group('P-02 全部待办', () {
    testWidgets('按日期分组且行内勾选', (tester) async {
      final store = Store();
      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1, 9);
      store.addTodo('未来待办A', '明天 09:00', petName: '元宝', planTime: tomorrow);
      final targetId = store.todos.first.id;

      await tester.pumpWidget(harness(store, (ctx) => showTodoListSheet(ctx, store)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('全部待办'), findsOneWidget);

      // 组头 = 日期
      expect(find.text(monthDay(tomorrow)), findsOneWidget);
      expect(find.text('未来待办A'), findsOneWidget);

      // 行内勾选
      await tester.tap(find.text('未来待办A'));
      await tester.pumpAndSettle();
      expect(store.todos.firstWhere((t) => t.id == targetId).done, isTrue);
      expect(find.byIcon(Icons.check_circle_rounded), findsWidgets);
    });
  });

  group('P-03 添加记录', () {
    testWidgets('提交后 records 新增', (tester) async {
      final store = Store();
      final before = store.records.length;
      await tester.pumpWidget(harness(store, (ctx) => showAddRecordSheet(ctx, store)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('添加记录'), findsOneWidget);
      expect(find.text('内测版暂不支持上传'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '今天 19:00');
      await tester.enterText(find.byType(TextField).last, '泡沫浴');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('添加记录'), findsNothing);
      expect(store.records.length, before + 1);
      final r = store.records.first;
      expect(r.category, '洗护');
      expect(r.title, '洗护 · 泡沫浴');
      expect(r.petName, '元宝');

      await flushToast(tester);
    });
  });

  group('P-04/P-07 删除后列表同步', () {
    testWidgets('P-04 删除记录后列表同步', (tester) async {
      final store = Store();
      final item = store.records.first;
      final before = store.records.length;
      await tester.pumpWidget(harness(
        store,
        (ctx) => showRecordDetailSheet(ctx, store, item),
        extra: liveRows(store, () => store.records.map((e) => e.id).toList()),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('记录详情'), findsOneWidget);

      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(find.text('确认删除'), findsOneWidget);
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();

      expect(find.text('记录详情'), findsNothing);
      expect(store.records.length, before - 1);
      expect(store.records.any((e) => e.id == item.id), isFalse);
      expect(find.text('row:${item.id}'), findsNothing);

      await flushToast(tester);
    });

    testWidgets('P-07 删除账单后列表同步', (tester) async {
      final store = Store();
      final item = store.bills.first;
      final before = store.bills.length;
      await tester.pumpWidget(harness(
        store,
        (ctx) => showBillDetailSheet(ctx, store, item),
        extra: liveRows(store, () => store.bills.map((e) => e.id).toList()),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('账单详情'), findsOneWidget);
      expect(find.text(item.title), findsOneWidget);

      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(find.text('确认删除'), findsOneWidget);
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();

      expect(find.text('账单详情'), findsNothing);
      expect(store.bills.length, before - 1);
      expect(store.bills.any((e) => e.id == item.id), isFalse);
      expect(find.text('row:${item.id}'), findsNothing);

      await flushToast(tester);
    });
  });

  group('P-05 添加账单', () {
    testWidgets('非法金额拦截且面板不关闭', (tester) async {
      final store = Store();
      final before = store.bills.length;
      await tester.pumpWidget(harness(store, (ctx) => showAddBillSheet(ctx, store)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('记一笔'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '12.345');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('请输入正确的金额，最多两位小数'), findsOneWidget);
      expect(find.text('记一笔'), findsOneWidget);
      expect(store.bills.length, before);

      await tester.enterText(find.byType(TextField).first, '0');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('记一笔'), findsOneWidget);
      expect(store.bills.length, before);

      await flushToast(tester);
    });

    testWidgets('合法提交后 amountCents 正确且 monthTotalCents 变化', (tester) async {
      final store = Store();
      final before = store.bills.length;
      final beforeCents = store.monthTotalCents;
      await tester.pumpWidget(harness(store, (ctx) => showAddBillSheet(ctx, store)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '12.34');
      await tester.enterText(find.byType(TextField).at(1), '测试猫粮');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.text('记一笔'), findsNothing);
      expect(store.bills.length, before + 1);
      expect(store.bills.first.title, '测试猫粮');
      expect(store.bills.first.amountCents, 1234);
      expect(store.monthTotalCents, beforeCents + 1234);

      await flushToast(tester);
    });
  });

  group('P-06 全部账单', () {
    testWidgets('行点击进 P-07、「+」进 P-05', (tester) async {
      final store = Store();
      final b = store.bills.first;
      await tester.pumpWidget(harness(store, (ctx) => showBillListSheet(ctx, store)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('全部账单'), findsOneWidget);

      await tester.tap(find.text('+'));
      await tester.pumpAndSettle();
      expect(find.text('记一笔'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('记一笔'), findsNothing);

      await tester.tap(find.text(b.title));
      await tester.pumpAndSettle();
      expect(find.text('账单详情'), findsOneWidget);
    });
  });

  group('P-08 月份选择', () {
    testWidgets('pop 返回所选月份', (tester) async {
      final store = Store();
      DateTime? result;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showMonthPickerSheet(context, store);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('选择月份'), findsOneWidget);

      final now = DateTime.now();
      await tester.tap(find.text('${now.year}年${now.month}月'));
      await tester.pumpAndSettle();
      expect(result, DateTime(now.year, now.month));

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final d2 = DateTime(now.year, now.month - 2, 1);
      await tester.tap(find.text('${d2.year}年${d2.month}月'));
      await tester.pumpAndSettle();
      expect(result, DateTime(d2.year, d2.month));
    });
  });
}
