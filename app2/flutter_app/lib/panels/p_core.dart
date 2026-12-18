import 'package:flutter/material.dart';

import '../actions.dart' show ZyChips, ZyDivider, ZyEmpty, ZyRow;
import '../panels.dart';
import '../store.dart';
import 'panel_router.dart';

/// 核心闭环域派生面板 P-01~P-08（S2.4）：全部复用 ZySheet/ZyDialog 骨架与 Zy 令牌，
/// 数据只经 Store 公开变更 API 写入；金额一律「分」。

/// 时间文本尽力解析为 [DateTime]（P-01 planTime / P-03 记录日期 / P-05 账单时间）。
/// 支持「今天|明天|后天|昨天 [HH:MM]」「N月M日 [HH:MM]」「HH:MM」「ISO」，解析失败返回 null。
DateTime? _parsePlanTime(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final t = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(s);
  var hour = 0;
  var minute = 0;
  if (t != null) {
    hour = int.parse(t.group(1)!);
    minute = int.parse(t.group(2)!);
    if (hour > 23 || minute > 59) return null;
  }
  DateTime day;
  if (s.contains('今天')) {
    day = today;
  } else if (s.contains('明天')) {
    day = today.add(const Duration(days: 1));
  } else if (s.contains('后天')) {
    day = today.add(const Duration(days: 2));
  } else if (s.contains('昨天')) {
    day = today.subtract(const Duration(days: 1));
  } else {
    final md = RegExp(r'(\d{1,2})\s*月\s*(\d{1,2})').firstMatch(s);
    if (md != null) {
      final m = int.parse(md.group(1)!);
      final d = int.parse(md.group(2)!);
      if (m < 1 || m > 12 || d < 1 || d > 31) return null;
      day = DateTime(now.year, m, d);
    } else {
      final iso = DateTime.tryParse(s);
      if (iso != null) return iso;
      if (t == null) return null;
      day = today;
    }
  }
  return DateTime(day.year, day.month, day.day, hour, minute);
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 待办归属日期：优先 planTime，其次解析时间文本，解析不出按今天兜底。
DateTime _todoDate(Todo t) {
  if (t.planTime != null) return _dateOnly(t.planTime!);
  final p = _parsePlanTime(t.time);
  return p != null ? _dateOnly(p) : _dateOnly(DateTime.now());
}

/// 必填缺失时定位错误输入框（H-10②）：在面板作用域内按 controller 找到
/// ZyField 内部 TextField 的焦点节点（ZyField 未开放 focusNode，经焦点树反查）。
void _focusField(BuildContext scopeCtx, TextEditingController controller) {
  final scope = FocusScope.of(scopeCtx);
  for (final node in scope.descendants) {
    final ctx = node.context;
    if (ctx == null) continue;
    final field = ctx.findAncestorWidgetOfExactType<TextField>();
    if (field != null && field.controller == controller) {
      scope.requestFocus(node);
      return;
    }
  }
}

// ---------------- P-01 添加待办 ----------------

Future<void> showAddTodoSheet(BuildContext context, Store store) async {
  var type = '';
  var petName = store.pets.isNotEmpty ? store.pets.first.name : '';
  final time = TextEditingController();
  var repeat = '无';
  final repeatDays = TextEditingController();
  BuildContext? scopeCtx;

  await ZySheet.show(
    context,
    title: '添加待办',
    primaryLabel: '保存',
    onPrimary: () {
      if (type.isEmpty) {
        zyToast(context, '请选择类型');
        return;
      }
      if (petName.isEmpty) {
        zyToast(context, '请选择宠物');
        return;
      }
      if (time.text.trim().isEmpty) {
        zyToast(context, '请填写时间');
        if (scopeCtx != null) _focusField(scopeCtx!, time);
        return;
      }
      var rule = repeat;
      if (repeat == '每 N 天') {
        final n = int.tryParse(repeatDays.text.trim());
        if (n == null || n <= 0) {
          zyToast(context, '请填写重复天数');
          if (scopeCtx != null) _focusField(scopeCtx!, repeatDays);
          return;
        }
        rule = '每$n天';
      }
      final timeText = time.text.trim();
      store.addTodo(type, timeText, petName: petName, planTime: _parsePlanTime(timeText), repeatRule: rule);
      Navigator.of(context).pop();
      zyToast(context, '已添加待办');
    },
    children: [
      StatefulBuilder(builder: (ctx, set) {
        scopeCtx = ctx;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('类型', style: zyText(12, color: Zy.sub)),
          const SizedBox(height: 6),
          ZyChips(
            options: const ['洗澡', '喂食', '驱虫', '疫苗', '体检', '其他'],
            value: type,
            onChanged: (v) => set(() => type = v),
          ),
          Text('宠物', style: zyText(12, color: Zy.sub)),
          const SizedBox(height: 6),
          ZyChips(
            options: store.pets.map((e) => e.name).toList(),
            value: petName,
            onChanged: (v) => set(() => petName = v),
          ),
          ZyField(label: '时间', hint: '例如：今天 18:00', controller: time),
          Text('重复周期', style: zyText(12, color: Zy.sub)),
          const SizedBox(height: 6),
          ZyChips(
            options: const ['无', '每天', '每周', '每 N 天'],
            value: repeat,
            onChanged: (v) => set(() => repeat = v),
          ),
          if (repeat == '每 N 天')
            ZyField(label: '重复天数', hint: '例如：3', controller: repeatDays, keyboardType: TextInputType.number),
        ]);
      }),
    ],
  );
}

// ---------------- P-02 全部待办 ----------------

Future<void> showTodoListSheet(BuildContext context, Store store) async {
  await ZySheet.show(
    context,
    title: '全部待办',
    children: [
      ListenableBuilder(
        listenable: store,
        builder: (ctx, _) {
          final today = _dateOnly(DateTime.now());
          final end = today.add(const Duration(days: 7));
          final grouped = <DateTime, List<Todo>>{};
          for (final t in store.todos) {
            final d = _todoDate(t);
            if (d.isBefore(today) || !d.isBefore(end)) continue;
            grouped.putIfAbsent(d, () => []).add(t);
          }
          final days = grouped.keys.toList()..sort();
          if (days.isEmpty) return const ZyEmpty('未来 7 天没有待办');
          final rows = <Widget>[];
          for (final d in days) {
            rows.add(Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 2),
              child: Text(monthDay(d), style: zyText(12, color: Zy.weak)),
            ));
            for (final t in grouped[d]!) {
              rows.add(ZyRow(
                title: t.title,
                value: '${t.petName} · ${t.time}${t.done ? ' · 已完成' : (t.overdue ? ' · 已逾期' : '')}',
                trailing: Icon(
                  t.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: t.done ? Zy.brand : Zy.weak,
                ),
                onTap: () => store.setTodoDone(t.id, !t.done),
              ));
              rows.add(const ZyDivider());
            }
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
        },
      ),
      const SizedBox(height: 8),
      ZyButton(
        label: '添加待办',
        secondary: true,
        height: 44,
        onTap: () => showAddTodoSheet(context, store),
      ),
    ],
  );
}

// ---------------- P-03 添加记录 ----------------

Future<void> showAddRecordSheet(BuildContext context, Store store) async {
  var cat = '洗护';
  var petName = store.pets.isNotEmpty ? store.pets.first.name : '';
  final time = TextEditingController();
  final note = TextEditingController();
  BuildContext? scopeCtx;

  await ZySheet.show(
    context,
    title: '添加记录',
    primaryLabel: '保存',
    onPrimary: () {
      if (petName.isEmpty) {
        zyToast(context, '请选择宠物');
        return;
      }
      if (time.text.trim().isEmpty) {
        zyToast(context, '请填写时间');
        if (scopeCtx != null) _focusField(scopeCtx!, time);
        return;
      }
      final timeText = time.text.trim();
      final n = note.text.trim();
      final date = _parsePlanTime(timeText) ?? DateTime.now();
      final title = n.isEmpty ? cat : '$cat · $n';
      final detail = n.isEmpty ? '${monthDay(date)} · 手机记录' : '${monthDay(date)} · $n';
      store.addRecord(cat, title, detail, date: date, petName: petName);
      Navigator.of(context).pop();
      zyToast(context, '已添加记录');
    },
    children: [
      StatefulBuilder(builder: (ctx, set) {
        scopeCtx = ctx;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('分类', style: zyText(12, color: Zy.sub)),
          const SizedBox(height: 6),
          ZyChips(
            options: const ['洗护', '散步', '就医', '饮食', '其他'],
            value: cat,
            onChanged: (v) => set(() => cat = v),
          ),
          ZyField(label: '时间', hint: '例如：今天 18:00', controller: time),
          Text('宠物', style: zyText(12, color: Zy.sub)),
          const SizedBox(height: 6),
          ZyChips(
            options: store.pets.map((e) => e.name).toList(),
            value: petName,
            onChanged: (v) => set(() => petName = v),
          ),
          ZyField(label: '备注', hint: '例如：在家完成，吹毛很配合', controller: note, maxLines: 2),
          const ZyRow(title: '照片', value: '内测版暂不支持上传'),
        ]);
      }),
    ],
  );
}

// ---------------- P-04 记录详情 ----------------

Future<void> showRecordDetailSheet(BuildContext context, Store store, RecordItem item) async {
  await ZySheet.show(
    context,
    title: '记录详情',
    children: [
      ZyRow(title: '分类', value: item.category),
      const ZyDivider(),
      ZyRow(
        title: '时间',
        value: '${monthDay(item.date)} ${Store.two(item.date.hour)}:${Store.two(item.date.minute)}',
      ),
      const ZyDivider(),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('内容', style: zyText(12, color: Zy.sub)),
          const SizedBox(height: 6),
          Text(item.title, style: zyText(14)),
          if (item.detail.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(item.detail, style: zyText(13, color: Zy.sub, height: 1.5)),
          ],
        ]),
      ),
      const ZyDivider(),
      ZyRow(title: '宠物', value: item.petName.isEmpty ? '未指定' : item.petName),
      const SizedBox(height: 16),
      ZyButton(
        label: '删除',
        secondary: true,
        onTap: () {
          ZyDialog.show(
            context,
            title: '确认删除',
            message: '删除后不可恢复',
            primaryLabel: '确认',
            secondaryLabel: '取消',
            onPrimary: () {
              Navigator.of(context).pop();
              store.removeRecord(item.id);
              Navigator.of(context).pop();
              zyToast(context, '已删除记录');
            },
            onSecondary: () => Navigator.of(context).pop(),
          );
        },
      ),
    ],
  );
}

// ---------------- P-05 添加账单 ----------------

Future<void> showAddBillSheet(BuildContext context, Store store) async {
  final amount = TextEditingController();
  var cat = '粮食';
  final title = TextEditingController();
  final time = TextEditingController();
  BuildContext? scopeCtx;

  await ZySheet.show(
    context,
    title: '记一笔',
    primaryLabel: '保存',
    onPrimary: () {
      final raw = amount.text.trim();
      final ok = RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(raw);
      final v = ok ? double.tryParse(raw) : null;
      if (!ok || v == null || v <= 0) {
        zyToast(context, '请输入正确的金额，最多两位小数');
        if (scopeCtx != null) _focusField(scopeCtx!, amount);
        return;
      }
      if (title.text.trim().isEmpty) {
        zyToast(context, '请填写名称');
        if (scopeCtx != null) _focusField(scopeCtx!, title);
        return;
      }
      final parsed = _parsePlanTime(time.text.trim());
      store.addBill(
        title.text.trim(),
        cat,
        (v * 100).round(),
        date: parsed == null ? null : _dateOnly(parsed),
      );
      Navigator.of(context).pop();
      zyToast(context, '已记一笔');
    },
    children: [
      StatefulBuilder(builder: (ctx, set) {
        scopeCtx = ctx;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ZyField(
            label: '金额',
            hint: '例如：268.50',
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          Text('分类', style: zyText(12, color: Zy.sub)),
          const SizedBox(height: 6),
          ZyChips(
            options: const ['粮食', '医疗', '用品', '其他'],
            value: cat,
            onChanged: (v) => set(() => cat = v),
          ),
          ZyField(label: '名称', hint: '例如：进口猫粮 2kg', controller: title),
          ZyField(label: '时间（选填）', hint: '例如：今天 18:00', controller: time),
        ]);
      }),
    ],
  );
}

// ---------------- P-06 全部账单 ----------------

Future<void> showBillListSheet(BuildContext context, Store store) async {
  await ZySheet.show(
    context,
    title: '全部账单',
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: 48,
          child: ZyButton(label: '+', secondary: true, height: 36, onTap: () => showAddBillSheet(context, store)),
        ),
      ),
      const SizedBox(height: 8),
      ListenableBuilder(
        listenable: store,
        builder: (ctx, _) {
          final list = [...store.bills]..sort((a, b) => b.date.compareTo(a.date));
          if (list.isEmpty) return const ZyEmpty('还没有账单');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final b in list) ...[
                ZyRow(
                  title: b.title,
                  value: '${monthDay(b.date)} · ${b.category} · -¥ ${Store.money(b.amount)}',
                  onTap: () => showBillDetailSheet(context, store, b),
                ),
                const ZyDivider(),
              ],
            ],
          );
        },
      ),
    ],
  );
}

// ---------------- P-07 账单详情 ----------------

Future<void> showBillDetailSheet(BuildContext context, Store store, Bill bill) async {
  await ZySheet.show(
    context,
    title: '账单详情',
    children: [
      ZyRow(title: '名称', value: bill.title),
      const ZyDivider(),
      ZyRow(title: '分类', value: bill.category),
      const ZyDivider(),
      ZyRow(title: '金额', value: '-¥ ${Store.money(bill.amount)}'),
      const ZyDivider(),
      ZyRow(
        title: '时间',
        value: '${monthDay(bill.date)} ${Store.two(bill.date.hour)}:${Store.two(bill.date.minute)}',
      ),
      const SizedBox(height: 16),
      ZyButton(
        label: '删除',
        secondary: true,
        onTap: () {
          ZyDialog.show(
            context,
            title: '确认删除',
            message: '删除后不可恢复',
            primaryLabel: '确认',
            secondaryLabel: '取消',
            onPrimary: () {
              Navigator.of(context).pop();
              store.removeBill(bill.id);
              Navigator.of(context).pop();
              zyToast(context, '已删除账单');
            },
            onSecondary: () => Navigator.of(context).pop(),
          );
        },
      ),
    ],
  );
}

// ---------------- P-08 月份选择 ----------------

Future<DateTime?> showMonthPickerSheet(BuildContext context, Store store) {
  final now = DateTime.now();
  final labels = <String>[];
  final months = <DateTime>[];
  for (var i = 0; i < 12; i++) {
    final d = DateTime(now.year, now.month - i, 1);
    labels.add('${d.year}年${d.month}月');
    months.add(DateTime(d.year, d.month));
  }
  return ZySheet.show<DateTime>(
    context,
    title: '选择月份',
    children: [
      ZyChips(
        options: labels,
        value: '',
        onChanged: (label) {
          final i = labels.indexOf(label);
          if (i >= 0) Navigator.pop(context, months[i]);
        },
      ),
    ],
  );
}

void registerCorePanels() => PanelRouter.register({
      'P-01': showAddTodoSheet,
      'P-02': showTodoListSheet,
      'P-03': showAddRecordSheet,
      'P-05': showAddBillSheet,
      'P-06': showBillListSheet,
      'P-08': showMonthPickerSheet,
    });
