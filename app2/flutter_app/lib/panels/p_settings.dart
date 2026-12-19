import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../actions.dart';
import '../panels.dart';
import '../store.dart';
import 'panel_router.dart';

/// 设置与隐私派生面板（P-11~P-14）。
/// 骨架只用 [ZySheet] / [ZyDialog]，表单只用 ZyField / ZyChips / ZyRow / Switch（平台组件染色）。

RegExp _hm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

bool _isHm(String s) => _hm.hasMatch(s.trim());

/// P-11 智能提醒设置：开关 / 提醒时间 / 提前天数 / 免打扰时段，保存走 [Store.updateReminderSettings]。
Future<void> showReminderSettingsSheet(BuildContext context, Store store) async {
  var enabled = store.remindEnabled;
  var days = store.remindAdvanceDays.toString();
  final timeCtrl = TextEditingController(text: store.remindTime);
  final dndStartCtrl = TextEditingController(text: store.dndStart);
  final dndEndCtrl = TextEditingController(text: store.dndEnd);
  final timeFocus = FocusNode();
  final dndStartFocus = FocusNode();
  final dndEndFocus = FocusNode();
  // 面板内作用域上下文（Builder 里回填），供 FocusScope 定位错误字段
  var sheetCtx = context;

  void fail(String msg, FocusNode node) {
    zyToast(context, msg);
    // ZyField 未暴露 FocusNode，外层 Focus 包裹后交由 FocusScope 定位到错误字段
    FocusScope.of(sheetCtx).requestFocus(node);
  }

  await ZySheet.show(
    context,
    title: '智能提醒',
    primaryLabel: '保存',
    onPrimary: () {
      final t = timeCtrl.text.trim();
      if (!_isHm(t)) {
        fail('请填写正确的提醒时间（HH:mm）', timeFocus);
        return;
      }
      final ds = dndStartCtrl.text.trim();
      if (!_isHm(ds)) {
        fail('请填写正确的免打扰起始时间（HH:mm）', dndStartFocus);
        return;
      }
      final de = dndEndCtrl.text.trim();
      if (!_isHm(de)) {
        fail('请填写正确的免打扰结束时间（HH:mm）', dndEndFocus);
        return;
      }
      store.updateReminderSettings(
        enabled: enabled,
        remindTime: t,
        advanceDays: int.parse(days),
        dndStart: ds,
        dndEnd: de,
      );
      Navigator.of(context).pop();
      zyToast(context, '已保存');
    },
    children: [
      Builder(builder: (c) {
        sheetCtx = c;
        return StatefulBuilder(builder: (ctx, set) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZyRow(
                title: '提醒开关',
                trailing: Switch(
                  value: enabled,
                  activeColor: Zy.brand,
                  onChanged: (v) => set(() => enabled = v),
                ),
              ),
              Focus(
                focusNode: timeFocus,
                child: ZyField(label: '提醒时间', hint: 'HH:mm', controller: timeCtrl, keyboardType: TextInputType.datetime),
              ),
              Text('提前天数', style: zyText(12, color: Zy.sub)),
              const SizedBox(height: 6),
              ZyChips(
                options: const ['1', '3', '7'],
                value: days,
                onChanged: (v) => set(() => days = v),
              ),
              Text('免打扰时段', style: zyText(12, color: Zy.sub)),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Focus(
                      focusNode: dndStartFocus,
                      child: ZyField(label: '起', hint: 'HH:mm', controller: dndStartCtrl, keyboardType: TextInputType.datetime),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Focus(
                      focusNode: dndEndFocus,
                      child: ZyField(label: '止', hint: 'HH:mm', controller: dndEndCtrl, keyboardType: TextInputType.datetime),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const ZyDivider(),
              // proto-16 通用规则：设置内提供「重播启动动画」入口
              ZyRow(
                title: '重播启动动画',
                value: '1.9s',
                onTap: () {
                  Navigator.of(context).pop();
                  Future.microtask(() {
                    if (context.mounted) PanelRouter.open(context, store, 'P-REPLAY');
                  });
                },
              ),
            ],
          );
        });
      }),
    ],
  );
}

/// P-12 隐私与数据：数据导出 → P-13，账号注销 → P-14，退出登录需二次确认。
Future<void> showPrivacySheet(BuildContext context, Store store) async {
  await ZySheet.show(
    context,
    title: '隐私与数据',
    children: [
      Text(
        '内测版本的数据全部保存在本机，不会上传服务器。',
        style: zyText(13, color: Zy.sub, height: 1.6),
      ),
      const SizedBox(height: 10),
      ZyRow(
        title: '数据导出',
        onTap: () {
          Navigator.of(context).pop();
          showExportResultSheet(context, store);
        },
      ),
      const ZyDivider(),
      ZyRow(
        title: '账号注销',
        onTap: () {
          Navigator.of(context).pop();
          showDeleteAccountSheet(context, store);
        },
      ),
      const ZyDivider(),
      ZyRow(
        title: '退出登录',
        onTap: () {
          ZyDialog.show(
            context,
            title: '退出登录',
            message: '确定退出当前账号吗？',
            primaryLabel: '确认退出',
            onPrimary: () {
              store.logout();
              Navigator.of(context).pop(); // 关闭弹层
              Navigator.of(context).pop(); // 关闭隐私面板
            },
            secondaryLabel: '取消',
            onSecondary: () => Navigator.of(context).pop(),
          );
        },
      ),
    ],
  );
}

/// P-13 数据导出结果：展示 [Store.exportAllJson] 全量 JSON，「复制」写入剪贴板。
Future<void> showExportResultSheet(BuildContext context, Store store) async {
  final json = store.exportAllJson();
  await ZySheet.show(
    context,
    title: '数据导出',
    primaryLabel: '复制',
    onPrimary: () {
      Clipboard.setData(ClipboardData(text: json));
      zyToast(context, '已复制到剪贴板');
    },
    children: [
      SelectableText(json, style: zyText(12, color: Zy.sub, height: 1.5)),
    ],
  );
}

/// P-14 账号注销确认：须输入「注销」才能执行 [Store.resetAccount]。
///
/// 规格 S2.4 原定「居中弹层（模式 B）」；因需承载确认输入框，
/// 居中弹层表单布局局促，此处改用 [ZySheet] 底部面板（组件规范允许的既有骨架）。
Future<void> showDeleteAccountSheet(BuildContext context, Store store) async {
  final confirm = TextEditingController();
  final confirmFocus = FocusNode();
  var sheetCtx = context;

  await ZySheet.show(
    context,
    title: '账号注销',
    primaryLabel: '确认注销',
    onPrimary: () {
      if (confirm.text.trim() != '注销') {
        zyToast(context, '请输入「注销」以确认');
        FocusScope.of(sheetCtx).requestFocus(confirmFocus);
        return;
      }
      store.resetAccount();
      Navigator.of(context).pop();
      zyToast(context, '已注销');
    },
    secondaryLabel: '取消',
    onSecondary: () => Navigator.of(context).pop(),
    children: [
      Text(
        '注销后本机数据将被清空且不可恢复',
        style: zyText(13, color: Zy.danger, height: 1.6),
      ),
      const SizedBox(height: 10),
      Builder(builder: (c) {
        sheetCtx = c;
        return Focus(
          focusNode: confirmFocus,
          child: ZyField(
            label: '请输入「注销」以确认',
            hint: '注销',
            controller: confirm,
          ),
        );
      }),
    ],
  );
}

/// 注册设置域面板（P-13/P-14 由 P-12 内部直接调用，不进注册表）。
void registerSettingsPanels() => PanelRouter.register({
      'P-11': showReminderSettingsSheet,
      'P-12': showPrivacySheet,
    });
