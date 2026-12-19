import 'package:flutter/material.dart';

/// 设计令牌：全部取自设计稿实测值（勿用旧开发文档里的紫色值）
class Zy {
  static const brand = Color(0xFFC96A22);
  static const brandDeep = Color(0xFFA8511A);
  static const page = Color(0xFFFFFBF5);
  static const card = Color(0xFFFFFFFF);
  static const tint = Color(0xFFFDF1E4);
  static const tint2 = Color(0xFFF8F0E6);
  static const text = Color(0xFF3A2F28);
  static const sub = Color(0xFF65564A);
  static const weak = Color(0xFF958679);
  static const line = Color(0xFFEFE6DA);
  static const danger = Color(0xFFC0392B);

  static const rCard = 22.0;
  static const rItem = 16.0;
  static const rInput = 14.0;
  static const rSheet = 24.0;

  // 设计稿卡片阴影：#8A5A3C 10% / y8 / blur22 / spread-7（Flutter blurRadius 取 σ = blur/2）
  static const shadow = [
    BoxShadow(color: Color(0x1A8A5A3C), offset: Offset(0, 8), blurRadius: 11, spreadRadius: -7),
  ];
  static const shadowSoft = [
    BoxShadow(color: Color(0x148A5A3C), offset: Offset(0, 4), blurRadius: 6, spreadRadius: -4),
  ];

  static const font = 'NotoSansSC';
}

TextStyle zyText(double size, {Color color = Zy.text, int weight = 400, double? height}) => TextStyle(
      fontFamily: Zy.font,
      fontSize: size,
      color: color,
      height: height,
      fontVariations: [FontVariation('wght', weight.toDouble())],
    );

/// 派生底部面板：复用设计稿 star-msg 的底部面板骨架（拖动条 + 标题行 + 内容 + 按钮）
class ZySheet extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const ZySheet({
    super.key,
    required this.title,
    required this.children,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required List<Widget> children,
    String? primaryLabel,
    VoidCallback? onPrimary,
    String? secondaryLabel,
    VoidCallback? onSecondary,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x663A2F28),
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ZySheet(
          title: title,
          primaryLabel: primaryLabel,
          onPrimary: onPrimary,
          secondaryLabel: secondaryLabel,
          onSecondary: onSecondary,
          children: children,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: Zy.page,
          borderRadius: BorderRadius.vertical(top: Radius.circular(Zy.rSheet)),
          boxShadow: Zy.shadow,
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: Zy.line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text(title, style: zyText(17, weight: 600))),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: const Icon(Icons.close_rounded, size: 20, color: Zy.weak),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
            if (primaryLabel != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  if (secondaryLabel != null) ...[
                    Expanded(
                      child: ZyButton(label: secondaryLabel!, secondary: true, onTap: onSecondary),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: ZyButton(label: primaryLabel!, onTap: onPrimary),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 派生居中弹层：复用设计稿 star-lit 的居中弹层骨架
class ZyDialog extends StatelessWidget {
  final String title;
  final String? message;
  final List<Widget> children;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const ZyDialog({
    super.key,
    required this.title,
    this.message,
    this.children = const [],
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    String? message,
    List<Widget> children = const [],
    String? primaryLabel,
    VoidCallback? onPrimary,
    String? secondaryLabel,
    VoidCallback? onSecondary,
  }) {
    return showDialog<T>(
      context: context,
      barrierColor: const Color(0x663A2F28),
      builder: (_) => ZyDialog(
        title: title,
        message: message,
        primaryLabel: primaryLabel,
        onPrimary: onPrimary,
        secondaryLabel: secondaryLabel,
        onSecondary: onSecondary,
        children: children,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: Container(
        decoration: BoxDecoration(color: Zy.card, borderRadius: BorderRadius.circular(Zy.rCard), boxShadow: Zy.shadow),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, textAlign: TextAlign.center, style: zyText(17, weight: 600)),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(message!, textAlign: TextAlign.center, style: zyText(13, color: Zy.sub, height: 1.5)),
            ],
            ...children,
            if (primaryLabel != null) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  if (secondaryLabel != null) ...[
                    Expanded(child: ZyButton(label: secondaryLabel!, secondary: true, onTap: onSecondary)),
                    const SizedBox(width: 12),
                  ],
                  Expanded(flex: 2, child: ZyButton(label: primaryLabel!, onTap: onPrimary)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ZyButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool secondary;
  final double height;
  const ZyButton({super.key, required this.label, this.onTap, this.secondary = false, this.height = 48});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: secondary ? Zy.tint : Zy.brand,
          borderRadius: BorderRadius.circular(Zy.rItem),
          boxShadow: secondary ? null : Zy.shadowSoft,
        ),
        child: Text(label, style: zyText(15, color: secondary ? Zy.brandDeep : Colors.white, weight: 600)),
      ),
    );
  }
}

class ZyField extends StatelessWidget {
  final String label;
  final String? hint;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final bool obscure;
  final int maxLines;
  const ZyField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.keyboardType,
    this.obscure = false,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: zyText(12, color: Zy.sub)),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: obscure,
            maxLines: maxLines,
            style: zyText(14),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: zyText(14, color: Zy.weak),
              filled: true,
              fillColor: Zy.tint2,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(Zy.rInput),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 设计稿未定义的操作用统一 Toast 提示
void zyToast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg, style: zyText(13, color: Colors.white)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: Zy.text,
      duration: const Duration(milliseconds: 1600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

/// 390×844 设计画布 → 真机按宽度等比缩放（左右不裁切），顶部锚定；
/// 屏幕更高时底部用页面底色补齐。
class DesignFrame extends StatelessWidget {
  final Widget child;
  final Color fill;
  const DesignFrame({super.key, required this.child, this.fill = Zy.page});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, c) {
      final w = c.maxWidth;
      // 显式按设计稿宽度（390）适配：缩放唯一确定、无水平裁切。
      final s = w / 390.0;
      return Container(
        color: fill,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 390 * s,
          height: 844 * s,
          child: FittedBox(
            fit: BoxFit.contain,
            clipBehavior: Clip.none,
            child: SizedBox(width: 390, height: 844, child: child),
          ),
        ),
      );
    });
  }
}
