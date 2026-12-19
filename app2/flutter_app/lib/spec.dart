import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';

/// 设计稿规格渲染器。
/// 坐标全部来自浏览器对设计稿导出的真实排版结果，这里只负责按绝对坐标绘制，
/// 不做任何 CSS 布局重算，从而保证与设计稿一致。
///
/// 节点路径（path）= 从根到当前节点所有 `n`（data-name）用 `/` 连接，
/// 例如 `01 首页/首页内容/宠物状态卡/宠物资料与数据/宠物资料/宠物身份/宠物名字`。
class SpecLayer {
  final Rect rect;
  final Widget Function() build;
  SpecLayer(this.rect, this.build);
}

/// 覆盖回调：拿到原始节点与它的矩形，返回替代控件
typedef SpecOverride = Widget Function(Map node, Rect rect);

class SpecRenderer {
  static Rect rectOf(Map node) {
    final r = node['r'] as List;
    return Rect.fromLTWH(
      (r[0] as num).toDouble(),
      (r[1] as num).toDouble(),
      (r[2] as num).toDouble(),
      (r[3] as num).toDouble(),
    );
  }

  /// 文本节点自身矩形可能为 0，取字符矩形的并集
  static Rect effectiveRect(Map node) {
    final chars = (node['ch'] as List?) ?? const [];
    if (chars.isEmpty) return rectOf(node);
    double l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
    for (final c in chars) {
      final cm = Map<String, dynamic>.from(c as Map);
      final rc = rectOf(cm);
      // 导出字符矩形宽度为 0，仅给出 x 起点；字形宽度按字号估算，
      // 避免整段 Text 被压窄导致截断。
      final fs = ((cm['fs'] ?? node['fs'] ?? 14) as num).toDouble();
      final right = rc.width > 0 ? rc.right : rc.left + fs;
      l = math.min(l, rc.left);
      t = math.min(t, rc.top);
      r = math.max(r, right);
      b = math.max(b, rc.bottom);
    }
    if (l == double.infinity) return rectOf(node);
    return Rect.fromLTRB(l, t, r, b);
  }

  static Color? _color(dynamic hex) {
    if (hex == null) return null;
    var s = hex.toString().replaceAll('#', '');
    if (s.length == 6) return Color(int.parse('ff$s', radix: 16));
    if (s.length != 8) return null;
    // 导出规格使用 CSS 的 #RRGGBBAA，Flutter Color 使用 #AARRGGBB。
    final a = s.substring(6, 8);
    final rgb = s.substring(0, 6);
    return Color(int.parse('$a$rgb', radix: 16));
  }

  static String _family(dynamic ff) {
    final s = (ff ?? '').toString();
    return s.contains('Inter') ? 'Inter' : 'NotoSansSC';
  }

  static int _weight(dynamic fw) {
    final s = (fw ?? '').toString();
    switch (s) {
      case 'Bold':
      case '700':
        return 700;
      case 'SemiBold':
      case '600':
        return 600;
      case 'Medium':
      case '500':
        return 500;
      default:
        return 400;
    }
  }

  static BorderRadius? _borderRadius(Map node) {
    final br = node['br'] as List?;
    if (br == null) return null;
    double v(int i) => (br[i] as num).toDouble();
    return BorderRadius.only(
      topLeft: Radius.circular(v(0)),
      topRight: Radius.circular(v(1)),
      bottomRight: Radius.circular(v(2)),
      bottomLeft: Radius.circular(v(3)),
    );
  }

  static Gradient? _gradient(Map g) {
    final stops = (g['stops'] as List).map((e) => e as List).toList();
    final colors = stops.map((s) => _color(s[1]) ?? Colors.transparent).toList();
    final pos = stops.map((s) => (s[0] as num).toDouble()).toList();
    if (g['type'] == 'radial') {
      return RadialGradient(colors: colors, stops: pos, radius: 0.5);
    }
    final a = ((g['angle'] ?? 180) as num).toDouble() * math.pi / 180.0;
    return LinearGradient(
      colors: colors,
      stops: pos,
      begin: Alignment(-math.sin(a), math.cos(a)),
      end: Alignment(math.sin(a), -math.cos(a)),
    );
  }

  static BoxDecoration? _decoration(Map node) {
    final bg = node['bg'] as String?;
    final grad = node['grad'] as Map?;
    final br = _borderRadius(node);
    final bw = node['bw'] as List?;
    final bc = _color(node['bc']);
    if (bg == null && grad == null && br == null && bw == null) return null;
    return BoxDecoration(
      color: bg != null ? _color(bg) : null,
      gradient: grad != null ? _gradient(grad) : null,
      borderRadius: br,
      border: bw != null
          ? Border(
              top: BorderSide(width: (bw[0] as num).toDouble(), color: bc ?? Colors.transparent),
              right: BorderSide(width: (bw[1] as num).toDouble(), color: bc ?? Colors.transparent),
              bottom: BorderSide(width: (bw[2] as num).toDouble(), color: bc ?? Colors.transparent),
              left: BorderSide(width: (bw[3] as num).toDouble(), color: bc ?? Colors.transparent),
            )
          : null,
    );
  }

  /// 取文本节点的真实字号 / 行高 / 颜色（优先取首字符，导出时节点自身值可能不准）
  static Map<String, dynamic> textMetrics(Map node) {
    final t = firstText(node) ?? node;
    final chars = (t['ch'] as List?) ?? const [];
    double fs = ((t['fs'] ?? 14) as num).toDouble();
    double ratio = 1.0;
    Color? col = _color(t['c']);
    if (chars.isNotEmpty) {
      final c0 = Map<String, dynamic>.from(chars[0] as Map);
      fs = ((c0['fs'] ?? fs) as num).toDouble();
      final r0 = rectOf(c0);
      if (r0.height > 0) ratio = r0.height / fs;
      col = _color(c0['col']) ?? col;
    }
    return {'fs': fs, 'ratio': ratio, 'col': col, 'ff': t['ff'], 'fw': t['fw']};
  }

  /// 找到子树里的第一个文本节点（设计稿里文案节点本身没有 data-name）
  static Map<String, dynamic>? firstText(Map node) {
    if (node['k'] == 'text') return Map<String, dynamic>.from(node);
    for (final k in (node['kids'] as List?) ?? const []) {
      final r = firstText(Map<String, dynamic>.from(k as Map));
      if (r != null) return r;
    }
    return null;
  }

  /// 用设计稿原有字形样式渲染一段新文案（用于动态数据覆盖）
  static Widget textLike(Map node, String text, {Color? color, double? fontSize, int? weight}) {
    final m = textMetrics(node);
    final fs = fontSize ?? (m['fs'] as double);
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: _family(m['ff']),
        fontSize: fs,
        color: color ?? m['col'] as Color?,
        height: m['ratio'] as double,
        fontVariations: [FontVariation('wght', (weight ?? _weight(m['fw'])).toDouble())],
      ),
    );
  }

  /// 用节点自身的底色与圆角画一段进度条（宽度可动态计算）
  static Widget bar(Map node, double width) {
    final r = rectOf(node);
    return Container(
      width: width,
      height: r.height,
      decoration: BoxDecoration(color: _color(node['bg']), borderRadius: _borderRadius(node)),
    );
  }

  /// 用节点自身的矩形尺寸铺一张图（用于替换 LOGO 等整块图形）
  static Widget image(Map node, String asset) {
    final r = rectOf(node);
    return Image.asset(asset, width: r.width, height: r.height, fit: BoxFit.contain);
  }

  static TextStyle _charStyle(Map node, Map c) {
    final fs = ((c['fs'] ?? node['fs'] ?? 14) as num).toDouble();
    final r = rectOf(c);
    final ratio = r.height > 0 ? r.height / fs : 1.0;
    return TextStyle(
      fontFamily: _family(node['ff']),
      fontSize: fs,
      color: _color(c['col'] ?? node['c']),
      height: ratio,
      fontVariations: [FontVariation('wght', _weight(node['fw']).toDouble())],
    );
  }

  static List<SpecLayer> _textLayers(Map node) {
    final t = (node['t'] ?? '').toString();
    if (t.isEmpty) return const [];
    final m = textMetrics(node);
    // 逐字符定位会让相邻字形按设计稿 x 间距排布；字体度量与设计稿字体不同会导致字形
    // 相互挤叠。改为整段一次性绘制到文字节点矩形，按设计字号/颜色渲染，间距由字体决定。
    final r = effectiveRect(node);
    final style = TextStyle(
      fontFamily: _family(m['ff']),
      fontSize: m['fs'] as double,
      height: 1.0,
      color: m['col'] as Color?,
      fontVariations: [FontVariation('wght', _weight(m['fw']).toDouble())],
    );
    // 宽度置 0 让 Positioned 不约束宽度，整段文字按字体自然宽度绘制，避免截断/挤叠。
    final natural = Rect.fromLTWH(r.left, r.top, 0, r.height * (t.contains('\n') ? 2 : 1));
    return [SpecLayer(natural, () => Text(t, style: style))];
  }

  static List<SpecLayer> collect(
    Map node, {
    Map<String, SpecOverride> overrides = const {},
    Set<String> hidden = const {},
    List<String> path = const [],
  }) {
    final out = <SpecLayer>[];
    var rect = rectOf(node);
    // 整页背景切片：资产已向上外推 62px（首行渐变延伸），渲染从 y=0 铺满 390×906，
    // 由屏幕裁到 844——消除顶部 0..62 白带（导出时 paddingTop 外的渐变被丢弃）。
    if (node['k'] == 'img' && node['src'] != null && rect.width >= 390 && rect.height >= 844) {
      rect = const Rect.fromLTWH(0, 0, 390, 906);
    }
    final name = node['n'] as String?;
    final cur = _child(path, name);
    final full = cur.join('/');

    // 手机状态栏由系统绘制，设计稿中的状态栏与状态图标一律不渲染。
    if (name == '状态栏' || name == '状态图标') return out;
    if (hidden.contains(full)) return out;

    final ov = overrides[full];
    if (ov != null) {
      // 覆盖层一律不约束宽度（宽度置 0 → Positioned 不给 width），
      // 由覆盖控件自行决定尺寸；纵向仍沿用设计稿高度。
      final tn = node['k'] == 'text' ? node : firstText(node);
      Rect r;
      if (tn != null) {
        final er = effectiveRect(tn);
        r = Rect.fromLTWH(er.left, er.top, 0, er.height);
      } else {
        r = Rect.fromLTWH(rect.left, rect.top, 0, rect.height);
      }
      out.add(SpecLayer(r, () => ov(node, r)));
      return out;
    }

    final own = <SpecLayer>[];
    // 阴影单一来源：shot 整页合成切片（每屏 _s0）已含全部 DROP_SHADOW 烘焙像素，
    // 矢量 blur 层再渲染会双重叠加，阴影发重发脏（异常阴影）。阴影节点（blur 标记）
    // 直接跳过，由切片承载设计稿原生阴影；照片贴纸用 img 节点的 shadow 字段重建 alpha 影。
    if (node['blur'] == null) {
      final dec = _decoration(node);
      if (dec != null) {
        // 背景光斑（装饰性径向渐变）缓慢漂移：环境动效层，不参与点击。
        // 光斑的 grad 在匿名子盒上、名称在父节点，按路径含「光斑」识别。
        // 用户系统关闭动画时静止（无障碍）。
        final isOrb = full.contains('光斑');
        final seed = full.hashCode;
        own.add(SpecLayer(rect, () {
          final c = Container(decoration: dec);
          return isOrb ? _DriftOrb(seed: seed, child: c) : c;
        }));
      }
    }
    if (node['src'] != null) {
      final src = node['src'] as String;
      final br = _borderRadius(node);
      own.add(SpecLayer(rect, () {
        final img = Image.asset(src, fit: BoxFit.fill, width: rect.width, height: rect.height);
        return br != null ? ClipRRect(borderRadius: br, child: img) : img;
      }));
    }
    // CSS background-image 资源图（extract.js 产出 img/bgs/bgp）：按背景尺寸语义铺图。
    // 「宠物形象」等照片贴纸层依赖此通道渲染；缺失时照片只会残留在烘焙底图里被上层盖住。
    final bgi = node['img'] as String?;
    if (bgi != null) {
      final br = _borderRadius(node);
      final bgs = (node['bgs'] ?? '').toString();
      BoxFit fit;
      if (bgs == 'cover') {
        fit = BoxFit.cover;
      } else if (bgs == 'contain') {
        fit = BoxFit.contain;
      } else {
        fit = BoxFit.fill;
      }
      // 异形贴纸的投影必须跟随图片 alpha 轮廓（Ardot DROP_SHADOW 即此语义）。
      // shadow = [sigma, dy, '#rrggbbaa']
      final sh = node['shadow'] as List?;
      own.add(SpecLayer(rect, () {
        final im = Image.asset(bgi, fit: fit, width: rect.width, height: rect.height);
        final img = br != null ? ClipRRect(borderRadius: br, child: im) : im;
        if (sh == null) return img;
        final sigma = (sh[0] as num).toDouble();
        final dy = (sh[1] as num).toDouble();
        final col = _color(sh[2]) ?? const Color(0x298A5A3C);
        final shadow = Positioned(
          left: 0,
          top: dy,
          width: rect.width,
          height: rect.height,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(col, BlendMode.srcIn),
              child: Image.asset(bgi, fit: fit, width: rect.width, height: rect.height),
            ),
          ),
        );
        return Stack(clipBehavior: Clip.none, children: [shadow, img]);
      }));
    }
    if (node['k'] == 'text') own.addAll(_textLayers(node));
    // shot 合成切片（k=img 且带 src）语义是「区域底图」：提取时已隐藏文字、由 text 节点
    // 单独补绘；若切片排在文字兄弟之后会把文字盖住（本周/本月 胶囊、底部导航标签、
    // 头像占位文字丢失的统一根因）。同级内切片先画，其余兄弟保持原序。
    final rawKids = <Map<String, dynamic>>[
      for (final k in (node['kids'] as List?) ?? const []) Map<String, dynamic>.from(k as Map),
    ];
    bool isSlice(Map<String, dynamic> k) => k['k'] == 'img' && k['src'] != null;
    final orderedKids = <Map<String, dynamic>>[
      ...rawKids.where(isSlice),
      ...rawKids.where((k) => !isSlice(k)),
    ];

    final childLayers = <SpecLayer>[];
    for (final k in orderedKids) {
      childLayers.addAll(collect(k, overrides: overrides, hidden: hidden, path: cur));
    }

    final op = node['op'];
    final clip = node['clip'] == true;
    if ((clip || op != null) && rect.width > 0 && rect.height > 0) {
      // 全宽、top=62 的裁切容器（品牌背景层/内容区）向上放行 62px：
      // 整页背景切片的顶部外推段（0..62）在容器内会被裁掉，导致顶部白带。
      // 容器内元素均在 y≥67，放行不产生泄漏。
      var base = rect;
      if (clip && rect.left <= 0 && rect.width >= 390 && rect.top == 62) {
        base = Rect.fromLTRB(0, 0, rect.right, rect.bottom);
      }
      final inner = <SpecLayer>[...own, ...childLayers];
      final shifted = inner.map((l) => SpecLayer(l.rect.shift(Offset(-base.left, -base.top)), l.build)).toList();
      out.add(SpecLayer(base, () {
        Widget g = Stack(clipBehavior: Clip.none, children: shifted.map(positioned).toList());
        if (clip) {
          final br = _borderRadius(node);
          g = br != null ? ClipRRect(borderRadius: br, child: g) : ClipRect(child: g);
        }
        if (op != null) g = Opacity(opacity: (op as num).toDouble(), child: g);
        return g;
      }));
    } else {
      out.addAll(own);
      out.addAll(childLayers);
    }
    return out;
  }

  static Widget positioned(SpecLayer l) {
    final r = l.rect;
    return Positioned(
      left: r.left,
      top: r.top,
      width: r.width > 0 ? r.width : null,
      height: r.height > 0 ? r.height : null,
      child: l.build(),
    );
  }

  static List<String> _child(List<String> path, String? name) =>
      (name == null || name.startsWith('__')) ? path : [...path, name];

  static Map<String, dynamic>? nodeByPath(Map node, String path, [List<String> acc = const []]) {
    final name = node['n'] as String?;
    final cur = _child(acc, name);
    if (cur.join('/') == path) return Map<String, dynamic>.from(node);
    for (final k in (node['kids'] as List?) ?? const []) {
      final r = nodeByPath(Map<String, dynamic>.from(k as Map), path, cur);
      if (r != null) return r;
    }
    return null;
  }

  /// 找到某个命名节点（第一个匹配）
  static Map<String, dynamic>? findNode(Map node, String name) {
    if (node['n'] == name) return Map<String, dynamic>.from(node);
    for (final k in (node['kids'] as List?) ?? const []) {
      final r = findNode(Map<String, dynamic>.from(k as Map), name);
      if (r != null) return r;
    }
    return null;
  }

  static Rect? rectByPath(Map spec, String path) {
    final n = nodeByPath(spec, path);
    if (n == null) return null;
    return n['k'] == 'text' ? effectiveRect(n) : rectOf(n);
  }

  /// 把某个命名节点渲染成独立控件（保持自身尺寸），便于复用到别处
  static Widget? nodeWidget(Map spec, String name, {List<String> hideSuffixes = const []}) {
    final n = findNode(spec, name);
    if (n == null) return null;
    // 隐藏子树中指定名称的节点（后缀匹配），用于把动态组件（如轮播指示点）替换进来。
    final hidden = <String>{};
    if (hideSuffixes.isNotEmpty) {
      collectNamed(n, (p, r, node) {
        for (final s in hideSuffixes) {
          if (p == s || p.endsWith('/$s')) hidden.add(p);
        }
      });
    }
    final layers = collect(n, hidden: hidden);
    final rect = rectOf(n);
    return SizedBox(
      width: rect.width,
      height: rect.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: layers.map((l) => positioned(SpecLayer(l.rect.shift(Offset(-rect.left, -rect.top)), l.build))).toList(),
      ),
    );
  }

  /// 收集所有命名节点的矩形，供热区使用
  static void collectNamed(Map node, void Function(String name, Rect rect, Map node) cb, [List<String> acc = const []]) {
    final n = node['n'];
    final cur = _child(acc, n is String ? n : null);
    if (n is String && !n.startsWith('__')) {
      cb(cur.join('/'), node['k'] == 'text' ? effectiveRect(node) : rectOf(node), node);
    }
    for (final k in (node['kids'] as List?) ?? const []) {
      collectNamed(Map<String, dynamic>.from(k as Map), cb, cur);
    }
  }

  static Widget screen(
    Map spec, {
    Map<String, SpecOverride> overrides = const {},
    Set<String> hidden = const {},
    List<Widget> overlays = const [],
  }) {
    final layers = collect(spec, overrides: overrides, hidden: hidden);
    return SizedBox(
      width: 390,
      height: 844,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ...layers.map(positioned),
          ...overlays,
        ],
      ),
    );
  }
}

/// 背景光斑的缓慢漂移动效（装饰层）。
/// 双轴正弦漂移 + 轻微缩放呼吸 + 透明度浮动，各光斑由名称散列出独立相位与周期
/// （26~42s），错峰漂移避免同步感；振幅控制在 ±6~12 设计像素，保证不干扰阅读。
/// 系统「关闭动画」（无障碍）时完全静止。
class _DriftOrb extends StatefulWidget {
  final Widget child;
  final int seed;
  const _DriftOrb({required this.seed, required this.child});

  @override
  State<_DriftOrb> createState() => _DriftOrbState();
}

class _DriftOrbState extends State<_DriftOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    final s = widget.seed.abs();
    _c = AnimationController(
      vsync: this,
      duration: Duration(seconds: 26 + s % 17),
    )..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    final s = widget.seed.abs();
    final phase = (s % 360) * (math.pi / 180.0);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * 2 * math.pi;
        final amp = 6.0 + (s % 7);
        final dx = math.sin(t + phase) * amp;
        final dy = math.cos(t * 0.8 + phase * 1.7) * amp;
        final scale = 1.0 + 0.05 * math.sin(t * 0.6 + phase);
        final opacity = 0.9 + 0.1 * math.sin(t * 0.5 + phase * 2.1);
        return Opacity(
          opacity: opacity.clamp(0.8, 1.0),
          child: Transform.translate(
            offset: Offset(dx, dy),
            child: Transform.scale(scale: scale, child: widget.child),
          ),
        );
      },
    );
  }
}
