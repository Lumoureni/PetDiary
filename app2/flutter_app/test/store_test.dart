import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhuayin_diary/screens.dart';
import 'package:zhuayin_diary/specs.dart';
import 'package:zhuayin_diary/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('金额分存储（TD-05）', () {
    test('合计与分类占比按分精确一致（L-01）', () {
      final s = Store();
      s.addBill('测试A', '粮食', 26850);
      s.addBill('测试B', '医疗', 38600);
      s.addBill('测试C', '用品', 9140);
      final totalCents = s.monthTotalCents;
      final catCents = s.monthCategoryTotalsCents;
      expect(catCents.values.fold(0, (a, b) => a + b), totalCents);
      // 浮点累加会产生的误差：0.1+0.2 类；用 3 位小数金额验证分不丢精度
      s.addBill('测试D', '粮食', 1);
      expect(s.bills.first.amountCents, 1);
      expect(s.bills.first.amount, 0.01);
    });

    test('Bill JSON 以 amount_cents 往返，兼容旧 amount 字段', () {
      final b = Bill(id: 'x', title: 't', category: '粮食', amountCents: 128650, date: DateTime(2026, 12, 1));
      final j = b.toJson();
      expect(j['amount_cents'], 128650);
      expect(Bill.fromJson(j).amountCents, 128650);
      // 旧格式迁移
      final legacy = Bill.fromJson({'id': 'y', 'title': 't', 'category': '粮食', 'amount': 268.5, 'date': '2026-12-01T00:00:00.000'});
      expect(legacy.amountCents, 26850);
    });
  });

  group('宠物年龄自动计算（H-03③）', () {
    test('ageLabelFrom 按年月推导', () {
      final birthday = DateTime(2023, 6, 15);
      expect(Pet.ageLabelFrom(birthday, DateTime(2026, 6, 14)), '2岁11个月');
      expect(Pet.ageLabelFrom(birthday, DateTime(2026, 6, 15)), '3岁');
      expect(Pet.ageLabelFrom(birthday, DateTime(2026, 7, 15)), '3岁1个月');
      expect(Pet.ageLabelFrom(DateTime(2026, 5, 1), DateTime(2026, 7, 1)), '2个月');
    });

    test('addPet/updatePet 带 birthday 时自动写 age 标签', () {
      final s = Store();
      s.addPet('新宠', '英短', '1岁', '3.0kg', birthday: DateTime(2024, 1, 1));
      final p = s.pets.firstWhere((e) => e.name == '新宠');
      expect(p.birthday, isNotNull);
      expect(p.ageLabel, Pet.ageLabelFrom(DateTime(2024, 1, 1)));
    });
  });

  group('变更 API（S2.2）', () {
    test('待办：添加/完成/编辑/删除', () {
      final s = Store();
      final before = s.todos.length;
      s.addTodo('测试待办', '明天 09:00', petName: '元宝', planTime: DateTime(2026, 12, 20, 9), repeatRule: '每周');
      expect(s.todos.length, before + 1);
      final t = s.todos.first;
      expect(t.repeatRule, '每周');
      expect(t.planTime, isNotNull);
      s.setTodoDone(t.id, true);
      expect(s.todos.first.done, isTrue);
      s.updateTodo(t.id, title: '改过的待办', repeatRule: '每天');
      expect(s.todos.first.title, '改过的待办');
      expect(s.todos.first.repeatRule, '每天');
      s.removeTodo(t.id);
      expect(s.todos.length, before);
    });

    test('宠物：首只自动默认 / 切换默认 / 最后一只不可删', () {
      final s = Store()..pets.clear();
      s.addPet('甲', '英短', '1岁', '3kg');
      expect(s.pets.length, 1);
      s.addPet('乙', '美短', '2岁', '4kg');
      s.switchDefaultPet(s.pets.last.id);
      expect(s.pets.first.name, '乙');
      s.removePet(s.pets.first.id);
      expect(s.pets.length, 1);
      s.removePet(s.pets.first.id);
      expect(s.pets.length, 1, reason: '最后一只不可删');
    });

    test('提醒设置持久化往返（M-05②）', () async {
      final s = Store();
      s.updateReminderSettings(enabled: false, remindTime: '07:30', advanceDays: 7, dndStart: '23:00', dndEnd: '07:00');
      await s.save();
      final s2 = Store();
      await s2.load();
      expect(s2.remindEnabled, isFalse);
      expect(s2.remindTime, '07:30');
      expect(s2.remindAdvanceDays, 7);
      expect(s2.dndStart, '23:00');
      expect(s2.dndEnd, '07:00');
    });
  });

  group('库存预测（S-01/S-03）', () {
    test('向上取整；优先级：手动 > 14 日均 > 品类默认；全无返回 null', () {
      final s = Store();
      final it = InventoryItem(id: 'i1', name: '猫粮', unit: 'g', qty: 10, dailyUse: 3);
      expect(s.predictedDays(it), 4, reason: '10/3 向上取整');
      it.dailyUse = 0;
      expect(s.predictedDays(it), 1, reason: '品类默认 猫粮=60，10/60 向上取整=1');
      s.consumableLogs.add(ConsumableLog(id: 'c1', itemId: 'i1', qty: 28, date: DateTime.now()));
      expect(s.predictedDays(it), 5, reason: '14 日均 28/14=2 优先于品类默认，10/2=5 天');
      final unknown = InventoryItem(id: 'i2', name: '未知品', unit: 'u', qty: 10, dailyUse: 0);
      expect(s.predictedDays(unknown), isNull, reason: '无手动/无日志/无品类默认 → 暂无预测');
    });

    test('consumeInventory：写消耗日志、不可为负、预测重算', () {
      final s = Store()
        ..inventory.clear()
        ..consumableLogs.clear();
      s.addInventory('猫砂', 'L', 6, 0.6);
      final id = s.inventory.first.id;
      s.consumeInventory(id, 1.5);
      expect(s.inventory.first.qty, 4.5);
      expect(s.consumableLogs.any((e) => e.itemId == id), isTrue);
      s.consumeInventory(id, 99);
      expect(s.inventory.first.qty, 4.5, reason: '不足量不扣、不为负');
      s.consumeInventory(id, -1);
      expect(s.inventory.first.qty, 4.5, reason: '负数消耗忽略');
    });

    test('订单链接校验与平台识别（S-04）', () {
      expect(InventoryItem.validLink('https://m.tb.cn/x'), isTrue);
      expect(InventoryItem.validLink(''), isTrue);
      expect(InventoryItem.validLink('不是链接'), isFalse);
      final tb = InventoryItem(id: 'i', name: 'n', unit: 'u', qty: 1, dailyUse: 1, link: 'https://m.tb.cn/h.uX');
      expect(tb.platformName, '淘宝');
      final jd = InventoryItem(id: 'i', name: 'n', unit: 'u', qty: 1, dailyUse: 1, link: 'https://item.jd.com/1.html');
      expect(jd.platformName, '京东');
      final pdd = InventoryItem(id: 'i', name: 'n', unit: 'u', qty: 1, dailyUse: 1, link: 'https://mobile.yangkeduo.com/x');
      expect(pdd.platformName, '拼多多');
    });
  });

  group('提醒消息与未读红点（H-02）', () {
    test('buildMessages：库存 ≤5 天 + 今日/逾期未完成待办', () {
      final s = Store()
        ..inventory.clear()
        ..todos.clear();
      s.addInventory('未知消耗品', 'u', 3, 1); // 预测 3 天
      s.addTodo('洗澡', '今天 15:00');
      s.addTodo('明年的事', '明年 1月1日');
      final msgs = s.buildMessages();
      expect(msgs.any((m) => m.kind == 'inventory'), isTrue);
      expect(msgs.any((m) => m.kind == 'todo' && m.title.contains('洗澡')), isTrue);
      expect(msgs.any((m) => m.title.contains('明年')), isFalse);
    });

    test('未读水位：打开消息面板后红点消失，新消息出现后恢复', () {
      final s = Store()
        ..inventory.clear()
        ..todos.clear();
      s.addInventory('未知消耗品', 'u', 3, 1);
      expect(s.hasUnreadMessages, isTrue);
      s.markMessagesSeen();
      expect(s.hasUnreadMessages, isFalse);
      s.addTodo('洗澡', '今天 15:00');
      expect(s.hasUnreadMessages, isTrue, reason: '消息数增加 → 重新未读');
    });
  });

  group('导出与注销（M-07）', () {
    test('exportAllJson 含全部业务数据', () {
      final s = Store();
      final json = s.exportAllJson();
      for (final key in ['pets', 'todos', 'records', 'bills', 'inventory', 'consumable_logs', 'profile']) {
        expect(json, contains('"$key"'));
      }
    });

    test('resetAccount 清空数据并回到未登录', () {
      final s = Store()..login('13800217788');
      s.resetAccount();
      expect(s.loggedIn, isFalse);
      expect(s.phone, isEmpty);
      expect(s.pets, isEmpty);
      expect(s.todos, isEmpty);
      expect(s.records, isEmpty);
      expect(s.bills, isEmpty);
      expect(s.inventory, isEmpty);
    });
  });

  testWidgets('TD-02：我的页设置列表可滚动至「帮助与反馈」并点击', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // testWidgets 处于 FakeAsync 区，真实资产 IO 必须走 runAsync 否则死锁
    final specs = await tester.runAsync(() => Specs.load());
    expect(specs, isNotNull);
    final store = Store();
    await tester.pumpWidget(MaterialApp(
      home: MainShell(specs: specs!, store: store, onLogout: () {}),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    // 切到「我的」页（AnimatedSwitcher 需两帧才移除旧页）
    await tester.tap(find.text('我的'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('智能提醒'), findsAtLeastNWidgets(1), reason: '未进入我的页');

    // 滚动设置列表直到「帮助与反馈」可见（TD-02 修复点）
    final target = find.text('帮助与反馈');
    expect(target.evaluate().isNotEmpty, isTrue, reason: '帮助与反馈节点应存在于滚动内容中');
    var visible = false;
    for (var i = 0; i < 20 && !visible; i++) {
      final dy = tester.getTopLeft(target.first).dy;
      visible = dy > 0 && dy < 740;
      if (!visible) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -60));
        await tester.pump(const Duration(milliseconds: 80));
      }
    }
    expect(visible, isTrue, reason: '滚动 20 次后「帮助与反馈」仍未进入可视区');

    // 点击后应打开帮助与反馈面板（标题为「帮助与反馈」）
    await tester.tap(target.last, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('常见问题'), findsOneWidget, reason: '帮助面板未打开');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
