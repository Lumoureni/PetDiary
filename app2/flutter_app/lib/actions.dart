import 'package:flutter/material.dart';
import 'panels.dart';
import 'store.dart';

/// 共享组件与附加面板（不在 P-01~P-22 契约内的入口）。
/// P 系列派生面板已迁至 `lib/panels/`（p_core/p_pet_profile/p_settings/p_inventory）。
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

// ---------------- 附加面板（P 系列之外，保持既有行为） ----------------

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
      ZyRow(title: '年龄', value: pet?.ageLabel ?? '未记录'),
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

/// 多人共养（M-06，P2/二期）：占位说明面板，保持既有行为。
Future<void> showMultiOwnerSheet(BuildContext context, Store store) async {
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
}
