# -*- coding: utf-8 -*-
"""爪印日记 新标志规范板 —— batch_edit 操作分块生成器（每块 ≤ 25 条）

CH[k] = (header_ops, [item_ops, ...], {binding: placeholder})
续批不能引用上一批的 binding，改用占位符，执行前替换成真实节点 ID。
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen import logo_svg, simple_svg, ORANGE, ORANGE_L, ORANGE_LL, ORANGE_D, BROWN, CREAM

INK = '#2E2621'
SUB = '#65564A'
LINE = '#E9E2D9'
PANEL = '#FFFBF5'
PANEL_LINE = '#F1E3D2'


def F(name, **kw):
    d = {"type": "frame", "name": name}
    d.update(kw)
    return d


def T(name, content, size, style, color, **kw):
    d = {"type": "text", "name": name, "content": content, "fontSize": size,
         "fontName": {"family": "Noto Sans SC", "style": style}, "fill": color}
    d.update(kw)
    return d


def S(name, w, h, svg, **kw):
    d = {"type": "frame", "name": name, "layout": "none", "width": w, "height": h, "svg": svg}
    d.update(kw)
    return d


def j(o):
    return json.dumps(o, ensure_ascii=False, separators=(',', ':'))


def card(name, title):
    return [
        '%s=I("__BOARD__",%s)' % (name, j(F(name + " " + title, layout="vertical",
            width="fill_container", height="hug_contents", gap=24, padding=32,
            fill="#FFFFFF", cornerRadius=24, stroke=LINE, strokeWeight=1))),
        '%sh=I(%s,%s)' % (name, name, j(T("小标题", title, 16, "Bold", INK))),
    ]


def col(name, parent, **kw):
    d = dict(layout="vertical", width="fill_container", height="hug_contents",
             gap=kw.pop('gap', 12), counterAxisAlignItems=kw.pop('align', "CENTER"))
    d.update(kw)
    return '%s=I(%s,%s)' % (name, parent, j(F(name, **d)))


def logo_op(name, parent, size, svg):
    return '%s=I(%s,%s)' % (name, parent, j(S(name, size, size, svg)))


CH = {}

# ---------- 00 标题区 ----------
h = ['t0=I("__BOARD__",%s)' % j(F("标题区", layout="vertical", width="fill_container",
                                  height="hug_contents", gap=8)),
     't1=I(t0,%s)' % j(T("主标题", "爪印日记 · 标志设计规范", 34, "Bold", INK)),
     't2=I(t0,%s)' % j(T("副标题", "徽章式线稿标志：圆环内，猫与狗系着领结，从摊开的日记本上沿探头。"
                                   "橙色圆环与书页承载「记录」，深咖剪影承载「猫狗」。",
                               14, "Regular", SUB, width="fill_container"))]
CH['c00'] = (h, [], {})

# ---------- 01 主标志 ----------
h = card('s1', '01 · 主标志')
h.append('s1r=I(s1,%s)' % j(F("主体行", layout="horizontal", width="fill_container",
                             height="hug_contents", gap=48, counterAxisAlignItems="CENTER")))
h.append(logo_op('s1i', 's1r', 400, logo_svg(400, 'main')))
h.append('s1t=I(s1r,%s)' % j(F("释义", layout="vertical", width="fill_container",
                              height="hug_contents", gap=14)))
IDEA = [("圆环", "徽章式外环，底部开口由日记本封面下沿闭合，形成完整轮廓"),
        ("猫", "左侧正面剪影，尖耳、圆头，与狗拉开姿态差异"),
        ("狗", "右侧侧面剪影，垂耳、吻部朝右，耳部以开放弧线分隔"),
        ("领结", "居中系于封面顶弧，串联猫与狗，是视觉焦点"),
        ("日记本", "摊开的书页与文字线，点明「记录」这一核心功能"),
        ("色彩", "品牌橙 #C96A22 + 深暖咖 #3A2F28 + 米白 #FFFBF5，延续 App 暖色体系")]
for i, (a, b) in enumerate(IDEA, 1):
    h.append('id%d=I(s1t,%s)' % (i, j(F("释义%d" % i, layout="vertical", width="fill_container",
                                         height="hug_contents", gap=3))))
    h.append('id%da=I(id%d,%s)' % (i, i, j(T("释义名", a, 13, "Bold", ORANGE))))
    h.append('id%db=I(id%d,%s)' % (i, i, j(T("释义说明", b, 12, "Regular", SUB,
                                             width="fill_container"))))
CH['c01'] = (h, [], {})

# ---------- 02 App 图标容器 ----------
h = card('s2', '02 · App 图标容器')
h.append('s2r=I(s2,%s)' % j(F("容器行", layout="horizontal", width="fill_container",
                             height="hug_contents", gap=40, counterAxisAlignItems="MIN")))
CONTAINERS = [("圆角方形 · iOS / 主流桌面", 'rounded', 1.0),
              ("正方形 · Android 自适应", 'square', 1.0),
              ("圆形 · Android 圆形图标", 'circle', 0.94)]
for i, (label, cont, sc) in enumerate(CONTAINERS, 1):
    h.append(col('s2c%d' % i, 's2r', gap=14))
    svg = logo_svg(220, 'c%d' % i, container=cont, ink=CREAM, fig=CREAM, page=CREAM,
                   bow='#FFD9B0', accent='#F0A468', gap=ORANGE, cover=ORANGE, scale=sc)
    h.append(logo_op('s2i%d' % i, 's2c%d' % i, 220, svg))
    h.append('s2t%d=I(s2c%d,%s)' % (i, i, j(T("容器说明", label, 12, "Medium", SUB,
                                             textAlignHorizontal="CENTER"))))
CH['c02'] = (h, [], {})

# ---------- 03 横版 / 竖版组合 ----------
h = card('s3', '03 · 横版 / 竖版组合')
h.append('s3r=I(s3,%s)' % j(F("组合行", layout="horizontal", width="fill_container",
                             height="hug_contents", gap=48, counterAxisAlignItems="CENTER")))
h.append('s3hx=I(s3r,%s)' % j(F("横版区", layout="vertical", width="fill_container",
                               height="hug_contents", gap=16, padding=28, fill=PANEL,
                               cornerRadius=20, stroke=PANEL_LINE, strokeWeight=1)))
h.append('s3hl=I(s3hx,%s)' % j(F("横版组合", layout="horizontal", width="fill_container",
                                height="hug_contents", gap=20, counterAxisAlignItems="CENTER",
                                primaryAxisAlignItems="CENTER")))
h.append(logo_op('s3hi', 's3hl', 120, logo_svg(120, 'hl')))
h.append('s3ht=I(s3hl,%s)' % j(T("横版字标", "爪印日记", 52, "Bold", BROWN)))
h.append('s3hn=I(s3hx,%s)' % j(T("横版说明", "横版组合 · 图标与字标间距 = 图标高度的 1/6，用于导航栏、页眉、单行场景",
                                12, "Regular", SUB, width="fill_container")))
h.append('s3v=I(s3r,%s)' % j(F("竖版区", layout="vertical", width="fill_container",
                              height="hug_contents", gap=16, padding=28, fill=PANEL,
                              cornerRadius=20, stroke=PANEL_LINE, strokeWeight=1)))
h.append('s3vl=I(s3v,%s)' % j(F("竖版组合", layout="vertical", width="fill_container",
                               height="hug_contents", gap=18, counterAxisAlignItems="CENTER",
                               primaryAxisAlignItems="CENTER")))
h.append(logo_op('s3vi', 's3vl', 150, logo_svg(150, 'vl')))
h.append('s3vt=I(s3vl,%s)' % j(T("竖版字标", "爪印日记", 40, "Bold", BROWN)))
h.append('s3vn=I(s3v,%s)' % j(T("竖版说明", "竖版组合 · 用于启动页、登录页、品牌主视觉",
                               12, "Regular", SUB, width="fill_container",
                               textAlignHorizontal="CENTER")))
CH['c03'] = (h, [], {})

# ---------- 04 单色与多色版本 ----------
h = card('s4', '04 · 单色与多色版本')
h.append('s4r=I(s4,%s)' % j(F("版本行", layout="horizontal", width="fill_container",
                             height="hug_contents", gap=24, counterAxisAlignItems="MIN")))
VERSIONS = [
    ("双色 · 首选", "深咖剪影 + 品牌橙线稿", "#F5F3F0", dict()),
    ("反白 · 橙渐变底", "米白图形，用于品牌橙背景", ORANGE,
     dict(ink=CREAM, fig=CREAM, page=CREAM, bow='#FFD9B0', accent='#F0A468', gap=ORANGE,
          cover=ORANGE)),
    ("反白 · 深咖底", "米白图形，用于深色背景", BROWN,
     dict(ink=CREAM, fig=CREAM, page=CREAM, bow=CREAM, accent='#F0A468', gap=BROWN,
          cover=BROWN)),
    ("单色墨黑", "印刷 / 传真 / 单色压印", "#FFFFFF",
     dict(ink='#2E2621', fig='#2E2621', page='#FFFFFF', bow='#2E2621', accent='#2E2621',
          gap='#FFFFFF', cover='#FFFFFF')),
]
items = []
for i, (label, desc, stage, kw) in enumerate(VERSIONS, 1):
    it = [col('s4c%d' % i, 's4r', gap=12),
          's4s%d=I(s4c%d,%s)' % (i, i, j(F("展示台%d" % i, layout="horizontal",
                                           width="fill_container", height=176,
                                           primaryAxisAlignItems="CENTER",
                                           counterAxisAlignItems="CENTER", fill=stage,
                                           cornerRadius=16))),
          logo_op('s4i%d' % i, 's4s%d' % i, 120, logo_svg(120, 'v%d' % i, **kw)),
          's4t%d=I(s4c%d,%s)' % (i, i, j(T("版本名", label, 13, "Bold", INK,
                                           textAlignHorizontal="CENTER"))),
          's4d%d=I(s4c%d,%s)' % (i, i, j(T("版本说明", desc, 11, "Regular", SUB,
                                           width="fill_container",
                                           textAlignHorizontal="CENTER")))]
    items.append(it)
CH['c04'] = (h, items, {'s4r': '@@s4r@@'})

# ---------- 05 安全区与最小尺寸 ----------
h = card('s5', '05 · 安全区与最小尺寸')
h.append('s5r=I(s5,%s)' % j(F("规范行", layout="horizontal", width="fill_container",
                             height="hug_contents", gap=48, counterAxisAlignItems="CENTER")))
h.append(col('s5a', 's5r', gap=16))
safe_svg = ('<svg width="300" height="300" viewBox="0 0 1024 1024" fill="none" '
            'xmlns="http://www.w3.org/2000/svg">'
            '<rect x="24" y="24" width="976" height="976" rx="24" fill="none" '
            'stroke="#C96A22" stroke-width="4" stroke-dasharray="14 12"/>'
            '<rect x="128" y="128" width="768" height="768" rx="20" fill="none" '
            'stroke="#BBAE9F" stroke-width="3" stroke-dasharray="8 8"/>'
            '<path d="M128 128 L896 128 M128 896 L896 896 M128 128 L128 896 M896 128 L896 896" '
            'stroke="#C96A22" stroke-width="3" opacity="0.35"/></svg>')
h.append('s5ai=I(s5a,%s)' % j(S("安全区网格", 300, 300, safe_svg)))
h.append('s5at=I(s5a,%s)' % j(T("安全区说明", "安全区 = 标志边长的 1/8，四周不得侵入其他元素",
                               12, "Medium", SUB, textAlignHorizontal="CENTER")))
h.append('s5m=I(s5r,%s)' % j(F("最小尺寸", layout="vertical", width="fill_container",
                              height="hug_contents", gap=20)))
SIZES = [(96, "96 px", "应用图标 / 启动页", False),
         (48, "48 px", "列表头像 / 导航", False),
         (32, "32 px", "小图标极限", True),
         (24, "24 px", "改用简化形：加粗圆环、去掉细节", True)]
items = []
for i, (px, label, use, simp) in enumerate(SIZES, 1):
    svg = (simple_svg(px, 'ms%d' % i) if simp else logo_svg(px, 'm%d' % i))
    items.append([
        's5m%d=I(s5m,%s)' % (i, j(F("尺寸%d" % i, layout="horizontal", width="fill_container",
                                    height="hug_contents", gap=20,
                                    counterAxisAlignItems="CENTER"))),
        logo_op('s5mi%d' % i, 's5m%d' % i, px, svg),
        's5mt%d=I(s5m%d,%s)' % (i, i, j(T("尺寸标签", label, 13, "Bold", INK))),
        's5md%d=I(s5m%d,%s)' % (i, i, j(T("尺寸用途", use, 12, "Regular", SUB)))])
CH['c05'] = (h, items, {'s5m': '@@s5m@@'})

# ---------- 06 使用禁例 ----------
h = card('s6', '06 · 使用禁例')
h.append('s6r=I(s6,%s)' % j(F("禁例行", layout="horizontal", width="fill_container",
                             height="hug_contents", gap=20, counterAxisAlignItems="MIN")))
DONTS = [("不要拉伸变形", "必须等比缩放", 'stretch'),
         ("不要旋转", "保持正向", 'rotate'),
         ("不要更改配色", "仅用本页定义的颜色", 'recolor'),
         ("不要加描边", "标志自带轮廓", 'stroke'),
         ("不要叠在低对比底上", "主体与底色对比 ≥ 3:1", 'lowcontrast'),
         ("不要在标志上叠文字", "标志本身已是完整图形", 'overlay')]
items = []
for i, (label, desc, kind) in enumerate(DONTS, 1):
    if kind == 'stretch':
        node = S("错误示范%d" % i, 180, 90, logo_svg(180, 'd1'))
    elif kind == 'rotate':
        node = S("错误示范%d" % i, 100, 100, logo_svg(100, 'd2'), rotation=18)
    elif kind == 'recolor':
        node = S("错误示范%d" % i, 100, 100,
                 logo_svg(100, 'd3', ink='#8B78CC', fig='#5546A0', page='#F3F0FC',
                          bow='#8B78CC', accent='#B8A3E0', gap='#F3F0FC', cover='#F3F0FC'))
    elif kind == 'stroke':
        node = S("错误示范%d" % i, 100, 100, logo_svg(100, 'd4'), stroke=INK, strokeWeight=6)
    elif kind == 'lowcontrast':
        node = S("错误示范%d" % i, 100, 100,
                 logo_svg(100, 'd5', ink='#F0C9A6', fig='#F6D9BC', page='#FBEBDD',
                          bow='#F0C9A6', accent='#F6D9BC', gap='#FBEBDD', cover='#FBEBDD'))
    else:
        node = S("错误示范%d" % i, 100, 100, logo_svg(100, 'd6'))
    it = [col('s6c%d' % i, 's6r', gap=10),
          's6s%d=I(s6c%d,%s)' % (i, i, j(F("禁例台%d" % i, layout="horizontal",
                                           width="fill_container", height=132,
                                           primaryAxisAlignItems="CENTER",
                                           counterAxisAlignItems="CENTER", fill="#FFF6F2",
                                           cornerRadius=16))),
          's6i%d=I(s6s%d,%s)' % (i, i, j(node))]
    if kind == 'overlay':
        it.append('s6o%d=I(s6s%d,%s)' % (i, i, j(T("叠加文字", "爪印日记", 20, "Bold", INK,
                                                  x=22, y=46))))
    it.append('s6x%d=I(s6c%d,%s)' % (i, i, j(T("禁止标记", "✕ " + label, 13, "Bold", "#C0392B",
                                               textAlignHorizontal="CENTER"))))
    it.append('s6d%d=I(s6c%d,%s)' % (i, i, j(T("禁例说明", desc, 11, "Regular", SUB,
                                               width="fill_container",
                                               textAlignHorizontal="CENTER"))))
    items.append(it)
CH['c06'] = (h, items, {'s6r': '@@s6r@@'})

# ---------- 07 色彩规范 ----------
h = card('s7', '07 · 色彩规范')
h.append('s7r=I(s7,%s)' % j(F("色卡行", layout="horizontal", width="fill_container",
                             height="hug_contents", gap=20, counterAxisAlignItems="MIN")))
COLORS = [("品牌橙", "#C96A22", "线稿主色 / 圆环 / 书页描边", "#FFFFFF"),
          ("浅橙", "#E8833A", "领结 / 图标底渐变起点", "#FFFFFF"),
          ("书页线", "#E8955A", "书页文字线（浅底版）", "#FFFFFF"),
          ("深橙", "#8F4416", "图标底渐变终点", "#FFFFFF"),
          ("深暖咖", "#3A2F28", "猫狗剪影 / 深色底", "#FFFFFF"),
          ("米白", "#FFFBF5", "书页 / 反白图形", INK)]
items = []
for i, (name, hexv, use, fg) in enumerate(COLORS, 1):
    items.append([
        col('s7c%d' % i, 's7r', gap=10, align="MIN"),
        's7s%d=I(s7c%d,%s)' % (i, i, j(F("色块%d" % i, layout="vertical",
                                         width="fill_container", height=96, padding=12,
                                         fill=hexv, cornerRadius=14,
                                         primaryAxisAlignItems="SPACE_BETWEEN"))),
        's7n%d=I(s7s%d,%s)' % (i, i, j(T("色名", name, 13, "Bold", fg))),
        's7h%d=I(s7s%d,%s)' % (i, i, j(T("色值", hexv, 12, "Medium", fg))),
        's7u%d=I(s7c%d,%s)' % (i, i, j(T("用途", use, 11, "Regular", SUB,
                                         width="fill_container")))])
CH['c07'] = (h, items, {'s7r': '@@s7r@@'})

# ---------- 打包 ----------
os.makedirs('logo2/chunks', exist_ok=True)
for f in os.listdir('logo2/chunks'):
    os.remove(os.path.join('logo2/chunks', f))
MAXOPS = 25
total = 0
for k, (header, items, ph) in CH.items():
    batches = []
    cur = list(header)
    for it in items:
        if len(cur) + len(it) > MAXOPS:
            batches.append(cur)
            cur = []
        cur.extend(it)
    if cur:
        batches.append(cur)
    for n, b in enumerate(batches, 1):
        if n > 1:
            out = []
            for line in b:
                for bind, token in ph.items():
                    line = line.replace('I(%s,' % bind, 'I(%s,' % token)
                out.append(line)
            b = out
        fn = 'logo2/chunks/%s_%d.txt' % (k, n)
        open(fn, 'w', encoding='utf-8').write('\n'.join(b))
        total += len(b)
        print('%s_%d' % (k, n), len(b), 'ops')
print('total', total)
