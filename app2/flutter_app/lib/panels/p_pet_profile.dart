import 'package:flutter/material.dart';

import '../actions.dart' show ZyDivider, ZyEmpty, ZyRow;
import '../panels.dart';
import '../store.dart';
import 'panel_router.dart';

/// 宠物与资料域派生面板（T3）：P-09 / P-10 / P-15 / P-16 / P-21。
/// 骨架一律 [ZySheet]（模式 A）/ [ZyDialog]（模式 B），字段只用 [ZyField] 与 [ZyRow]；
/// 必填缺失时面板不关闭、zyToast 指明字段并把焦点定位到出错输入框（H-10②）。

/// 出生日期文本（YYYY-MM-DD）解析，失败返回 null。
DateTime? _parseBirthday(String raw) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(raw.trim());
  if (m == null) return null;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  final dt = DateTime(y, mo, d);
  // DateTime 会把越界日期进位（如 2024-02-31 → 03-02），回读不一致即非法。
  if (dt.year != y || dt.month != mo || dt.day != d) return null;
  return dt;
}

String _formatBirthday(DateTime d) => '${d.year}-${Store.two(d.month)}-${Store.two(d.day)}';

/// 焦点定位到 [key] 包裹的输入框（ZyField 未暴露 focusNode，下探到其 EditableText 的焦点节点）。
/// FocusScope 必须取输入框自身 context 的最近作用域（面板路由内），否则跨作用域 requestFocus 会断言失败。
void _focusField(GlobalKey key) {
  final element = key.currentContext;
  if (element is! Element) return;
  EditableTextState? state;
  void visit(Element e) {
    if (state != null) return;
    final s = e is StatefulElement ? e.state : null;
    if (s is EditableTextState) {
      state = s;
      return;
    }
    e.visitChildren(visit);
  }

  visit(element);
  final node = state?.widget.focusNode;
  if (node != null) FocusScope.of(element).requestFocus(node);
}

/// P-09 添加萌宠：名称*、品种*、出生日期*（YYYY-MM-DD）、体重（选填）、头像占位。
/// `store.addPet` 的 age 参数传空串，年龄由 birthday 自动计算；首只自动默认由 Store 保证。
Future<void> showAddPetSheet(BuildContext context, Store store) async {
  final name = TextEditingController();
  final breed = TextEditingController();
  final birthday = TextEditingController();
  final weight = TextEditingController();
  final nameKey = GlobalKey();
  final breedKey = GlobalKey();
  final birthdayKey = GlobalKey();
  await ZySheet.show(
    context,
    title: '添加萌宠',
    primaryLabel: '保存',
    onPrimary: () {
      if (name.text.trim().isEmpty) {
        zyToast(context, '请填写名称');
        _focusField(nameKey);
        return;
      }
      if (breed.text.trim().isEmpty) {
        zyToast(context, '请填写品种');
        _focusField(breedKey);
        return;
      }
      final raw = birthday.text.trim();
      final dt = raw.isEmpty ? null : _parseBirthday(raw);
      if (dt == null) {
        zyToast(context, raw.isEmpty ? '请填写出生日期' : '出生日期格式应为 YYYY-MM-DD');
        _focusField(birthdayKey);
        return;
      }
      store.addPet(name.text.trim(), breed.text.trim(), '', weight.text.trim(), birthday: dt);
      Navigator.of(context).pop();
      zyToast(context, '已添加萌宠');
    },
    children: [
      KeyedSubtree(key: nameKey, child: ZyField(label: '名称*', hint: '例如：豆豆', controller: name)),
      KeyedSubtree(key: breedKey, child: ZyField(label: '品种*', hint: '例如：英短', controller: breed)),
      KeyedSubtree(key: birthdayKey, child: ZyField(label: '出生日期*', hint: 'YYYY-MM-DD', controller: birthday)),
      ZyField(label: '体重', hint: '选填，例如：4.6kg', controller: weight),
      const ZyRow(title: '头像', value: '内测版暂不支持上传'),
    ],
  );
}

/// P-21 宠物资料编辑：同 P-09 字段并预填当前值，提交 `store.updatePet`。
/// 首页宠物状态卡与 P-10「编辑」共用。
Future<void> showPetEditSheet(BuildContext context, Store store, Pet pet) async {
  final name = TextEditingController(text: pet.name);
  final breed = TextEditingController(text: pet.breed);
  final birthday = TextEditingController(text: pet.birthday == null ? '' : _formatBirthday(pet.birthday!));
  final weight = TextEditingController(text: pet.weight);
  final nameKey = GlobalKey();
  final breedKey = GlobalKey();
  final birthdayKey = GlobalKey();
  await ZySheet.show(
    context,
    title: '编辑萌宠',
    primaryLabel: '保存',
    onPrimary: () {
      if (name.text.trim().isEmpty) {
        zyToast(context, '请填写名称');
        _focusField(nameKey);
        return;
      }
      if (breed.text.trim().isEmpty) {
        zyToast(context, '请填写品种');
        _focusField(breedKey);
        return;
      }
      final raw = birthday.text.trim();
      final dt = raw.isEmpty ? null : _parseBirthday(raw);
      if (dt == null) {
        zyToast(context, raw.isEmpty ? '请填写出生日期' : '出生日期格式应为 YYYY-MM-DD');
        _focusField(birthdayKey);
        return;
      }
      store.updatePet(
        pet.id,
        name: name.text.trim(),
        breed: breed.text.trim(),
        weight: weight.text.trim(),
        birthday: dt,
      );
      Navigator.of(context).pop();
      zyToast(context, '萌宠资料已更新');
    },
    children: [
      KeyedSubtree(key: nameKey, child: ZyField(label: '名称*', hint: '例如：豆豆', controller: name)),
      KeyedSubtree(key: breedKey, child: ZyField(label: '品种*', hint: '例如：英短', controller: breed)),
      KeyedSubtree(key: birthdayKey, child: ZyField(label: '出生日期*', hint: 'YYYY-MM-DD', controller: birthday)),
      ZyField(label: '体重', hint: '选填，例如：4.6kg', controller: weight),
      const ZyRow(title: '头像', value: '内测版暂不支持上传'),
    ],
  );
}

/// P-10 删除确认：ZyDialog 二次确认后 `store.removePet`；最后一只由 Store 兜底，这里直接 Toast 拦下。
void _confirmDeletePet(BuildContext context, Store store, Pet pet) {
  if (store.pets.length <= 1) {
    zyToast(context, '最后一只萌宠不可删除');
    return;
  }
  ZyDialog.show(
    context,
    title: '删除萌宠',
    message: '确定删除「${pet.name}」吗？',
    primaryLabel: '删除',
    onPrimary: () {
      Navigator.of(context).pop();
      store.removePet(pet.id);
      zyToast(context, '已删除');
    },
    secondaryLabel: '取消',
    onSecondary: () => Navigator.of(context).pop(),
  );
}

/// P-10 萌宠管理：列表（名称 / 品种·ageLabel / 体重），每行「编辑 / 设为默认 / 删除」，底部可再添加。
Future<void> showPetManageSheet(BuildContext context, Store store) async {
  await ZySheet.show(
    context,
    title: '管理萌宠',
    children: [
      ListenableBuilder(
        listenable: store,
        builder: (ctx, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (store.pets.isEmpty) const ZyEmpty('还没有萌宠'),
            for (final p in store.pets) ...[
              ZyRow(title: p.name, value: '${p.breed} · ${p.ageLabel} · ${p.weight}'),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: ZyButton(
                        label: '编辑',
                        secondary: true,
                        height: 32,
                        onTap: () => showPetEditSheet(context, store, p),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ZyButton(
                        label: '设为默认',
                        secondary: true,
                        height: 32,
                        onTap: () {
                          store.switchDefaultPet(p.id);
                          zyToast(context, '已设为默认');
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ZyButton(
                        label: '删除',
                        secondary: true,
                        height: 32,
                        onTap: () => _confirmDeletePet(context, store, p),
                      ),
                    ),
                  ],
                ),
              ),
              const ZyDivider(),
            ],
          ],
        ),
      ),
      const SizedBox(height: 8),
      ZyButton(
        label: '添加萌宠',
        secondary: true,
        height: 44,
        onTap: () => showAddPetSheet(context, store),
      ),
    ],
  );
}

/// P-15 帮助与反馈：FAQ 占位 3 条 + 反馈输入框*，提交留痕 `store.addFeedback`。
Future<void> showHelpSheet(BuildContext context, Store store) async {
  final feedback = TextEditingController();
  final feedbackKey = GlobalKey();
  await ZySheet.show(
    context,
    title: '帮助与反馈',
    primaryLabel: '提交',
    onPrimary: () {
      final text = feedback.text.trim();
      if (text.isEmpty) {
        zyToast(context, '请填写反馈内容');
        _focusField(feedbackKey);
        return;
      }
      store.addFeedback(text);
      Navigator.of(context).pop();
      zyToast(context, '感谢反馈');
    },
    children: [
      Text('常见问题', style: zyText(13, weight: 600)),
      const SizedBox(height: 4),
      const ZyRow(title: '换粮注意事项'),
      const ZyDivider(),
      const ZyRow(title: '如何记录驱虫'),
      const ZyDivider(),
      const ZyRow(title: '数据会丢失吗'),
      const SizedBox(height: 12),
      KeyedSubtree(
        key: feedbackKey,
        child: ZyField(label: '反馈内容*', hint: '说说你的建议或遇到的问题', controller: feedback, maxLines: 3),
      ),
    ],
  );
}

/// P-16 编辑资料：昵称*、城市、头像占位，提交 `store.updateProfile`。
Future<void> showProfileSheet(BuildContext context, Store store) async {
  final nick = TextEditingController(text: store.nickname);
  final city = TextEditingController(text: store.city);
  final nickKey = GlobalKey();
  await ZySheet.show(
    context,
    title: '编辑资料',
    primaryLabel: '保存',
    onPrimary: () {
      if (nick.text.trim().isEmpty) {
        zyToast(context, '请填写昵称');
        _focusField(nickKey);
        return;
      }
      store.updateProfile(nickname: nick.text.trim(), city: city.text.trim());
      Navigator.of(context).pop();
      zyToast(context, '资料已更新');
    },
    children: [
      KeyedSubtree(key: nickKey, child: ZyField(label: '昵称*', controller: nick)),
      ZyField(label: '所在城市', controller: city),
      const ZyRow(title: '头像', value: '内测版暂不支持上传'),
    ],
  );
}

void registerPetProfilePanels() => PanelRouter.register({
      'P-09': showAddPetSheet,
      'P-10': showPetManageSheet,
      'P-15': showHelpSheet,
      'P-16': showProfileSheet,
    });
