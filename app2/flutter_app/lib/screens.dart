import 'dart:async';
import 'package:flutter/material.dart';
import 'actions.dart';
import 'panels.dart';
import 'panels/p_core.dart';
import 'panels/p_inventory.dart';
import 'panels/p_pet_profile.dart';
import 'panels/p_settings.dart';
import 'panels/panel_router.dart';
import 'spec.dart';
import 'specs.dart';
import 'store.dart';

const _logoAsset = 'assets/img/logo_app.png';

/// 命名节点索引：路径 → 矩形
class SpecIndex {
  final Map<String, dynamic> spec;
  final Map<String, Rect> rects;
  SpecIndex(this.spec) : rects = _build(spec);

  static Map<String, Rect> _build(Map spec) {
    final m = <String, Rect>{};
    SpecRenderer.collectNamed(spec, (p, r, n) => m[p] = r);
    return m;
  }

  /// 按后缀查路径；后缀必须唯一（重复则返回第一个，调用方保证唯一性）
  String? pathOf(String suffix) {
    if (rects.containsKey(suffix)) return suffix;
    for (final k in rects.keys) {
      if (k.endsWith('/$suffix')) return k;
    }
    return null;
  }

  Rect? rectOfSuffix(String suffix) {
    final p = pathOf(suffix);
    return p == null ? null : rects[p];
  }
}

/// 逐屏拼装：动态文案覆盖 + 隐藏节点 + 点击热区 + 顶层输入框
class ScreenBuilder {
  final SpecIndex index;
  final Map<String, SpecOverride> overrides = {};
  final Set<String> hidden = {};
  final Map<String, VoidCallback> taps = {};
  final List<Widget> overlays = [];

  ScreenBuilder(this.index);

  void text(String suffix, String value, {Color? color}) {
    final p = index.pathOf(suffix);
    if (p == null) return;
    overrides[p] = (node, r) => SpecRenderer.textLike(node, value, color: color);
  }

  void override(String suffix, SpecOverride fn) {
    final p = index.pathOf(suffix);
    if (p == null) return;
    overrides[p] = fn;
  }

  void hide(String suffix) {
    final p = index.pathOf(suffix);
    if (p != null) hidden.add(p);
  }

  void tap(String suffix, VoidCallback cb) => taps[suffix] = cb;

  Widget build() {
    // 状态栏统一由系统绘制，隐藏设计稿中的状态栏节点。
    final statusBar = index.pathOf('状态栏');
    if (statusBar != null) hidden.add(statusBar);
    final hit = <Widget>[];
    taps.forEach((suffix, cb) {
      final r = index.rectOfSuffix(suffix);
      if (r == null || r.width <= 0 || r.height <= 0) return;
      hit.add(Positioned(
        left: r.left,
        top: r.top,
        width: r.width,
        height: r.height,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: cb, child: const SizedBox.expand()),
      ));
    });
    return SpecRenderer.screen(index.spec,
        overrides: overrides, hidden: hidden, overlays: [...hit, ...overlays]);
  }
}

// ======================= 启动 =======================

/// 启动动画（原型 proto-16 动效规范）：
/// 仅首次安装播放，总时长 1.9s，播完淡入首页；点击任意位置可跳过；
/// 系统「减弱动态效果」或 animate=false 时显示静态徽标页后进入。
/// 分段：01 0-350ms 爪印落下（scale 1.6→1.0 + 涟漪扩散淡出）；
/// 02 350-800ms 徽标成形（猫脸滑入 12px + 四角爪印错峰淡入）；
/// 03 800-1300ms 猫探头（徽标上移 26px、爪子弹出回弹、品牌名淡入上移 8px）；
/// 04 1300-1900ms 加载完成（加载点走完、徽标缩至 96px 上移、骨架卡淡入、整屏淡出）。
/// 缓动统一 cubic-bezier(0.22, 1, 0.36, 1)。
class SplashScreen extends StatefulWidget {
  final Specs? specs;
  final VoidCallback onDone;
  final bool animate;
  const SplashScreen({super.key, this.specs, required this.onDone, this.animate = true});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  static const _totalMs = 1900.0;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );
  bool _finished = false;
  bool _staticMode = false;

  static const _ease = Cubic(0.22, 1, 0.36, 1);

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && !_finished) {
        _finished = true;
        widget.onDone();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduce = MediaQuery.of(context).disableAnimations;
      if (!widget.animate || reduce) {
        setState(() => _staticMode = true);
        Future.delayed(const Duration(milliseconds: 200), () {
          if (mounted && !_finished) {
            _finished = true;
            widget.onDone();
          }
        });
      } else {
        _c.forward();
      }
    });
  }

  void _skip() {
    if (_finished || _staticMode) return;
    _finished = true;
    _c.stop();
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    if (_staticMode) {
      return GestureDetector(
        onTap: () {},
        child: Stack(children: [
          Center(child: Image.asset(_logoAsset, width: 130, height: 130)),
        ]),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value * _totalMs;
          final fadeOut = 1.0 - _seg(t, 1750, 1900); // 整屏淡出

          // 01 爪印落下
          final pawIn = _ease.transform(_seg(t, 0, 350));
          final pawOut = 1.0 - _seg(t, 350, 460);
          final pawScale = 1.6 + (1.0 - 1.6) * pawIn;

          // 02 徽标成形
          final badgeIn = _ease.transform(_seg(t, 350, 800));
          final badgeSlide = 12.0 * (1 - _ease.transform(_seg(t, 350, 800)));

          // 03 猫探头
          final headPhase = _ease.transform(_seg(t, 800, 1300));
          final badgeY = 372.0 - 26.0 * headPhase; // 徽标上移 26
          final pawPop = Curves.easeOutBack.transform(_seg(t, 850, 1150).clamp(0.0, 1.0));
          final pawPairScale = 0.6 + 0.4 * pawPop;
          final textIn = _ease.transform(_seg(t, 800, 1300));

          // 04 加载完成
          final endPhase = _ease.transform(_seg(t, 1300, 1900));
          final groupUp = 72.0 * endPhase; // 品牌组整体上移
          final badgeScale = 1.0 + (96.0 / 130.0 - 1.0) * endPhase;
          final badgeY2 = badgeY - (badgeY - 300.0) * endPhase;
          final skeletonIn = _ease.transform(_seg(t, 1300, 1700));
          final dotStep = (_seg(t, 800, 1640) * 2.99).floor().clamp(0, 2);

          return Opacity(
            opacity: fadeOut.clamp(0.0, 1.0),
            child: Stack(
              children: [
                // 01 涟漪两圈（内外）
                for (final ring in const [185.0, 280.0])
                  Positioned(
                    left: 195 - ring / 2,
                    top: 393 - ring / 2,
                    width: ring,
                    height: ring,
                    child: Opacity(
                      opacity: (0.5 * (1 - pawIn)).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.8 + 1.4 * pawIn,
                        child: const _RippleRing(),
                      ),
                    ),
                  ),
                // 01 爪印
                Positioned(
                  left: 195 - 36,
                  top: 393 - 44,
                  width: 72,
                  height: 88,
                  child: Opacity(
                    opacity: (pawIn * pawOut).clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: pawScale,
                      child: Image.asset('assets/img/paw.png', fit: BoxFit.contain),
                    ),
                  ),
                ),
                // 02 四角装饰爪印（错峰淡入）
                for (var i = 0; i < 4; i++)
                  Positioned(
                    left: [112, 278, 112, 278][i].toDouble() - 9,
                    top: [252, 247, 482, 477][i].toDouble() - 11,
                    width: 18,
                    height: 22,
                    child: Opacity(
                      opacity: _ease.transform(_seg(t, 350 + i * 120, 560 + i * 120)) * fadeOut,
                      child: Image.asset('assets/img/paw.png', fit: BoxFit.contain),
                    ),
                  ),
                // 02-04 徽标（猫脸滑入 + 上移 + 缩小）
                Positioned(
                  left: 195 - 65,
                  top: badgeY2 - 65 + badgeSlide,
                  width: 130,
                  height: 130,
                  child: Opacity(
                    opacity: badgeIn.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: badgeScale,
                      child: Image.asset(_logoAsset, fit: BoxFit.contain),
                    ),
                  ),
                ),
                // 03 猫爪弹出
                Positioned(
                  left: 195 - 55,
                  top: badgeY2 + 50,
                  width: 110,
                  height: 46,
                  child: Opacity(
                    opacity: badgeIn.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: pawPairScale,
                      child: Image.asset('assets/img/paw_pair.png', fit: BoxFit.contain),
                    ),
                  ),
                ),
                // 03-04 品牌名与主张
                Positioned(
                  left: 0,
                  top: 468 - groupUp,
                  width: 390,
                  child: Opacity(
                    opacity: textIn.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, 8 * (1 - textIn)),
                      child: Column(children: [
                        Text('爪印日记',
                            style: zyText(24, weight: 700, color: const Color(0xFF3A2F28))),
                        const SizedBox(height: 10),
                        Text('记录你和毛孩子的每一个小日常', style: zyText(12, color: const Color(0xFF65564A))),
                      ]),
                    ),
                  ),
                ),
                // 03-04 加载点
                Positioned(
                  left: 0,
                  top: 556 - groupUp,
                  width: 390,
                  child: Opacity(
                    opacity: textIn.clamp(0.0, 1.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 3; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            margin: const EdgeInsets.only(right: 4),
                            width: i == dotStep ? 14 : 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: i == dotStep ? Zy.brand : const Color(0x73C96A22),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                // 04 首页骨架卡淡入
                Positioned(
                  left: 20,
                  top: 560 + 24 * (1 - skeletonIn),
                  width: 350,
                  height: 190,
                  child: Opacity(
                    opacity: skeletonIn.clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(width: 150, height: 12, decoration: BoxDecoration(color: const Color(0xFFFDF1E4), borderRadius: BorderRadius.circular(6))),
                        const SizedBox(height: 10),
                        Container(width: 230, height: 12, decoration: BoxDecoration(color: const Color(0xFFFDF1E4), borderRadius: BorderRadius.circular(6))),
                        const SizedBox(height: 18),
                        Row(children: [
                          for (var i = 0; i < 3; i++) ...[
                            Expanded(
                              child: Container(
                                height: 64,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFDF1E4),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                            if (i < 2) const SizedBox(width: 12),
                          ],
                        ]),
                      ]),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 涟漪圆环（虚线圈，S1 爪印落下扩散用）
class _RippleRing extends StatelessWidget {
  const _RippleRing();
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _DashRingPainter());
}

class _DashRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x4DC96A22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final r = size.width / 2 - 1;
    const dash = 6.0, gap = 5.0;
    double start = 0;
    while (start < 360) {
      canvas.drawArc(Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: r),
          start * 3.141592653589793 / 180, dash * 3.141592653589793 / 180, false, paint);
      start += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
// ======================= 登录 =======================

class LoginScreen extends StatefulWidget {
  final Specs specs;
  final Store store;
  final VoidCallback onLogin;
  const LoginScreen({super.key, required this.specs, required this.store, required this.onLogin});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _codeMode = true;
  bool _agreed = true;
  bool _obscure = true;
  int _countdown = 0;
  Timer? _timer;

  final _phone = TextEditingController(text: '138 0021 7788');
  final _code = TextEditingController();
  final _pwd = TextEditingController();

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    _pwd.dispose();
    super.dispose();
  }

  void _sendCode() {
    final phone = _phone.text.replaceAll(' ', '');
    if (phone.length != 11) {
      zyToast(context, '请输入 11 位手机号');
      return;
    }
    final sms = widget.store.sms;
    if (sms.locked) {
      zyToast(context, '错误次数过多，请 10 分钟后再试');
      return;
    }
    if (!sms.canResend) {
      zyToast(context, '请 ${sms.secondsToResend} 秒后重试');
      return;
    }
    final code = sms.send();
    zyToast(context, '内测验证码：$code（5 分钟内有效）');
    _timer?.cancel();
    setState(() => _countdown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _countdown--);
      if (_countdown <= 0) t.cancel();
    });
  }

  void _submit() {
    final phone = _phone.text.replaceAll(' ', '');
    if (phone.length != 11) {
      zyToast(context, '请输入 11 位手机号');
      return;
    }
    if (!_agreed) {
      zyToast(context, '请先阅读并同意用户协议与隐私政策');
      return;
    }
    if (_codeMode) {
      final err = widget.store.sms.verify(_code.text.trim());
      if (err != null) {
        zyToast(context, err);
        return;
      }
    } else if (_pwd.text.trim().length < 6) {
      zyToast(context, '密码至少 6 位');
      return;
    }
    widget.store.login(phone);
    widget.onLogin();
  }

  Widget _input(TextEditingController c, double left, double top, double width, double height,
      {bool obscure = false, String? hint, TextInputType? kb, String fontFamily = Zy.font}) {
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: Center(
        child: TextField(
          controller: c,
          obscureText: obscure,
          keyboardType: kb,
          style: zyText(15, color: Zy.text).copyWith(fontFamily: fontFamily),
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            hintText: hint,
            hintStyle: zyText(15, color: Zy.weak),
          ),
        ),
      ),
    );
  }

  Widget _build() {
    final spec = widget.specs[_codeMode ? 'login-code' : 'login-pwd'];
    final b = ScreenBuilder(SpecIndex(spec));

    // 输入框：隐藏设计稿占位文字，叠加真实输入控件
    b.hide('手机号输入框/手机号内容');
    b.overlays.add(_input(_phone, 101, 390, 250, 50,
        hint: '请输入手机号', kb: TextInputType.phone, fontFamily: 'Inter'));
    if (_codeMode) {
      b.hide('验证码输入框/验证码占位');
      b.overlays.add(_input(_code, 52, 484, 166, 46, hint: '请输入 6 位验证码', kb: TextInputType.number));
      if (_countdown > 0) {
        b.text('获取验证码按钮/获取验证码文字', '$_countdown 秒后重发');
      }
    } else {
      b.hide('密码输入框/密码占位');
      b.overlays.add(_input(_pwd, 52, 484, 250, 46, obscure: _obscure, hint: '请输入密码'));
    }

    if (!_agreed) {
      b.override('勾选框-已选中', (node, r) => Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Zy.weak, width: 1.5),
            ),
          ));
    }

    // 热区
    b.tap('登录方式切换/验证码登录-激活', () => setState(() => _codeMode = true));
    b.tap('登录方式切换/验证码登录-未激活', () => setState(() => _codeMode = true));
    b.tap('登录方式切换/密码登录-激活', () => setState(() => _codeMode = false));
    b.tap('登录方式切换/密码登录-未激活', () => setState(() => _codeMode = false));
    b.tap('登录主按钮', _submit);
    b.tap('协议勾选行/勾选框-已选中', () => setState(() => _agreed = !_agreed));
    b.tap('协议文案', () => showAgreementPickerSheet(context, widget.store));
    b.tap('微信登录按钮', () => zyToast(context, '内测版暂不支持第三方登录'));
    b.tap('手机号登录按钮', () => zyToast(context, '当前已是手机号登录'));
    b.tap('邮箱登录按钮', () => zyToast(context, '内测版暂不支持邮箱登录'));
    b.tap('注册入口', () => zyToast(context, '内测版直接登录即可，无需注册'));
    if (_codeMode) {
      b.tap('获取验证码按钮', _sendCode);
    } else {
      b.tap('密码可见性切换', () => setState(() => _obscure = !_obscure));
      b.tap('忘记密码入口', () => zyToast(context, '内测版请使用验证码登录'));
    }
    return b.build();
  }

  @override
  Widget build(BuildContext context) => _build();
}

// ======================= 主框架 =======================

class MainShell extends StatefulWidget {
  final Specs specs;
  final Store store;
  final VoidCallback onLogout;
  const MainShell({super.key, required this.specs, required this.store, required this.onLogout});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;
  static const _keys = ['home', 'record', 'ledger', 'mine'];
  static const _tabNames = ['标签-首页', '标签-记录', '标签-账本', '标签-我的'];

  /// P-08 月份切换（L-05）：null 表示本月
  DateTime? _ledgerMonth;

  @override
  void initState() {
    super.initState();
    registerCorePanels();
    // 重播启动动画入口（proto-16 通用规则：设置内提供「重播启动动画」）
    PanelRouter.register({
      'P-REPLAY': (ctx, store) async {
        await Navigator.of(ctx).push(MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: const Color(0xFFFFFBF5),
            body: DesignFrame(
              child: SplashScreen(animate: true, onDone: () => Navigator.of(ctx).pop()),
            ),
          ),
        ));
      },
    });
    registerPetProfilePanels();
    registerSettingsPanels();
    registerInventoryPanels();
  }

  void _tabs(ScreenBuilder b) {
    for (var i = 0; i < _tabNames.length; i++) {
      b.tap(_tabNames[i], () {
        if (_tab != i) setState(() => _tab = i);
      });
    }
  }

  Widget _home() {
    final s = widget.store;
    final spec = widget.specs['home'];
    final b = ScreenBuilder(SpecIndex(spec));
    b.text('问候文案/日期', '连续陪伴 ${s.streakDays} 天 · ${monthDay(DateTime.now())}');
    b.text('问候文案/问候语', s.greeting());

    final pet = s.pets.isNotEmpty ? s.pets.first : null;
    if (pet != null) {
      b.text('宠物身份/宠物名字', pet.name);
      b.text('宠物身份/年龄标签/年龄', pet.age);
      b.text('宠物身份/品种', pet.breed);
      b.text('宠物今日数据/体重数据/体重数值', pet.weight);
    }
    b.text('宠物身份/宠物心情标签/心情状态', s.mood);
    b.text('宠物今日数据/待办数据/待办数值', '${s.todos.length}项');
    b.text('宠物今日数据/记录数据/记录数值', '${s.todayRecordCount}条');
    b.text('库存提醒条/库存提醒内容', s.inventoryHint);

    const rows = ['洗澡', '喂食', '驱虫'];
    for (var i = 0; i < rows.length; i++) {
      if (i >= s.todos.length) break;
      final t = s.todos[i];
      final row = rows[i];
      b.text('$row待办文案/$row', t.title, color: t.done ? const Color(0xFF786A5E) : Zy.text);
      final tail = t.done ? ' · 已完成' : (t.overdue ? ' · 已逾期' : '');
      b.text('$row待办文案/${row}时间', '${t.petName} · ${t.time}$tail',
          color: t.overdue ? const Color(0xFFD47A5E) : const Color(0xFFA39385));
      // 勾选框直接复用设计稿里「已完成 / 未完成」两套图形，保证与设计稿一致
      final boxName = row == '驱虫' ? '驱虫已完成' : '${row}未完成';
      b.override(boxName, (node, r) =>
          SpecRenderer.nodeWidget(spec, t.done ? '驱虫已完成' : '洗澡未完成') ?? const SizedBox.shrink());
      b.tap('${row}待办', () => s.toggleTodo(t.id));
    }

    b.tap('添加待办按钮', () => PanelRouter.open(context, s, 'P-01'));
    b.tap('查看全部待办', () => PanelRouter.open(context, s, 'P-02'));
    b.tap('补充库存入口', () => PanelRouter.open(context, s, 'P-17'));
    b.tap('提醒事项入口', () => PanelRouter.open(context, s, 'P-02'));
    b.tap('饮食搭配入口', () => showDietSheet(context, s));
    b.tap('库存提示入口', () => PanelRouter.open(context, s, 'P-17'));
    b.tap('健康档案入口', () => showHealthSheet(context, s));
    b.tap('消息提醒按钮', () async {
      await PanelRouter.open(context, s, 'P-20');
      if (mounted) setState(() {});
    });
    // H-02：有未读消息时铃铛亮红点
    if (s.hasUnreadMessages) {
      final bell = b.index.rectOfSuffix('消息提醒按钮');
      if (bell != null) {
        b.overlays.add(Positioned(
          left: bell.right - 12,
          top: bell.top + 2,
          width: 10,
          height: 10,
          child: Container(
            decoration: const BoxDecoration(color: Zy.danger, shape: BoxShape.circle),
          ),
        ));
      }
    }
    b.tap('宠物心情标签', () => showMoodSheet(context, s));
    // P-21：首页宠物状态卡 → 宠物资料编辑（与 P-10 编辑共用）
    b.tap('宠物状态卡', () {
      if (s.pets.isNotEmpty) showPetEditSheet(context, s, s.pets.first);
    });
    // 养宠知识轮播：替换静态两卡为可左右拖动的轮播（设计稿 3 指示点 → 3 页）
    final kb = b.index.rectOfSuffix('养宠知识轮播');
    if (kb != null) {
      b.hide('知识卡片-当前');
      b.hide('知识卡片-下一张');
      b.overlays.add(Positioned(
        left: kb.left,
        top: kb.top,
        width: kb.width,
        height: kb.height,
        child: _KnowledgeCarousel(widget.specs['home']),
      ));
    }
    _tabs(b);
    return b.build();
  }

  Widget _record() {
    final s = widget.store;
    final b = ScreenBuilder(SpecIndex(widget.specs['record']));
    b.text('记录概览卡/记录数/数字', '${s.weekRecordCount}');
    final c = s.weekCategoryCounts;
    b.text('记录概览卡/分类统计/散步', '散步 ${c['散步'] ?? 0} 次   洗护 ${c['洗护'] ?? 0} 次');
    b.text('记录概览卡/分类统计/就医', '就医 ${c['就医'] ?? 0} 次   饮食 ${c['饮食'] ?? 0} 次');

    const rows = ['动态-洗护', '动态-散步', '动态-体检'];
    for (var i = 0; i < rows.length; i++) {
      if (i >= s.records.length) break;
      final r = s.records[i];
      b.text('${rows[i]}/动态文字/标题', r.title);
      b.text('${rows[i]}/动态文字/详情', r.detail);
      // P-04：时间线项 → 记录详情
      b.tap(rows[i], () => showRecordDetailSheet(context, s, r));
    }

    b.tap('添加记录按钮', () => PanelRouter.open(context, s, 'P-03'));
    b.tap('时间线标题行/筛选', () => showRecordFilterSheet(context, s));
    b.tap('时间筛选/本周', () => zyToast(context, '内测版仅展示本周记录'));
    b.tap('时间筛选/本月', () => zyToast(context, '内测版仅展示本周记录'));
    _tabs(b);
    return b.build();
  }

  Widget _ledger() {
    final s = widget.store;
    final b = ScreenBuilder(SpecIndex(widget.specs['ledger']));
    final now = DateTime.now();
    final m = _ledgerMonth ?? DateTime(now.year, now.month);
    final isCurrent = m.year == now.year && m.month == now.month;

    b.text('页面标题行/月份/月份文字', '${m.month}月');
    // P-08：月份胶囊 → 月份选择面板，切换后总额/占比/列表同步刷新（L-05）
    b.tap('页面标题行/月份', () async {
      final picked = await showMonthPickerSheet(context, s);
      if (picked != null && mounted) {
        setState(() => _ledgerMonth = picked);
      }
    });

    final totalCents = s.monthTotalCentsFor(m.year, m.month);
    b.text('本月支出主卡/金额', '¥ ${Store.money(totalCents / 100)}');

    final double g;
    if (isCurrent) {
      g = s.monthGrowth;
    } else {
      final prev = DateTime(m.year, m.month - 1);
      final prevCents = s.monthTotalCentsFor(prev.year, prev.month);
      g = prevCents <= 0 ? 0 : (totalCents - prevCents) / prevCents * 100;
    }
    b.text('本月支出主卡/对比',
        g >= 0 ? '较上月增加 ${g.toStringAsFixed(1)}%' : '较上月减少 ${(-g).toStringAsFixed(1)}%');

    final totalsCents = s.monthCategoryTotalsCentsFor(m.year, m.month);
    final sum = totalsCents.values.fold(0, (a, b) => a + b);
    for (final cat in ['粮食', '医疗', '用品']) {
      final v = totalsCents[cat] ?? 0;
      b.text('分类图例/图例-$cat/金额', '¥ ${Store.money(v / 100, decimals: false)}');
      b.override('本月支出主卡/分类占比条/$cat',
          (node, r) => SpecRenderer.bar(node, sum <= 0 ? 0 : 310 * v / sum - 2));
    }

    final monthBills = s.billsOfMonth(m.year, m.month);
    const rows = ['账单-猫粮', '账单-体检', '账单-猫砂', '账单-零食'];
    for (var i = 0; i < rows.length; i++) {
      if (i >= monthBills.length) break;
      final bill = monthBills[i];
      b.text('${rows[i]}/文字/名称', bill.title);
      b.text('${rows[i]}/文字/日期', '${monthDay(bill.date)} · ${bill.category}');
      b.text('${rows[i]}/金额', '-¥ ${Store.money(bill.amount, decimals: false)}');
      // P-07：账单项 → 账单详情
      b.tap(rows[i], () => showBillDetailSheet(context, s, bill));
    }

    b.tap('账单标题行/全部', () => PanelRouter.open(context, s, 'P-06'));
    b.tap('本月支出主卡', () => PanelRouter.open(context, s, 'P-05'));
    _tabs(b);
    return b.build();
  }

  Widget _mine() {
    final s = widget.store;
    final b = ScreenBuilder(SpecIndex(widget.specs['mine']));
    b.text('用户信息卡/用户资料/昵称', s.nickname);
    b.text('用户信息卡/用户资料/养宠天数', '养宠第 ${s.companionDays} 天 · ${s.city}');
    b.text('用户数据行/记录数据卡/数值', '${s.records.length} 条');
    b.text('用户数据行/账本数据卡/数值', '¥ ${Store.money(s.totalSpend, decimals: false)}');

    final pet = s.pets.isNotEmpty ? s.pets.first : null;
    if (pet != null) {
      b.text('萌宠卡/萌宠文字/名字', pet.name);
      b.text('萌宠卡/萌宠文字/品种', '${pet.breed} · ${pet.age}');
    }

    b.tap('页面标题行/编辑资料', () => PanelRouter.open(context, s, 'P-16'));
    b.tap('萌宠标题行/管理', () => PanelRouter.open(context, s, 'P-10'));
    b.tap('萌宠卡片行/添加萌宠卡', () => PanelRouter.open(context, s, 'P-09'));
    // P-10 入口：我的萌宠卡 → 萌宠管理（编辑/设默认/删除）
    b.tap('萌宠卡', () => PanelRouter.open(context, s, 'P-10'));
    b.tap('天上繁星入口卡', () => zyToast(context, '繁星功能将在二期开放'));

    // TD-02：设置列表改滚动容器承载，「帮助与反馈」可滚动可见；
    // 不改画布图层、不新增视觉元素（复用 nodeWidget 原图层），行点击内嵌随内容滚动。
    b.hide('设置列表卡');
    final cardRect = b.index.rectOfSuffix('设置列表卡');
    if (cardRect != null) {
      final contentRect = b.index.rectOfSuffix('内容区');
      final viewportH = contentRect != null ? contentRect.bottom - cardRect.top : cardRect.height;
      final card = SpecRenderer.nodeWidget(widget.specs['mine'], '设置列表卡') ?? const SizedBox.shrink();
      final rowHandlers = <String, VoidCallback>{
        '设置项-智能提醒': () => PanelRouter.open(context, s, 'P-11'),
        '设置项-多人共养': () => showMultiOwnerSheet(context, s),
        '设置项-隐私与数据': () => PanelRouter.open(context, s, 'P-12'),
        '设置项-手环联动': () => zyToast(context, '手环联动暂未开放，散步目标请手动记录'),
        '设置项-退出账号': () async {
          final ok = await ZyDialog.show<bool>(
            context,
            title: '退出账号',
            message: '退出后本地记录仍会保留，确认退出？',
            primaryLabel: '确认退出',
            onPrimary: () => Navigator.of(context).pop(true),
            secondaryLabel: '取消',
            onSecondary: () => Navigator.of(context).pop(false),
          );
          if (ok == true && context.mounted) {
            widget.store.logout();
            widget.onLogout();
          }
        },
        '设置项-帮助与反馈': () => PanelRouter.open(context, s, 'P-15'),
      };
      final rowHits = <Widget>[];
      rowHandlers.forEach((suffix, cb) {
        final r = b.index.rectOfSuffix(suffix);
        if (r == null) return;
        rowHits.add(Positioned(
          left: r.left - cardRect.left,
          top: r.top - cardRect.top,
          width: r.width,
          height: r.height,
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: cb, child: const SizedBox.expand()),
        ));
      });
      b.overlays.add(Positioned(
        left: cardRect.left,
        top: cardRect.top,
        width: cardRect.width,
        height: viewportH,
        child: ClipRect(
          child: SingleChildScrollView(
            child: SizedBox(
              width: cardRect.width,
              height: cardRect.height + 16,
              child: Stack(clipBehavior: Clip.none, children: [card, ...rowHits]),
            ),
          ),
        ),
      ));
    }
    _tabs(b);
    return b.build();
  }

  Widget _body() {
    switch (_tab) {
      case 1:
        return _record();
      case 2:
        return _ledger();
      case 3:
        return _mine();
      default:
        return _home();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: KeyedSubtree(key: ValueKey(_tab), child: _body()),
    );
  }
}

/// 养宠知识轮播：支持左右拖动翻页。
/// 构图严格复刻设计稿「当前卡 296 贴左 + 间距 10 + 右露 52」：
/// 页宽 306（=296+10）保证滚动步进即设计步进；PageView 页居中偏移 26 由 translate 恒定抵消。
/// 页 0 = 设计稿「知识卡片-当前」原视觉；页 1/2 = 「知识卡片-下一张」露边卡视觉（D-01：
/// 不为未设计的卡片创作文案/插画）。指示点在卡内左下随卡片滚动，活动条 14×4 ↔ 4×4。
class _KnowledgeCarousel extends StatefulWidget {
  final Map<String, dynamic> spec;
  const _KnowledgeCarousel(this.spec);

  @override
  State<_KnowledgeCarousel> createState() => _KnowledgeCarouselState();
}

class _KnowledgeCarouselState extends State<_KnowledgeCarousel> {
  static const _pages = 3;
  late final PageController _pc = PageController(viewportFraction: 306 / 358);
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _pc.addListener(() {
      final p = _pc.page?.round() ?? 0;
      if (p != _page && mounted) setState(() => _page = p);
    });
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = SpecRenderer.nodeWidget(
          widget.spec,
          '知识卡片-当前',
          hideSuffixes: const ['轮播指示点'],
        ) ??
        const SizedBox.shrink();
    final peek = SpecRenderer.nodeWidget(widget.spec, '知识卡片-下一张') ??
        const SizedBox.shrink();
    return SizedBox(
      width: 358,
      height: 92,
      child: PageView.builder(
        controller: _pc,
        itemCount: _pages,
        itemBuilder: (_, i) => Align(
          alignment: Alignment.centerLeft,
          // 抵消 PageView 页居中偏移（+26），让卡片落到设计位 16+306n
          child: Transform.translate(
            offset: const Offset(-26, 0),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => zyToast(context, '更多养宠知识即将上线'),
              child: SizedBox(
                width: 296,
                height: 92,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 页 0 = 设计稿主卡（92 高）；页 1/2 = 露边卡视觉（80 高，下沉 6 对齐设计稿）
                    if (i == 0)
                      Positioned.fill(child: card)
                    else
                      // 露边卡视觉（80 高）补齐为 92 高卡槽：白色圆角衬底垫住上下 6px，
                      // 避免翻页到位后露出底层烘焙卡的橙边
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFFFF),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Align(alignment: Alignment.topCenter, child: peek),
                        ),
                      ),
                    // 指示点在卡内左下（设计位相对卡 (14,78)），随卡片滚动
                    Positioned(
                      left: 14,
                      top: 78,
                      child: Row(
                        children: [
                          for (var k = 0; k < _pages; k++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOut,
                              margin: EdgeInsets.only(right: k == _pages - 1 ? 0 : 4),
                              width: k == _page ? 14 : 4,
                              height: 4,
                              decoration: BoxDecoration(
                                color: k == _page
                                    ? (i == 0 ? const Color(0xFFFFFFFF) : Zy.brand)
                                    : (i == 0 ? const Color(0xB3FFFFFF) : Zy.weak),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
