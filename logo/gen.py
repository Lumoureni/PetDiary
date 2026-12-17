# -*- coding: utf-8 -*-
"""爪印日记 LOGO 生成器：猫 + 狗 + 日记本 三元素矢量标志"""
import json, os


def logo_svg(w, h, uid, bg='grad', fg='#FFFBF5', detail='#3A2F28', spine='#E8955A',
             paw='#C96A22', tongue='#E8833A', container='rounded', scale=1.14, spine_op=None):
    """viewBox 1024；container: rounded / square / circle / none"""
    fill = 'url(#g%s)' % uid if bg == 'grad' else bg
    defs = ''
    if bg == 'grad':
        defs = ('<defs><linearGradient id="g%s" x1="0" y1="0" x2="1" y2="1">'
                '<stop offset="0" stop-color="#E8833A"/>'
                '<stop offset="0.55" stop-color="#C96A22"/>'
                '<stop offset="1" stop-color="#8F4416"/></linearGradient></defs>') % uid
    if container == 'circle':
        base = '<circle cx="512" cy="512" r="512" fill="%s"/>' % fill
    elif container == 'square':
        base = '<rect width="1024" height="1024" fill="%s"/>' % fill
    elif container == 'none':
        base = ''
    else:
        base = '<rect width="1024" height="1024" rx="232" fill="%s"/>' % fill

    spine_attr = ('fill="#000000" fill-opacity="%s" stroke="#000000" stroke-opacity="%s"' % (spine_op, spine_op)
                  if spine_op else 'fill="{spine}"')
    ear_attr = ('fill="{fg}" stroke="#000000" stroke-opacity="%s"' % spine_op) if spine_op else ('fill="{fg}" stroke="{spine}"')

    body = (
        '<g transform="translate(512 512) scale(SCALE) translate(-512 -512)">'
        '<path d="M253 322 L265 226 L337 286 Z" fill="{fg}"/>'
        '<path d="M405 322 L393 226 L321 286 Z" fill="{fg}"/>'
        '<circle cx="329" cy="392" r="108" fill="{fg}"/>'
        '<circle cx="293" cy="384" r="11" fill="{detail}"/>'
        '<circle cx="365" cy="384" r="11" fill="{detail}"/>'
        '<path d="M319 404 L339 404 L329 418 Z" fill="{detail}"/>'
        '<path d="M309 432 Q319 444 329 430 Q339 444 349 432" stroke="{detail}" stroke-width="7" stroke-linecap="round" fill="none"/>'
        '<ellipse cx="521" cy="376" rx="42" ry="104" transform="rotate(12 521 376)" EAR stroke-width="7"/>'
        '<ellipse cx="753" cy="376" rx="42" ry="104" transform="rotate(-12 753 376)" EAR stroke-width="7"/>'
        '<circle cx="637" cy="392" r="108" fill="{fg}"/>'
        '<circle cx="601" cy="380" r="11" fill="{detail}"/>'
        '<circle cx="673" cy="380" r="11" fill="{detail}"/>'
        '<ellipse cx="637" cy="408" rx="20" ry="15" fill="{detail}"/>'
        '<path d="M613 438 Q637 460 661 438" stroke="{detail}" stroke-width="7" stroke-linecap="round" fill="none"/>'
        '<path d="M626 452 H648 V468 A11 11 0 0 1 626 468 Z" fill="{tongue}"/>'
        '<rect x="190" y="470" width="644" height="372" rx="48" fill="{fg}"/>'
        '<path d="M190 518 Q190 470 238 470 L262 470 L262 842 L238 842 Q190 842 190 794 Z" SPINE/>'
        '<ellipse cx="548" cy="700" rx="60" ry="50" fill="{paw}"/>'
        '<ellipse cx="466" cy="628" rx="27" ry="31" transform="rotate(-18 466 628)" fill="{paw}"/>'
        '<ellipse cx="516" cy="592" rx="27" ry="31" transform="rotate(-6 516 592)" fill="{paw}"/>'
        '<ellipse cx="580" cy="592" rx="27" ry="31" transform="rotate(6 580 592)" fill="{paw}"/>'
        '<ellipse cx="630" cy="628" rx="27" ry="31" transform="rotate(18 630 628)" fill="{paw}"/>'
        '</g>'
    ).replace('SCALE', str(scale)).replace('EAR', ear_attr).replace('SPINE', spine_attr) \
     .format(fg=fg, detail=detail, spine=spine, paw=paw, tongue=tongue)

    return ('<svg width="%d" height="%d" viewBox="0 0 1024 1024" fill="none" '
            'xmlns="http://www.w3.org/2000/svg">%s%s%s</svg>') % (w, h, defs, base, body)


def simple_svg(w, h, uid):
    """24px 极限尺寸简化形：仅日记本 + 爪印"""
    return ('<svg width="%d" height="%d" viewBox="0 0 1024 1024" fill="none" xmlns="http://www.w3.org/2000/svg">'
            '<defs><linearGradient id="gs%s" x1="0" y1="0" x2="1" y2="1">'
            '<stop offset="0" stop-color="#E8833A"/><stop offset="0.55" stop-color="#C96A22"/>'
            '<stop offset="1" stop-color="#8F4416"/></linearGradient></defs>'
            '<rect width="1024" height="1024" rx="232" fill="url(#gs%s)"/>'
            '<g transform="translate(512 512) scale(1.22) translate(-512 -656)">'
            '<rect x="190" y="470" width="644" height="372" rx="48" fill="#FFFBF5"/>'
            '<path d="M190 518 Q190 470 238 470 L262 470 L262 842 L238 842 Q190 842 190 794 Z" fill="#E8955A"/>'
            '<ellipse cx="548" cy="700" rx="60" ry="50" fill="#C96A22"/>'
            '<ellipse cx="466" cy="628" rx="27" ry="31" transform="rotate(-18 466 628)" fill="#C96A22"/>'
            '<ellipse cx="516" cy="592" rx="27" ry="31" transform="rotate(-6 516 592)" fill="#C96A22"/>'
            '<ellipse cx="580" cy="592" rx="27" ry="31" transform="rotate(6 580 592)" fill="#C96A22"/>'
            '<ellipse cx="630" cy="628" rx="27" ry="31" transform="rotate(18 630 628)" fill="#C96A22"/>'
            '</g></svg>') % (w, h, uid, uid)


def F(name, **kw):
    d = {"type": "frame", "name": name}; d.update(kw); return d


def T(name, content, size, style, color, **kw):
    d = {"type": "text", "name": name, "content": content, "fontSize": size,
         "fontName": {"family": "Noto Sans SC", "style": style}, "fill": color}
    d.update(kw); return d


def S(name, w, h, svg, **kw):
    d = {"type": "frame", "name": name, "layout": "none", "width": w, "height": h, "svg": svg}
    d.update(kw); return d


def j(o):
    return json.dumps(o, ensure_ascii=False, separators=(',', ':'))


def card(name, title):
    return [
        '%s=I("__BOARD__",%s)' % (name, j(F(name + " " + title, layout="vertical", width="fill_container",
            height="hug_contents", gap=24, padding=32, fill="#FFFFFF", cornerRadius=24,
            stroke="#E9E2D9", strokeWeight=1))),
        '%sh=I(%s,%s)' % (name, name, j(T("小标题", title, 16, "Bold", "#2E2621"))),
    ]


os.makedirs('logo/chunks', exist_ok=True)
CH = {}

# ============ 01 主标志 ============
o = card('s1', '01 · 主标志')
o.append('s1r=I(s1,%s)' % j(F("主体行", layout="horizontal", width="fill_container", height="hug_contents",
                             gap=48, counterAxisAlignItems="CENTER")))
o.append('s1i=I(s1r,%s)' % j(S("主标志", 400, 400, logo_svg(400, 400, 'main'))))
o.append('s1t=I(s1r,%s)' % j(F("释义", layout="vertical", width="fill_container", height="hug_contents", gap=14)))
IDEA = [("日记本", "承载「记录」功能，封面爪印点题品牌名"),
        ("猫", "左上方探头，尖耳、圆脸、三角鼻"),
        ("狗", "右上方探头，垂耳、椭圆鼻、吐舌，辨识度与猫拉开"),
        ("色彩", "奶油橙渐变底 + 米白主体，延续 App 现有暖色体系")]
for i, (a, b) in enumerate(IDEA, 1):
    o.append('id%d=I(s1t,%s)' % (i, j(F("释义%d" % i, layout="vertical", width="fill_container",
                                         height="hug_contents", gap=3))))
    o.append('id%da=I(id%d,%s)' % (i, i, j(T("释义名", a, 13, "Bold", "#C96A22"))))
    o.append('id%db=I(id%d,%s)' % (i, i, j(T("释义说明", b, 12, "Regular", "#65564A", width="fill_container"))))
CH['c01'] = o

# ============ 02 App 图标容器 ============
o = card('s2', '02 · App 图标容器')
o.append('s2r=I(s2,%s)' % j(F("容器行", layout="horizontal", width="fill_container", height="hug_contents",
                             gap=40, counterAxisAlignItems="MIN")))
CONTAINERS = [("圆角方形 · iOS / 主流桌面", 'rounded'),
              ("正方形 · Android 自适应", 'square'),
              ("圆形 · Android 圆形图标", 'circle')]
for i, (label, cont) in enumerate(CONTAINERS, 1):
    sc = 1.0 if cont == 'circle' else 1.14
    o.append('s2c%d=I(s2r,%s)' % (i, j(F("容器%d" % i, layout="vertical", width="fill_container",
                                         height="hug_contents", gap=14, counterAxisAlignItems="CENTER"))))
    o.append('s2i%d=I(s2c%d,%s)' % (i, i, j(S("图标%d" % i, 220, 220, logo_svg(220, 220, 'c%d' % i,
                                                       container=cont, scale=sc)))))
    o.append('s2t%d=I(s2c%d,%s)' % (i, i, j(T("容器说明", label, 12, "Medium", "#65564A", textAlignHorizontal="CENTER"))))
CH['c02'] = o

# ============ 03 横版 / 竖版组合 ============
o = card('s3', '03 · 横版 / 竖版组合')
o.append('s3r=I(s3,%s)' % j(F("组合行", layout="horizontal", width="fill_container", height="hug_contents",
                             gap=48, counterAxisAlignItems="CENTER")))
o.append('s3hx=I(s3r,%s)' % j(F("横版区", layout="vertical", width="fill_container", height="hug_contents",
                              gap=16, padding=28, fill="#FFFBF5", cornerRadius=20, stroke="#F1E3D2", strokeWeight=1)))
o.append('s3hl=I(s3hx,%s)' % j(F("横版组合", layout="horizontal", width="fill_container", height="hug_contents",
                               gap=20, counterAxisAlignItems="CENTER", primaryAxisAlignItems="CENTER")))
o.append('s3hi=I(s3hl,%s)' % j(S("横版图标", 120, 120, logo_svg(120, 120, 'hl'))))
o.append('s3ht=I(s3hl,%s)' % j(T("横版字标", "爪印日记", 52, "Bold", "#3A2F28")))
o.append('s3hn=I(s3hx,%s)' % j(T("横版说明", "横版组合 · 图标与字标间距 = 图标高度的 1/6，用于导航栏、页眉、单行场景",
                               12, "Regular", "#65564A", width="fill_container")))
o.append('s3v=I(s3r,%s)' % j(F("竖版区", layout="vertical", width="fill_container", height="hug_contents",
                              gap=16, padding=28, fill="#FFFBF5", cornerRadius=20, stroke="#F1E3D2", strokeWeight=1)))
o.append('s3vl=I(s3v,%s)' % j(F("竖版组合", layout="vertical", width="fill_container", height="hug_contents",
                               gap=18, counterAxisAlignItems="CENTER", primaryAxisAlignItems="CENTER")))
o.append('s3vi=I(s3vl,%s)' % j(S("竖版图标", 150, 150, logo_svg(150, 150, 'vl'))))
o.append('s3vt=I(s3vl,%s)' % j(T("竖版字标", "爪印日记", 40, "Bold", "#3A2F28")))
o.append('s3vn=I(s3v,%s)' % j(T("竖版说明", "竖版组合 · 用于启动页、登录页、品牌主视觉",
                               12, "Regular", "#65564A", width="fill_container", textAlignHorizontal="CENTER")))
CH['c03'] = o

# ============ 04 单色与多色版本 ============
o = card('s4', '04 · 单色与多色版本')
o.append('s4r=I(s4,%s)' % j(F("版本行", layout="horizontal", width="fill_container", height="hug_contents",
                             gap=24, counterAxisAlignItems="MIN")))
VERSIONS = [("全彩 · 首选", "奶油橙渐变底 + 米白主体", dict(bg='grad'), "#F5F3F0"),
            ("反白 · 深底", "米白主体，用于深色背景", dict(container='none', fg='#FFFBF5', detail='#3A2F28',
                                                     paw='#3A2F28', tongue='#3A2F28', spine_op=0.12), "#3A2F28"),
            ("单色橙底", "纯白主体，用于品牌橙背景", dict(container='none', fg='#FFFFFF', detail='#E8833A',
                                                    paw='#E8833A', tongue='#E8833A', spine_op=0.12), "#E8833A"),
            ("单色墨黑", "纯白主体，用于印刷 / 传真", dict(container='none', fg='#FFFFFF', detail='#2E2621',
                                                    paw='#2E2621', tongue='#2E2621', spine_op=0.12), "#2E2621"),
            ("单色品牌橙", "品牌橙主体，用于浅色背景", dict(container='none', fg='#C96A22', detail='#FFFFFF',
                                                     paw='#FFFFFF', tongue='#FFFFFF', spine_op=0.14), "#FFFFFF")]
for i, (label, desc, kw, stage) in enumerate(VERSIONS, 1):
    o.append('s4c%d=I(s4r,%s)' % (i, j(F("版本%d" % i, layout="vertical", width="fill_container",
                                         height="hug_contents", gap=12, counterAxisAlignItems="CENTER"))))
    o.append('s4s%d=I(s4c%d,%s)' % (i, i, j(F("展示台%d" % i, layout="horizontal", width="fill_container", height=176,
                                             primaryAxisAlignItems="CENTER", counterAxisAlignItems="CENTER",
                                             fill=stage, cornerRadius=16))))
    o.append('s4i%d=I(s4s%d,%s)' % (i, i, j(S("图标%d" % i, 120, 120, logo_svg(120, 120, 'v%d' % i, **kw)))))
    o.append('s4t%d=I(s4c%d,%s)' % (i, i, j(T("版本名", label, 13, "Bold", "#2E2621", textAlignHorizontal="CENTER"))))
    o.append('s4d%d=I(s4c%d,%s)' % (i, i, j(T("版本说明", desc, 11, "Regular", "#65564A",
                                             width="fill_container", textAlignHorizontal="CENTER"))))
CH['c04'] = o

# ============ 05 安全区与最小尺寸 ============
o = card('s5', '05 · 安全区与最小尺寸')
o.append('s5r=I(s5,%s)' % j(F("规范行", layout="horizontal", width="fill_container", height="hug_contents",
                             gap=48, counterAxisAlignItems="CENTER")))
o.append('s5a=I(s5r,%s)' % j(F("安全区", layout="vertical", width="fill_container", height="hug_contents",
                              gap=16, counterAxisAlignItems="CENTER")))
safe_svg = ('<svg width="300" height="300" viewBox="0 0 1024 1024" fill="none" xmlns="http://www.w3.org/2000/svg">'
            '<rect x="24" y="24" width="976" height="976" rx="24" fill="none" stroke="#C96A22" stroke-width="4" stroke-dasharray="14 12"/>'
            '<rect x="128" y="128" width="768" height="768" rx="20" fill="none" stroke="#BBAE9F" stroke-width="3" stroke-dasharray="8 8"/>'
            '<path d="M128 128 L896 128 M128 896 L896 896 M128 128 L128 896 M896 128 L896 896" stroke="#C96A22" stroke-width="3" opacity="0.35"/>'
            '</svg>')
o.append('s5ai=I(s5a,%s)' % j(S("安全区网格", 300, 300, safe_svg)))
o.append('s5at=I(s5a,%s)' % j(T("安全区说明", "安全区 = 图标边长的 1/8，四周不得侵入其他元素",
                               12, "Medium", "#65564A", textAlignHorizontal="CENTER")))
o.append('s5m=I(s5r,%s)' % j(F("最小尺寸", layout="vertical", width="fill_container", height="hug_contents",
                              gap=20)))
SIZES = [(96, "96 px", "应用图标 / 启动页", False), (48, "48 px", "列表头像 / 导航", False),
         (32, "32 px", "小图标极限", False), (24, "24 px", "改用简化形：仅日记本 + 爪印", True)]
for i, (px, label, use, simp) in enumerate(SIZES, 1):
    o.append('s5m%d=I(s5m,%s)' % (i, j(F("尺寸%d" % i, layout="horizontal", width="fill_container",
                                         height="hug_contents", gap=20, counterAxisAlignItems="CENTER"))))
    _svg = simple_svg(px, px, 'ms%d' % i) if simp else logo_svg(px, px, 'm%d' % i)
    o.append('s5mi%d=I(s5m%d,%s)' % (i, i, j(S("图标%d" % i, px, px, _svg))))
    o.append('s5mt%d=I(s5m%d,%s)' % (i, i, j(T("尺寸标签", label, 13, "Bold", "#2E2621"))))
    o.append('s5md%d=I(s5m%d,%s)' % (i, i, j(T("尺寸用途", use, 12, "Regular", "#65564A"))))
CH['c05'] = o

# ============ 06 禁例 ============
o = card('s6', '06 · 使用禁例')
o.append('s6r=I(s6,%s)' % j(F("禁例行", layout="horizontal", width="fill_container", height="hug_contents",
                             gap=20, counterAxisAlignItems="MIN")))
DONTS = [("不要拉伸变形", "必须等比缩放", 'stretch'),
         ("不要旋转", "保持正向", 'rotate'),
         ("不要更改配色", "仅用本页定义的颜色", 'recolor'),
         ("不要加描边", "标志自带轮廓", 'stroke'),
         ("不要叠在低对比底上", "主体与底色对比 ≥ 3:1", 'lowcontrast'),
         ("不要在标志上叠文字", "标志本身已是完整图形", 'overlay')]
for i, (label, desc, kind) in enumerate(DONTS, 1):
    o.append('s6c%d=I(s6r,%s)' % (i, j(F("禁例%d" % i, layout="vertical", width="fill_container",
                                         height="hug_contents", gap=10, counterAxisAlignItems="CENTER"))))
    o.append('s6s%d=I(s6c%d,%s)' % (i, i, j(F("禁例台%d" % i, layout="horizontal", width="fill_container", height=132,
                                             primaryAxisAlignItems="CENTER", counterAxisAlignItems="CENTER",
                                             fill="#FFF6F2", cornerRadius=16))))
    if kind == 'stretch':
        node = S("错误示范%d" % i, 180, 90, logo_svg(180, 90, 'd1', container='none', scale=1.14))
    elif kind == 'rotate':
        node = S("错误示范%d" % i, 100, 100, logo_svg(100, 100, 'd2', container='none', scale=1.14), rotation=18)
    elif kind == 'recolor':
        node = S("错误示范%d" % i, 100, 100, logo_svg(100, 100, 'd3', bg='#8B78CC', fg='#E9E4F6',
                                                      detail='#5546A0', spine='#B8A3E0', paw='#8B78CC',
                                                      tongue='#E9E4F6', container='none', scale=1.14))
    elif kind == 'stroke':
        node = S("错误示范%d" % i, 100, 100, logo_svg(100, 100, 'd4', container='none', scale=1.14),
                 stroke="#2E2621", strokeWeight=6)
    elif kind == 'lowcontrast':
        node = S("错误示范%d" % i, 100, 100, logo_svg(100, 100, 'd5', bg='#F6D9BC', fg='#F9E4D0',
                                                      detail='#F0C9A6', spine='#F6D9BC', paw='#F0C9A6',
                                                      tongue='#F6D9BC', container='none', scale=1.14))
    else:
        node = S("错误示范%d" % i, 100, 100, logo_svg(100, 100, 'd6', container='none', scale=1.14))
    o.append('s6i%d=I(s6s%d,%s)' % (i, i, j(node)))
    if kind == 'overlay':
        o.append('s6o%d=I(s6s%d,%s)' % (i, i, j(T("叠加文字", "爪印日记", 20, "Bold", "#2E2621",
                                                  x=26, y=46))))
    o.append('s6x%d=I(s6c%d,%s)' % (i, i, j(T("禁止标记", "✕ " + label, 13, "Bold", "#C0392B",
                                             textAlignHorizontal="CENTER"))))
    o.append('s6d%d=I(s6c%d,%s)' % (i, i, j(T("禁例说明", desc, 11, "Regular", "#65564A",
                                             width="fill_container", textAlignHorizontal="CENTER"))))
CH['c06'] = o

for k, v in CH.items():
    open('logo/chunks/%s.txt' % k, 'w', encoding='utf-8').write('\n'.join(v))
    print(k, len(v), 'ops')
