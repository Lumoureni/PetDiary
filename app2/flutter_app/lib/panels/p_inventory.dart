import 'package:flutter/material.dart';

import '../actions.dart' show ZyDivider, ZyEmpty, ZyRow;
import '../panels.dart';
import '../store.dart';
import 'panel_router.dart';

/// 库存与杂项派生面板（P-17~P-20、P-22）。
/// 骨架只用 [ZySheet] / [ZyDialog]，表单只用 ZyField / ZyRow / ZyButton，
/// 未定义操作一律 [zyToast]（V-2）。

/// 数量展示：整数不带小数位，否则保留一位。
String _fmtQty(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  // 保留有效小数（6.25 → 6.25，0.60 → 0.6），避免预填丢精度（S-03/S-04）
  final s = v.toStringAsFixed(4);
  return s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

// ---------------- P-17 库存提示（列表） ----------------

/// P-17 库存提示：列表行显示 名称/数量+单位/预计可用天数（[Store.predictedDays]，null 显示「暂无预测」）。
/// 行内「记录消耗」→ 小输入面板走 [Store.consumeInventory]；行点击 → P-19；顶部「+」→ P-18；
/// 行尾「去补充」→ 订单链接提示（内测不跳转）。
Future<void> showInventorySheet(BuildContext context, Store store) async {
  await ZySheet.show(
    context,
    title: '库存提示',
    children: [
      ZyButton(
        label: '+',
        secondary: true,
        height: 44,
        onTap: () => showAddInventorySheet(context, store),
      ),
      const SizedBox(height: 8),
      ListenableBuilder(
        listenable: store,
        builder: (sheetCtx, _) {
          final items = store.inventory;
          if (items.isEmpty) return const ZyEmpty('还没有库存记录');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const ZyDivider(),
                _inventoryRow(context, store, items[i]),
              ],
            ],
          );
        },
      ),
    ],
  );
}

Widget _inventoryRow(BuildContext context, Store store, InventoryItem it) {
  final pd = store.predictedDays(it);
  final daysText = pd == null ? '暂无预测' : '还能用 $pd 天';
  final out = it.qty <= 0;
  return ZyRow(
    title: '${it.name}（${_fmtQty(it.qty)}${it.unit}）',
    value: daysText,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          // qty==0 置灰不可点（提示「已用完，去补充」）
          onTap: out ? null : () => _showConsumeSheet(context, store, it),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: out ? Zy.tint2 : Zy.tint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              out ? '已用完，去补充' : '记录消耗',
              style: zyText(12, color: out ? Zy.weak : Zy.brandDeep, weight: 600),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () {
            if (it.link.trim().isEmpty) {
              zyToast(context, '未设置订单链接');
            } else {
              zyToast(context, '${it.platformName}：内测版暂不支持跳转');
            }
          },
          child: Text('去补充', style: zyText(12, color: Zy.brandDeep, weight: 600)),
        ),
      ],
    ),
    onTap: () => showInventoryEditSheet(context, store, it),
  );
}

/// P-17 行内「记录消耗」小输入面板 → [Store.consumeInventory]（Store 已防负/不足）。
Future<void> _showConsumeSheet(BuildContext context, Store store, InventoryItem it) async {
  final qty = TextEditingController();
  final qtyFocus = FocusNode();
  var sheetCtx = context;
  await ZySheet.show(
    context,
    title: '记录消耗',
    primaryLabel: '确定',
    onPrimary: () {
      final d = double.tryParse(qty.text.trim());
      if (d == null || d <= 0) {
        zyToast(context, '请填写正确的消耗数量');
        FocusScope.of(sheetCtx).requestFocus(qtyFocus);
        return;
      }
      if (d > it.qty) {
        zyToast(context, '库存不足，无法记录');
        FocusScope.of(sheetCtx).requestFocus(qtyFocus);
        return;
      }
      store.consumeInventory(it.id, d);
      Navigator.of(context).pop();
      zyToast(context, '已记录消耗');
    },
    children: [
      Builder(builder: (c) {
        sheetCtx = c;
        return Focus(
          focusNode: qtyFocus,
          child: ZyField(
            label: '消耗数量',
            hint: '例如：30',
            controller: qty,
            keyboardType: TextInputType.number,
          ),
        );
      }),
    ],
  );
  // 控制器/焦点节点不主动 dispose：showModalBottomSheet 的 future 在退场动画结束前
  // 即完成，提前 dispose 会让退出中的 TextField 复用已销毁的 TextEditingController。
}

// ---------------- P-18 新增消耗品 ----------------

/// P-18 新增消耗品：名称*/单位*/当前数量*（数字）/日均消耗量（选填数字）/订单链接（选填，[InventoryItem.validLink]）。
/// 提交 → [Store.addInventory]；必填缺失或非法时不关面板、toast 指明字段并 FocusScope 定位。
Future<void> showAddInventorySheet(BuildContext context, Store store) async {
  final name = TextEditingController();
  final unit = TextEditingController();
  final qty = TextEditingController();
  final daily = TextEditingController();
  final link = TextEditingController();
  final nameFocus = FocusNode();
  final unitFocus = FocusNode();
  final qtyFocus = FocusNode();
  final dailyFocus = FocusNode();
  final linkFocus = FocusNode();
  var sheetCtx = context;

  void fail(String msg, FocusNode node) {
    zyToast(context, msg);
    // ZyField 未暴露 FocusNode，外层 Focus 包裹后交由 FocusScope 定位到错误字段
    FocusScope.of(sheetCtx).requestFocus(node);
  }

  await ZySheet.show(
    context,
    title: '新增消耗品',
    primaryLabel: '保存',
    onPrimary: () {
      final nameText = name.text.trim();
      if (nameText.isEmpty) {
        fail('请填写名称', nameFocus);
        return;
      }
      final unitText = unit.text.trim();
      if (unitText.isEmpty) {
        fail('请填写单位', unitFocus);
        return;
      }
      final q = double.tryParse(qty.text.trim());
      if (q == null || q < 0) {
        fail('请填写正确的当前数量', qtyFocus);
        return;
      }
      final dailyText = daily.text.trim();
      double d = 0;
      if (dailyText.isNotEmpty) {
        final parsed = double.tryParse(dailyText);
        if (parsed == null || parsed < 0) {
          fail('日均消耗量需为数字', dailyFocus);
          return;
        }
        d = parsed;
      }
      final linkText = link.text.trim();
      if (!InventoryItem.validLink(linkText)) {
        fail('订单链接格式不正确', linkFocus);
        return;
      }
      store.addInventory(nameText, unitText, q, d, link: linkText);
      Navigator.of(context).pop();
      zyToast(context, '已添加消耗品');
    },
    children: [
      Builder(builder: (c) {
        sheetCtx = c;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Focus(
              focusNode: nameFocus,
              child: ZyField(label: '名称', hint: '例如：猫砂', controller: name),
            ),
            Focus(
              focusNode: unitFocus,
              child: ZyField(label: '单位', hint: '例如：L', controller: unit),
            ),
            Focus(
              focusNode: qtyFocus,
              child: ZyField(
                label: '当前数量',
                hint: '例如：6',
                controller: qty,
                keyboardType: TextInputType.number,
              ),
            ),
            Focus(
              focusNode: dailyFocus,
              child: ZyField(
                label: '日均消耗量（选填）',
                hint: '例如：0.6',
                controller: daily,
                keyboardType: TextInputType.number,
              ),
            ),
            Focus(
              focusNode: linkFocus,
              child: ZyField(
                label: '订单链接（选填）',
                hint: 'https://…',
                controller: link,
                keyboardType: TextInputType.url,
              ),
            ),
          ],
        );
      }),
    ],
  );
}

// ---------------- P-19 消耗品编辑 ----------------

/// P-19 消耗品编辑：同 P-18 字段预填；有链接时显示平台名（[InventoryItem.platformName]）；
/// 「删除」次按钮二次确认 → [Store.removeInventoryItem]；保存 → [Store.updateInventoryItem]。
Future<void> showInventoryEditSheet(BuildContext context, Store store, InventoryItem it) async {
  final name = TextEditingController(text: it.name);
  final unit = TextEditingController(text: it.unit);
  final qty = TextEditingController(text: _fmtQty(it.qty));
  final daily = TextEditingController(text: _fmtQty(it.dailyUse));
  final link = TextEditingController(text: it.link);
  final nameFocus = FocusNode();
  final unitFocus = FocusNode();
  final qtyFocus = FocusNode();
  final dailyFocus = FocusNode();
  final linkFocus = FocusNode();
  var sheetCtx = context;

  void fail(String msg, FocusNode node) {
    zyToast(context, msg);
    FocusScope.of(sheetCtx).requestFocus(node);
  }

  await ZySheet.show(
    context,
    title: '编辑消耗品',
    primaryLabel: '保存',
    onPrimary: () {
      final nameText = name.text.trim();
      if (nameText.isEmpty) {
        fail('请填写名称', nameFocus);
        return;
      }
      final unitText = unit.text.trim();
      if (unitText.isEmpty) {
        fail('请填写单位', unitFocus);
        return;
      }
      final q = double.tryParse(qty.text.trim());
      if (q == null || q < 0) {
        fail('请填写正确的当前数量', qtyFocus);
        return;
      }
      final dailyText = daily.text.trim();
      double d = 0;
      if (dailyText.isNotEmpty) {
        final parsed = double.tryParse(dailyText);
        if (parsed == null || parsed < 0) {
          fail('日均消耗量需为数字', dailyFocus);
          return;
        }
        d = parsed;
      }
      final linkText = link.text.trim();
      if (!InventoryItem.validLink(linkText)) {
        fail('订单链接格式不正确', linkFocus);
        return;
      }
      store.updateInventoryItem(it.id, name: nameText, unit: unitText, qty: q, dailyUse: d, link: linkText);
      Navigator.of(context).pop();
      zyToast(context, '已保存');
    },
    secondaryLabel: '删除',
    onSecondary: () {
      // 二次确认（模式 B 居中弹层）
      ZyDialog.show(
        context,
        title: '删除消耗品',
        message: '删除后不可恢复，确定删除「${it.name}」吗？',
        primaryLabel: '删除',
        onPrimary: () {
          store.removeInventoryItem(it.id);
          Navigator.of(context).pop(); // 关闭确认弹层
          Navigator.of(context).pop(); // 关闭编辑面板
          zyToast(context, '已删除');
        },
        secondaryLabel: '取消',
        onSecondary: () => Navigator.of(context).pop(),
      );
    },
    children: [
      Builder(builder: (c) {
        sheetCtx = c;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (it.link.trim().isNotEmpty) ...[
              Text('订单平台：${it.platformName}', style: zyText(12, color: Zy.weak)),
              const SizedBox(height: 10),
            ],
            Focus(
              focusNode: nameFocus,
              child: ZyField(label: '名称', hint: '例如：猫砂', controller: name),
            ),
            Focus(
              focusNode: unitFocus,
              child: ZyField(label: '单位', hint: '例如：L', controller: unit),
            ),
            Focus(
              focusNode: qtyFocus,
              child: ZyField(
                label: '当前数量',
                hint: '例如：6',
                controller: qty,
                keyboardType: TextInputType.number,
              ),
            ),
            Focus(
              focusNode: dailyFocus,
              child: ZyField(
                label: '日均消耗量（选填）',
                hint: '例如：0.6',
                controller: daily,
                keyboardType: TextInputType.number,
              ),
            ),
            Focus(
              focusNode: linkFocus,
              child: ZyField(
                label: '订单链接（选填）',
                hint: 'https://…',
                controller: link,
                keyboardType: TextInputType.url,
              ),
            ),
          ],
        );
      }),
    ],
  );
}

// ---------------- P-20 消息提醒列表 ----------------

/// P-20 消息提醒：本地生成提醒列表（库存预测 ≤5 天的消耗品 + 今日/逾期未完成待办各一条），
/// ZyRow 展示标题 + 时间文案，空态 [ZyEmpty('暂无新消息')]。
Future<void> showMessageSheet(BuildContext context, Store store) async {
  // H-02：打开消息面板即标记已读（首页铃铛红点随之消失）
  store.markMessagesSeen();
  final msgs = store.buildMessages();
  final rows = <Widget>[];
  for (final m in msgs) {
    rows.add(ZyRow(
      title: m.title,
      value: m.sub,
      onTap: () {
        Navigator.of(context).pop();
        if (m.kind == 'inventory') {
          final it = store.inventory.where((e) => e.id == m.refId).toList();
          if (it.isNotEmpty) showInventoryEditSheet(context, store, it.first);
        } else {
          PanelRouter.open(context, store, 'P-02');
        }
      },
    ));
  }
  await ZySheet.show(
    context,
    title: '消息提醒',
    children: [
      if (rows.isEmpty) const ZyEmpty('暂无新消息'),
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0) const ZyDivider(),
        rows[i],
      ],
    ],
  );
}

// ---------------- P-22 协议全文 ----------------

/// P-22 协议全文（只读）：[which] 为「用户协议」或「隐私政策」。
/// 页首标注「占位稿，以正式发布版为准（T-8）」，正文为占位骨架六节。
Future<void> showAgreementSheet(BuildContext context, Store store, {required String which}) async {
  Widget section(String title, String body) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: zyText(14, weight: 600)),
          const SizedBox(height: 6),
          Text(body, style: zyText(13, color: Zy.sub, height: 1.6)),
          const SizedBox(height: 14),
        ],
      );

  await ZySheet.show(
    context,
    title: which,
    children: [
      Text('占位稿，以正式发布版为准（T-8）', style: zyText(12, color: Zy.weak)),
      const SizedBox(height: 14),
      section('概述', '本《$which》为内测占位稿，约定你与爪印日记之间关于本产品使用的权利与义务，正式条款以发布版为准。'),
      section('信息收集', '我们仅在提供服务所需范围内收集必要信息（如账号资料、宠物与消耗品记录），具体清单以正式发布版为准。'),
      section('信息使用', '收集的信息仅用于产品功能运转、体验优化与安全保障，不会用于与服务无关的其他目的。'),
      section('数据存储', '内测版本数据全部保存在本机；云端同步能力上线后，存储位置与保护措施将另行说明。'),
      section('用户权利', '你可以查阅、更正、导出与删除个人信息，相关入口见「隐私与数据」；注销账号将清空本机数据。'),
      section('联系方式', '对本《$which》有疑问或意见，可通过 support@zhuayin.app 与我们联系。'),
    ],
  );
}

// ---------------- 注册 ----------------

/// 登录页协议文案入口（P-22 前置选择）：两份全文各一入口。
Future<void> showAgreementPickerSheet(BuildContext context, Store store) async {
  await ZySheet.show(
    context,
    title: '协议与政策',
    children: [
      ZyRow(
        title: '《用户协议》',
        onTap: () {
          Navigator.of(context).pop();
          showAgreementSheet(context, store, which: '用户协议');
        },
      ),
      const ZyDivider(),
      ZyRow(
        title: '《隐私政策》',
        onTap: () {
          Navigator.of(context).pop();
          showAgreementSheet(context, store, which: '隐私政策');
        },
      ),
    ],
  );
}

/// 注册库存域面板（P-18/P-19 由 P-17 列表内部调用；P-22 带参不进注册表）。
void registerInventoryPanels() => PanelRouter.register({'P-17': showInventorySheet, 'P-20': showMessageSheet});
