import 'package:flutter/material.dart';
import 'panels.dart';
import 'store.dart';

/// 派生面板集合：全部复用设计稿 star-msg 底部面板 / star-lit 居中弹层的骨架，
/// 颜色、圆角、阴影、字号统一走 [Zy] 令牌。

class ZyChips extends StatelessWidget {
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;
  const ZyChips({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: options.map((o) {
          final sel = o == value;
          return GestureDetector(
            onTap: () => onChanged(o),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: sel ? Zy.brand : Zy.tint2,
                borderRadius: BorderRadius.circular(Zy.rInput),
              ),
              child: Text(o, style: zyText(13, color: sel ? Colors.white : Zy.sub, weight: sel ? 600 : 400)),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class ZyRow extends StatelessWidget {
  final String title;
  final String? value;
  final VoidCallback? onTap;
  final Widget? trailing;
  const ZyRow({super.key, required this.title, this.value, this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(child: Text(title, style: zyText(14))),
            if (value != null) Text(value!, style: zyText(13, color: Zy.weak)),
            if (trailing != null) trailing!,
            if (onTap != null) ...[
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right_rounded, size: 18, color: Zy.weak),
            ],
          ],
        ),
      ),
    );
  }
}

class ZyDivider extends StatelessWidget {
  const ZyDivider({super.key});
  @override
  Widget build(BuildContext context) => const Divider(height: 1, thickness: 1, color: Zy.line);
}

class ZyEmpty extends StatelessWidget {
  final String text;
  const ZyEmpty(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(text, textAlign: TextAlign.center, style: zyText(13, color: Zy.weak)),
      );
}

// ---------------- 待办 ----------------

Future<void> showAddTodoSheet(BuildContext context, Store store) async {
  final title = TextEditingController();
  final time = TextEditingController(text: '今天 18:00');
  await ZySheet.show(
    context,
    title: '添加待办',
    primaryLabel: '保存',
    onPrimary: () {
      if (title.text.trim().isEmpty) {
        zyToast(context, '请填写待办内容');
        return;
      }
      store.addTodo(title.text.trim(), time.text.trim().isEmpty ? '今天 18:00' : time.text.trim());
      Navigator.of(context).pop();
      zyToast(context, '已添加待办');
    },
    children: [
      ZyField(label: '待办内容', hint: '例如：洗澡、喂食、驱虫', controller: title),
      ZyField(label: '时间', hint: '今天 18:00', controller: time),
    ],
  );
}

Future<void> showTodoListSheet(BuildContext context, Store store) async {
  await ZySheet.show(
    context,
    title: '全部待办',
    children: [
      if (store.todos.isEmpty) const ZyEmpty('还没有待办'),
      ...store.todos.map((t) => ZyRow(
            title: t.title,
            value: '${t.petName} · ${t.time}${t.done ? ' · 已完成' : (t.overdue ? ' · 已逾期' : '')}',
            trailing: Icon(
              t.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: t.done ? Zy.brand : Zy.weak,
            ),
            onTap: () => store.toggleTodo(t.id),
          )),
      const SizedBox(height: 8),
      ZyButton(
        label: '添加待办',
        secondary: true,
        height: 44,
        onTap: () {
          Navigator.of(context).pop();
          showAddTodoSheet(context, store);
        },
      ),
    ],
  );
}

// ---------------- 记录 ----------------

Future<void> showAddRecordSheet(BuildContext context, Store store) async {
  const cats = ['散步', '洗护', '饮食', '就医'];
  var cat = cats.first;
  final title = TextEditingController();
  final detail = TextEditingController();
  await ZySheet.show(
    context,
    title: '添加记录',
    primaryLabel: '保存',
    onPrimary: () {
      if (title.text.trim().isEmpty) {
        zyToast(context, '请填写记录标题');
        return;
      }
      store.addRecord(cat, title.text.trim(), detail.text.trim());
      Navigator.of(context).pop();
      zyToast(context, '已添加记录');
    },
    children: [
      Text('类型', style: zyText(12, color: Zy.sub)),
      const SizedBox(height: 6),
      StatefulBuilder(builder: (ctx, set) => ZyChips(options: cats, value: cat, onChanged: (v) => set(() => cat = v))),
      ZyField(label: '标题', hint: '例如：傍晚散步 · 30 分钟', controller: title),
      ZyField(label: '详情（选填）', hint: '例如：静安公园，遇到两只柯基', controller: detail, maxLines: 2),
    ],
  );
}

Future<void> showRecordFilterSheet(BuildContext context, Store store) async {
  const cats = ['全部类型', '散步', '洗护', '饮食', '就医'];
  await ZySheet.show(
    context,
    title: '筛选记录',
    children: [
      ...cats.map((c) => ZyRow(
            title: c,
            trailing: Icon(
              c == '全部类型' ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: c == '全部类型' ? Zy.brand : Zy.weak,
            ),
            onTap: () {
              Navigator.of(context).pop();
              zyToast(context, '已筛选：$c');
            },
          )),
    ],
  );
}

// ---------------- 账单 ----------------

Future<void> showAddBillSheet(BuildContext context, Store store) async {
  const cats = ['粮食', '医疗', '用品'];
  var cat = cats.first;
  final title = TextEditingController();
  final amount = TextEditingController();
  await ZySheet.show(
    context,
    title: '记一笔',
    primaryLabel: '保存',
    onPrimary: () {
      final v = double.tryParse(amount.text.trim());
      if (title.text.trim().isEmpty || v == null || v <= 0) {
        zyToast(context, '请填写名称与金额');
        return;
      }
      store.addBill(title.text.trim(), cat, (v * 100).round());
      Navigator.of(context).pop();
      zyToast(context, '已记一笔');
    },
    children: [
      Text('分类', style: zyText(12, color: Zy.sub)),
      const SizedBox(height: 6),
      StatefulBuilder(builder: (ctx, set) => ZyChips(options: cats, value: cat, onChanged: (v) => set(() => cat = v))),
      ZyField(label: '名称', hint: '例如：进口猫粮 2kg', controller: title),
      ZyField(label: '金额', hint: '例如：268', controller: amount, keyboardType: TextInputType.number),
    ],
  );
}

Future<void> showBillListSheet(BuildContext context, Store store) async {
  await ZySheet.show(
    context,
    title: '全部账单',
    children: [
      ...store.bills.take(30).map((b) => ZyRow(
            title: b.title,
            value: '${monthDay(b.date)} · ${b.category} · -¥ ${Store.money(b.amount, decimals: false)}',
          )),
      const SizedBox(height: 8),
      ZyButton(
        label: '记一笔',
        secondary: true,
        height: 44,
        onTap: () {
          Navigator.of(context).pop();
          showAddBillSheet(context, store);
        },
      ),
    ],
  );
}

// ---------------- 萌宠 ----------------

Future<void> showAddPetSheet(BuildContext context, Store store) async {
  final name = TextEditingController();
  final breed = TextEditingController();
  final age = TextEditingController();
  final weight = TextEditingController();
  await ZySheet.show(
    context,
    title: '添加萌宠',
    primaryLabel: '保存',
    onPrimary: () {
      if (name.text.trim().isEmpty) {
        zyToast(context, '请填写名字');
        return;
      }
      store.addPet(
        name.text.trim(),
        breed.text.trim().isEmpty ? '中华田园猫' : breed.text.trim(),
        age.text.trim().isEmpty ? '1岁' : age.text.trim(),
        weight.text.trim().isEmpty ? '3.0kg' : weight.text.trim(),
      );
      Navigator.of(context).pop();
      zyToast(context, '已添加萌宠');
    },
    children: [
      ZyField(label: '名字', hint: '例如：豆豆', controller: name),
      ZyField(label: '品种', hint: '例如：英短', controller: breed),
      ZyField(label: '年龄', hint: '例如：2岁', controller: age),
      ZyField(label: '体重', hint: '例如：4.6kg', controller: weight),
    ],
  );
}

Future<void> showPetManageSheet(BuildContext context, Store store) async {
  await ZySheet.show(
    context,
    title: '管理萌宠',
    children: [
      ...store.pets.map((p) => ZyRow(title: p.name, value: '${p.breed} · ${p.age} · ${p.weight}')),
      const SizedBox(height: 8),
      ZyButton(
        label: '添加萌宠',
        secondary: true,
        height: 44,
        onTap: () {
          Navigator.of(context).pop();
          showAddPetSheet(context, store);
        },
      ),
    ],
  );
}

Future<void> showMoodSheet(BuildContext context, Store store) async {
  const moods = ['心情不错', '很兴奋', '有点蔫', '需要关注'];
  await ZySheet.show(
    context,
    title: '今天的心情',
    children: [
      ...moods.map((m) => ZyRow(
            title: m,
            trailing: Icon(
              m == store.mood ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: m == store.mood ? Zy.brand : Zy.weak,
            ),
            onTap: () {
              store.setMood(m);
              Navigator.of(context).pop();
            },
          )),
    ],
  );
}

Future<void> showProfileSheet(BuildContext context, Store store) async {
  final nick = TextEditingController(text: store.nickname);
  final city = TextEditingController(text: store.city);
  await ZySheet.show(
    context,
    title: '编辑资料',
    primaryLabel: '保存',
    onPrimary: () {
      if (nick.text.trim().isEmpty) {
        zyToast(context, '昵称不能为空');
        return;
      }
      store.setProfile(nick.text.trim(), city.text.trim());
      Navigator.of(context).pop();
      zyToast(context, '资料已更新');
    },
    children: [
      ZyField(label: '昵称', controller: nick),
      ZyField(label: '所在城市', controller: city),
    ],
  );
}

// ---------------- 库存 ----------------

Future<void> showInventorySheet(BuildContext context, Store store) async {
  final name = TextEditingController();
  final qty = TextEditingController();
  final daily = TextEditingController();
  await ZySheet.show(
    context,
    title: '库存提示',
    children: [
      ...store.inventory.map((it) => ZyRow(
            title: '${it.name}（${it.qty.toStringAsFixed(1)}${it.unit}）',
            value: it.daysLeft >= 0 ? '还能用 ${it.daysLeft} 天' : '未设置日均消耗',
            trailing: GestureDetector(
              onTap: () {
                store.restock(it.id, it.dailyUse * 7);
                zyToast(context, '已补货一周用量');
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: Zy.tint, borderRadius: BorderRadius.circular(10)),
                child: Text('补货', style: zyText(12, color: Zy.brandDeep, weight: 600)),
              ),
            ),
          )),
      const ZyDivider(),
      const SizedBox(height: 12),
      Text('新增一项', style: zyText(13, weight: 600)),
      const SizedBox(height: 10),
      ZyField(label: '名称', hint: '例如：猫砂', controller: name),
      ZyField(label: '当前数量', hint: '例如：6', controller: qty, keyboardType: TextInputType.number),
      ZyField(label: '日均消耗', hint: '例如：0.6', controller: daily, keyboardType: TextInputType.number),
      ZyButton(
        label: '添加库存项',
        secondary: true,
        height: 44,
        onTap: () {
          final q = double.tryParse(qty.text.trim());
          final d = double.tryParse(daily.text.trim());
          if (name.text.trim().isEmpty || q == null || d == null) {
            zyToast(context, '请填写名称、数量与日均消耗');
            return;
          }
          store.addInventory(name.text.trim(), '份', q, d);
          name.clear();
          qty.clear();
          daily.clear();
          zyToast(context, '已添加库存项');
        },
      ),
    ],
  );
}

// ---------------- 信息类面板 ----------------

Future<void> showMessageSheet(BuildContext context) async {
  await ZySheet.show(
    context,
    title: '消息提醒',
    children: const [
      ZyRow(title: '库存提醒', value: '猫粮还能吃 3 天'),
      ZyDivider(),
      ZyRow(title: '待办逾期', value: '洗澡 · 昨天 15:00'),
      ZyDivider(),
      ZyRow(title: '系统通知', value: '内测版本 v0.1'),
    ],
  );
}

Future<void> showDietSheet(BuildContext context, Store store) async {
  final pet = store.pets.isNotEmpty ? store.pets.first : null;
  await ZySheet.show(
    context,
    title: '饮食搭配',
    children: [
      ZyRow(title: '当前宠物', value: pet == null ? '未添加' : '${pet.name} · ${pet.weight}'),
      const ZyDivider(),
      const ZyRow(title: '建议喂食频次', value: '每日 2–3 次'),
      const ZyDivider(),
      const ZyRow(title: '换粮建议', value: '7 天渐进换粮法'),
      const ZyDivider(),
      const ZyRow(title: '饮水', value: '每日 40–60ml / kg'),
      const SizedBox(height: 6),
      Text('以上为通用建议，具体请以宠物医院指导为准。', style: zyText(12, color: Zy.weak, height: 1.5)),
    ],
  );
}

Future<void> showHealthSheet(BuildContext context, Store store) async {
  final pet = store.pets.isNotEmpty ? store.pets.first : null;
  await ZySheet.show(
    context,
    title: '健康档案',
    children: [
      ZyRow(title: '体重', value: pet?.weight ?? '未记录'),
      const ZyDivider(),
      ZyRow(title: '年龄', value: pet?.age ?? '未记录'),
      const ZyDivider(),
      ZyRow(title: '品种', value: pet?.breed ?? '未记录'),
      const ZyDivider(),
      const ZyRow(title: '疫苗', value: '年度加强 · 已完成'),
      const ZyDivider(),
      const ZyRow(title: '驱虫', value: '每月一次 · 已完成'),
      const SizedBox(height: 6),
      Text('内测版本仅展示基础档案，详细健康记录将在后续版本开放。', style: zyText(12, color: Zy.weak, height: 1.5)),
    ],
  );
}

Future<void> showSettingsSheet(BuildContext context, Store store, String kind) async {
  switch (kind) {
    case '智能提醒':
      await ZySheet.show(
        context,
        title: '智能提醒',
        children: const [
          ZyRow(title: '待办提醒', value: '开启'),
          ZyDivider(),
          ZyRow(title: '库存提醒', value: '开启'),
          ZyDivider(),
          ZyRow(title: '每日陪伴提醒', value: '20:00'),
        ],
      );
      break;
    case '多人共养':
      await ZySheet.show(
        context,
        title: '多人共养',
        children: [
          const ZyRow(title: '当前成员', value: '仅自己'),
          const ZyDivider(),
          const SizedBox(height: 12),
          Text('邀请家人共同记录宠物日常，需要联网账号支持，将在后续版本开放。',
              style: zyText(13, color: Zy.sub, height: 1.6)),
        ],
      );
      break;
    case '隐私与数据':
      await ZySheet.show(
        context,
        title: '隐私与数据',
        primaryLabel: '导出本地数据',
        onPrimary: () {
          Navigator.of(context).pop();
          zyToast(context, '已生成同步载荷（${store.toSyncPayload().length} 类数据）');
        },
        secondaryLabel: '退出登录',
        onSecondary: () {
          store.logout();
          Navigator.of(context).pop();
        },
        children: [
          Text('内测版本的数据全部保存在本机，不会上传服务器。', style: zyText(13, color: Zy.sub, height: 1.6)),
          const SizedBox(height: 10),
          Text('《隐私政策》全文待补充（T-8）。', style: zyText(12, color: Zy.weak, height: 1.5)),
        ],
      );
      break;
    default:
      await ZySheet.show(
        context,
        title: '帮助与反馈',
        children: [
          const ZyRow(title: '常见问题', value: '换粮、驱虫、疫苗'),
          const ZyDivider(),
          const ZyRow(title: '联系客服', value: 'support@zhuayin.app'),
          const ZyDivider(),
          const ZyRow(title: '当前版本', value: 'v0.1 内测'),
        ],
      );
  }
}
