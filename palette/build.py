# -*- coding: utf-8 -*-
import json

def lum(hexs):
    h = hexs.lstrip('#')
    rgb = [int(h[i:i+2],16)/255 for i in (0,2,4)]
    def f(c):
        return c/12.92 if c <= 0.03928 else ((c+0.055)/1.055)**2.4
    r,g,b = [f(c) for c in rgb]
    return 0.2126*r + 0.7152*g + 0.0722*b

def cr(a,b):
    l1,l2 = lum(a),lum(b)
    if l1 < l2: l1,l2 = l2,l1
    return (l1+0.05)/(l2+0.05)

SCHEMES = [
 dict(key='caramel', name='奶油橙', en='Caramel Orange',
      pets='橘猫 · 柴犬 · 柯基 · 金毛',
      desc='暖黄 / 橘色被毛，默认主题',
      bg='#FFFBF5', card='#FFFFFF', tint='#FDF1E4',
      brand='#C96A22', deep='#8F4416', light='#E8955A',
      text='#3A2F28', sub='#65564A', weak='#958679',
      stroke='#F1E3D2', accent='#5F9E78', accentTint='#F1F6EA'),
 dict(key='oat', name='燕麦米', en='Oat Beige',
      pets='白猫 · 萨摩耶 · 比熊 · 银渐层',
      desc='白色 / 奶油色被毛',
      bg='#FCFAF6', card='#FFFFFF', tint='#F6EFE4',
      brand='#9E7348', deep='#7A5430', light='#D9B98F',
      text='#3A322A', sub='#65594C', weak='#968A7C',
      stroke='#EDE4D6', accent='#5F8F9E', accentTint='#EDF3F5'),
 dict(key='rose', name='豆沙粉', en='Dusty Rose',
      pets='布偶 · 兔 · 仓鼠 · 粉色鼻头',
      desc='粉鼻 / 淡粉 / 浅色长毛',
      bg='#FFF9F8', card='#FFFFFF', tint='#FDEDEE',
      brand='#BE5F76', deep='#97435A', light='#E8A9B5',
      text='#3A2B2E', sub='#6A565A', weak='#9A8589',
      stroke='#F3DFE1', accent='#B8862F', accentTint='#FBF3E4'),
 dict(key='mist', name='雾蓝灰', en='Mist Blue',
      pets='英短蓝猫 · 边牧 · 灰猫 · 哈士奇',
      desc='灰蓝 / 银灰被毛',
      bg='#F8FAFC', card='#FFFFFF', tint='#E9F0F7',
      brand='#4A769E', deep='#345C80', light='#9CBBD6',
      text='#26303A', sub='#52606D', weak='#828E9B',
      stroke='#DDE6EF', accent='#C96A22', accentTint='#FDF1E4'),
 dict(key='moss', name='苔藓绿', en='Moss Green',
      pets='鹦鹉 · 龟 · 蜥蜴 · 龙猫',
      desc='绿色 / 异宠 · 小宠',
      bg='#F8FAF8', card='#FFFFFF', tint='#E7F1E9',
      brand='#4A7C5C', deep='#345C44', light='#9CC4A8',
      text='#263029', sub='#4F5E54', weak='#859387',
      stroke='#DDE9DF', accent='#C96A22', accentTint='#FDF1E4'),
 dict(key='cocoa', name='焦糖咖', en='Cocoa Brown',
      pets='玄猫 · 德牧 · 巧克力色 · 泰迪',
      desc='黑色 / 深棕被毛',
      bg='#FBF8F5', card='#FFFFFF', tint='#F3EAE1',
      brand='#8A5A3C', deep='#6B4229', light='#C9A283',
      text='#2E2621', sub='#5C5049', weak='#908379',
      stroke='#E9DDD1', accent='#5A9671', accentTint='#F1F6EA'),
]

rows=[]
for s in SCHEMES:
    checks = [
        ('品牌主色 / 页面底', s['brand'], s['bg'], 3.5),
        ('品牌主色 / 卡片', s['brand'], s['card'], 3.5),
        ('品牌深 / 浅底(白字按钮)', s['deep'], '#FFFFFF', 4.5),
        ('主按钮白字 / 品牌主色', '#FFFFFF', s['brand'], 3.0),
        ('主按钮白字 / 品牌深', '#FFFFFF', s['deep'], 4.5),
        ('文字主 / 页面底', s['text'], s['bg'], 12.0),
        ('文字次 / 页面底', s['sub'], s['bg'], 5.0),
        ('文字弱 / 页面底', s['weak'], s['bg'], 3.0),
        ('文字主 / 浅底', s['text'], s['tint'], 11.0),
        ('强调色 / 页面底', s['accent'], s['bg'], 3.0),
    ]
    print('='*62)
    print(s['name'], s['en'], '—', s['pets'])
    ok=True
    for label,a,b,need in checks:
        v = cr(a,b)
        flag = 'OK ' if v>=need else 'FAIL'
        if v<need: ok=False
        print('  %s %-22s %s on %s = %.2f (需 >=%.1f)' % (flag,label,a,b,v,need))
    print('  => 全部通过' if ok else '  => 有未达标项')
    rows.append(dict(scheme=s, ok=ok))

json.dump(SCHEMES, open('palette/schemes.json','w',encoding='utf-8'), ensure_ascii=False, indent=1)
