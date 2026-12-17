# -*- coding: utf-8 -*-
"""爪印日记 新LOGO：圆环 + 猫 + 狗 + 领结 + 打开的日记本（线稿风 · 暖色美化版）

SVG 体积优化：缩放烘焙进路径坐标，同色同样式路径合并为单条 path。
"""
import math, os, re

ORANGE = '#C96A22'
ORANGE_L = '#E8833A'
ORANGE_LL = '#E8955A'
ORANGE_D = '#8F4416'
BROWN = '#3A2F28'
CREAM = '#FFFBF5'

RING_C = (512, 500)
RING_R = 455
RING_W = 40
GAP_DEG = 54.5


def _pt(deg):
    a = math.radians(deg)
    return (RING_C[0] + RING_R * math.cos(a), RING_C[1] + RING_R * math.sin(a))


RING_L = _pt(180 - GAP_DEG)
RING_R_PT = _pt(GAP_DEG)

RING = 'M%.1f %.1f A%d %d 0 1 0 %.1f %.1f' % (
    RING_R_PT[0], RING_R_PT[1], RING_R, RING_R, RING_L[0], RING_L[1])

BOTTOM = 'M%.1f %.1f Q512 1040 %.1f %.1f' % (RING_L[0], RING_L[1], RING_R_PT[0], RING_R_PT[1])

TOP_ARC_L = 'M86 660 Q252.8 558.2 420 536.1'
TOP_ARC_R = 'M604 536.1 Q771.2 558.2 938 660'

COVER = ('M86 660 Q512 400 938 660 L%.1f %.1f Q512 1040 %.1f %.1f Z'
         % (RING_R_PT[0], RING_R_PT[1], RING_L[0], RING_L[1]))

CAT = ('M290 236 L354 294 Q370 288 386 294 L450 236 L468 334 '
       'C486 372 484 438 452 468 C448 490 452 510 460 524 '
       'C482 556 500 600 508 660 L232 660 C240 600 258 556 280 524 '
       'C288 510 292 490 288 468 C256 438 254 372 272 334 Z')

DOG = ('M536 660 C536 600 546 550 558 508 C520 470 514 400 538 344 '
       'C564 290 630 258 696 266 C744 272 776 300 792 340 '
       'L840 372 C866 382 868 412 848 424 L800 440 C768 448 756 470 760 502 '
       'C766 556 774 606 778 660 Z')

DOG_EAR = ('M622 288 C594 306 582 358 588 410 C592 444 608 470 628 474 '
           'C644 476 654 454 654 420 C654 372 646 322 622 288 Z')
DOG_EAR_LINE = ('M622 288 C646 322 654 372 654 420 C654 454 644 476 628 474 '
                'C608 470 592 444 588 410')

BOW_L = ('M508 538 C466 496 416 482 380 490 L414 542 L376 598 '
         'C426 602 474 578 508 548 Z')
BOW_R = ('M516 538 C558 496 608 482 644 490 L610 542 L648 598 '
         'C598 602 550 578 516 548 Z')
KNOT = 'M485 543 A27 33 0 1 0 539 543 A27 33 0 1 0 485 543 Z'

PAGE_L = ('M512 656 C440 628 320 618 214 628 L202 868 '
          'C318 858 440 870 512 900 Z')
PAGE_R = ('M512 656 C584 628 704 618 810 628 L822 868 '
          'C706 858 584 870 512 900 Z')

LINE_L1 = 'M250 694 C330 686 420 698 478 728'
LINE_L2 = 'M246 766 C330 758 420 770 478 800'
LINE_R1 = 'M774 694 C694 686 604 698 546 728'
LINE_R2 = 'M778 766 C694 758 604 770 546 800'


def bake(d, cx, cy, s):
    """把以 (cx,cy) 为锚点的等比缩放烘焙进路径数据"""
    tokens = re.findall(r'[MLCQAZ]|-?\d+\.?\d*', d)
    out = []
    cmd = None
    idx = 0
    while idx < len(tokens):
        tk = tokens[idx]
        if tk in 'MLCQAZ':
            cmd = tk
            out.append(tk)
            idx += 1
            continue
        if cmd in ('M', 'L'):
            x, y = float(tokens[idx]), float(tokens[idx + 1])
            out.append('%d %d' % (round(cx + (x - cx) * s), round(cy + (y - cy) * s)))
            idx += 2
        elif cmd == 'C':
            pts = [float(tokens[idx + k]) for k in range(6)]
            for k in range(0, 6, 2):
                out.append('%d %d' % (round(cx + (pts[k] - cx) * s), round(cy + (pts[k + 1] - cy) * s)))
            idx += 6
        elif cmd == 'Q':
            pts = [float(tokens[idx + k]) for k in range(4)]
            for k in range(0, 4, 2):
                out.append('%d %d' % (round(cx + (pts[k] - cx) * s), round(cy + (pts[k + 1] - cy) * s)))
            idx += 4
        elif cmd == 'A':
            rx, ry = float(tokens[idx]), float(tokens[idx + 1])
            rot, laf, sf = tokens[idx + 2], tokens[idx + 3], tokens[idx + 4]
            x, y = float(tokens[idx + 5]), float(tokens[idx + 6])
            out.append('%.1f %.1f %s %s %s %.1f %.1f' % (
                rx * s, ry * s, rot, laf, sf, cx + (x - cx) * s, cy + (y - cy) * s))
            idx += 7
        else:
            out.append(tk)
            idx += 1
    return ' '.join(out).replace(' Z', 'Z')


CAT_B = bake(CAT, 370, 540, 1.10)
DOG_B = bake(DOG, 660, 540, 1.10)
EAR_B = bake(DOG_EAR, 660, 540, 1.10)
EAR_LINE_B = bake(DOG_EAR_LINE, 660, 540, 1.10)


def body(fig=BROWN, ink=ORANGE, page=CREAM, bow=ORANGE, accent=ORANGE_LL, gap=CREAM,
         cover=CREAM, w=RING_W, lw=30, detail=True, arc=True, page_stroke=True):
    p = []
    p.append('<path d="%s %s" fill="{fig}"/>' % (CAT_B, DOG_B))
    if detail:
        p.append('<path d="%s" fill="{fig}"/>' % EAR_B)
        p.append('<path d="%s" stroke="{gap}" stroke-width="11" stroke-linecap="round" '
                 'stroke-linejoin="round" fill="none"/>' % EAR_LINE_B)
    p.append('<path d="%s" fill="{cover}"/>' % COVER)
    arcs = (TOP_ARC_L + ' ' + TOP_ARC_R + ' ') if arc else ''
    p.append('<path d="%s%s %s" stroke="{ink}" stroke-width="%d" stroke-linecap="round" '
             'fill="none"/>' % (arcs, RING, BOTTOM, w))
    if page_stroke:
        p.append('<path d="%s %s" fill="{page}" stroke="{ink}" stroke-width="%d" '
                 'stroke-linejoin="round"/>' % (PAGE_L, PAGE_R, lw))
    else:
        p.append('<path d="%s %s" fill="{page}"/>' % (PAGE_L, PAGE_R))
    if detail:
        p.append('<path d="%s %s %s %s" stroke="{accent}" stroke-width="24" '
                 'stroke-linecap="round" fill="none"/>' % (LINE_L1, LINE_L2, LINE_R1, LINE_R2))
        p.append('<path d="%s %s" fill="{bow}" stroke="{gap}" stroke-width="10" '
                 'stroke-linejoin="round"/>' % (BOW_L, BOW_R))
        p.append('<path d="%s" fill="{bow}" stroke="{gap}" stroke-width="12"/>' % KNOT)
    return ('<g>' + ''.join(p) + '</g>').format(
        fig=fig, gap=gap, page=page, ink=ink, accent=accent, bow=bow, cover=cover)


def logo_svg(size, uid, container='none', ink=ORANGE, fig=BROWN, page=CREAM, bow=ORANGE,
             accent=ORANGE_LL, gap=CREAM, cover=CREAM, grad=True, detail=True, w=RING_W,
             lw=30, scale=1.0, bg=None, arc=True, page_stroke=True):
    defs = ''
    base = ''
    if container != 'none':
        if bg:
            fill = bg
        elif grad:
            defs = ('<defs><linearGradient id="g%s" x1="0" y1="0" x2="1" y2="1">'
                    '<stop offset="0" stop-color="#E8833A"/>'
                    '<stop offset="0.55" stop-color="#C96A22"/>'
                    '<stop offset="1" stop-color="#8F4416"/></linearGradient></defs>') % uid
            fill = 'url(#g%s)' % uid
        else:
            fill = ink
        if container == 'circle':
            base = '<circle cx="512" cy="512" r="512" fill="%s"/>' % fill
        elif container == 'square':
            base = '<rect width="1024" height="1024" fill="%s"/>' % fill
        else:
            base = '<rect width="1024" height="1024" rx="232" fill="%s"/>' % fill
    g = body(fig=fig, ink=ink, page=page, bow=bow, accent=accent, gap=gap, cover=cover,
             w=w, lw=lw, detail=detail, arc=arc, page_stroke=page_stroke)
    if scale != 1.0:
        g = '<g transform="translate(512 512) scale(%s) translate(-512 -512)">%s</g>' % (scale, g)
    return ('<svg width="%d" height="%d" viewBox="0 0 1024 1024" fill="none" '
            'xmlns="http://www.w3.org/2000/svg">%s%s%s</svg>') % (size, size, defs, base, g)


def simple_svg(size, uid, ink=CREAM, fig=CREAM, page=CREAM, cover=ORANGE, gap=ORANGE,
               container='rounded', grad=True):
    """小尺寸简化形：加粗圆环，去掉领结 / 书页横线 / 耳线 / 顶弧 / 书页描边"""
    return logo_svg(size, uid, container=container, ink=ink, fig=fig, page=page,
                    bow=ink, accent=ink, gap=gap, cover=cover, grad=grad, detail=False,
                    w=62, lw=0, arc=False, page_stroke=False)


VARIANTS = {
    'a_dual': lambda: logo_svg(512, 'a'),
    'b_mono': lambda: logo_svg(512, 'b', fig=ORANGE, bow=ORANGE_L, accent=ORANGE_LL),
    'c_icon': lambda: logo_svg(512, 'c', container='rounded', ink=CREAM, fig=CREAM,
                               page=CREAM, bow='#FFD9B0', accent='#F0A468', gap=ORANGE,
                               cover=ORANGE),
    'd_dark': lambda: logo_svg(512, 'd', container='rounded', ink=CREAM, fig=CREAM,
                               page=CREAM, bow=CREAM, accent='#F0A468', gap=BROWN,
                               cover=BROWN, bg=BROWN),
    'e_small48': lambda: simple_svg(48, 'e'),
    'f_small24': lambda: simple_svg(24, 'f'),
}

if __name__ == '__main__':
    os.makedirs('logo2', exist_ok=True)
    html = ['<html><body style="margin:0;background:#FFFBF5;font-family:sans-serif">',
            '<div style="display:flex;gap:20px;padding:20px;flex-wrap:wrap;align-items:flex-end">']
    for k, fn in VARIANTS.items():
        html.append('<div style="text-align:center"><div style="background:#fff;padding:14px;'
                    'border-radius:14px">%s</div><div style="font-size:13px;margin-top:6px">%s</div></div>'
                    % (fn(), k))
    html.append('</div></body></html>')
    open('logo2/preview.html', 'w', encoding='utf-8').write(''.join(html))
    open('logo2/a.svg', 'w', encoding='utf-8').write(VARIANTS['a_dual']())
    print('ok', len(VARIANTS['a_dual']()), 'bytes')
