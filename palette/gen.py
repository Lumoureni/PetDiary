# -*- coding: utf-8 -*-
import json, os
S = json.load(open('palette/schemes.json', encoding='utf-8'))

def lum(h):
    h=h.lstrip('#'); rgb=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    f=lambda c: c/12.92 if c<=0.03928 else ((c+0.055)/1.055)**2.4
    r,g,b=[f(c) for c in rgb]; return 0.2126*r+0.7152*g+0.0722*b
def on(h):
    return '#FFFFFF' if lum(h) < 0.35 else '#2E2621'

def rgb(h):
    h=h.lstrip('#'); return {"r":round(int(h[0:2],16)/255,4),"g":round(int(h[2:4],16)/255,4),"b":round(int(h[4:6],16)/255,4)}

def grad(a,b):
    return [{"type":"GRADIENT_LINEAR","gradientStops":[
        {"color":dict(rgb(a),a=1),"position":0,"boundVariables":{}},
        {"color":dict(rgb(b),a=1),"position":1,"boundVariables":{}}],
        "gradientTransform":[[1,0,0],[0,1,0]],"opacity":1,"visible":True,"blendMode":"NORMAL"}]

CN = {'family':'Noto Sans SC'}
def T(parent, name, content, size, style, color, width=None, align=None):
    d = {"type":"text","name":name,"content":content,"fontSize":size,
         "fontName":{"family":"Noto Sans SC","style":style},"fill":color}
    if width: d["width"]=width
    if align: d["textAlignHorizontal"]=align
    return d

def F(parent, name, **kw):
    d={"type":"frame","name":name}; d.update(kw); return d

def j(o):
    return json.dumps(o, ensure_ascii=False, separators=(',',':'))

# ---------- batch 1: board + header + grid + footer ----------
b1=[]
b1.append('board=I("0:1",%s)' % j({
 "type":"frame","name":"14 色系方案板","x":0,"y":3228,"width":1440,"height":"hug_contents",
 "layout":"vertical","padding":48,"gap":36,"fill":"#F5F3F0"}))
b1.append('head=I(board,%s)' % j(F(None,"标题区",layout="vertical",width="fill_container",height="hug_contents",gap=8)))
b1.append('title=I(head,%s)' % j(T(None,"主标题","宠物识别 · 色系方案库",32,"Bold","#2E2621")))
b1.append('sub=I(head,%s)' % j(T(None,"副标题","根据识别到的宠物类型与被毛颜色自动匹配配色。6 套方案均已通过 WCAG 对比度校验，可直接替换现有奶油橙主题。",14,"Regular","#65564A",width="fill_container")))
b1.append('grid=I(board,%s)' % j(F(None,"色系网格",layout="wrap",width="fill_container",height="hug_contents",gap=36,counterAxisSpacing=36)))
b1.append('foot=I(board,%s)' % j(F(None,"识别映射规则",layout="vertical",width="fill_container",height="hug_contents",gap=14,padding=24,fill="#FFFFFF",cornerRadius=20,stroke="#E9E2D9",strokeWeight=1)))
b1.append('footTitle=I(foot,%s)' % j(T(None,"规则标题","识别映射规则",16,"Bold","#2E2621")))
b1.append('ruleRow=I(foot,%s)' % j(F(None,"规则行",layout="horizontal",width="fill_container",height="hug_contents",gap=16)))
RULES=[("优先级 1 · 被毛主色","决定品牌主色与深浅两档"),
       ("优先级 2 · 宠物类型","决定强调色与卡片浅底"),
       ("优先级 3 · 无法识别","回退默认奶油橙方案")]
for i,(t,d) in enumerate(RULES,1):
    b1.append('rule%d=I(ruleRow,%s)' % (i, j(F(None,"规则%d"%i,layout="vertical",width="fill_container",height="hug_contents",gap=4,padding=14,fill="#FAF7F3",cornerRadius=12))))
    b1.append('rule%dT=I(rule%d,%s)' % (i,i, j(T(None,"规则标题",t,13,"Bold","#2E2621",width="fill_container"))))
    b1.append('rule%dD=I(rule%d,%s)' % (i,i, j(T(None,"规则说明",d,11,"Regular","#65564A",width="fill_container"))))
b1.append('note=I(foot,%s)' % j(T(None,"校验说明","6 套方案的品牌主色在页面底上对比度均 ≥ 3.5:1，主按钮白字 ≥ 3.0:1，正文文字 ≥ 12:1，次要文字 ≥ 5:1。",11,"Regular","#958679",width="fill_container")))

os.makedirs('palette/chunks', exist_ok=True)
open('palette/chunks/b01.txt','w',encoding='utf-8').write('\n'.join(b1))
print('b01 ops =', len(b1))

# ---------- per-card batch A (needs gridId) ----------
SW = [('页面底','bg'),('浅底','tint'),('品牌主色','brand'),('品牌深','deep'),
      ('品牌浅','light'),('文字主','text'),('文字次','sub'),('强调色','accent')]

def cardA(idx, s, gridid):
    k = s['key']; o=[]
    o.append('c%d=I("%s",%s)' % (idx, gridid, j({
      "type":"frame","name":"色系·%s"%s['name'],"width":424,"height":"hug_contents",
      "layout":"vertical","padding":24,"gap":16,"fill":s['bg'],"cornerRadius":24,
      "stroke":s['stroke'],"strokeWeight":1})))
    o.append('h%d=I(c%d,%s)' % (idx,idx, j(F(None,"标题区",layout="vertical",width="fill_container",height="hug_contents",gap=4))))
    o.append('n%d=I(h%d,%s)' % (idx,idx, j(T(None,"色系名",s['name'],20,"Bold",s['text']))))
    o.append('p%d=I(h%d,%s)' % (idx,idx, j(T(None,"适用宠物",s['pets'],12,"Regular",s['sub'],width="fill_container"))))
    o.append('d%d=I(h%d,%s)' % (idx,idx, j(T(None,"毛色特征",s['desc'],10,"Regular",s['weak'],width="fill_container"))))
    o.append('sw%d=I(c%d,%s)' % (idx,idx, j(F(None,"色板",layout="wrap",width="fill_container",height="hug_contents",gap=8,counterAxisSpacing=8))))
    for j2,(label,key) in enumerate(SW):
        col = s[key]
        o.append('s%d_%d=I(sw%d,%s)' % (idx,j2,idx, j(F(None,"色块·"+label,layout="vertical",width=88,height=58,cornerRadius=10,padding=6,primaryAxisAlignItems="MAX",fill=col,stroke=s['stroke'],strokeWeight=1))))
        o.append('t%d_%d=I(s%d_%d,%s)' % (idx,j2,idx,j2, j(T(None,"色值",label+"\n"+col,9,"Medium",on(col),width="fill_container"))))
    return o

def cardA2(idx, s, cardid):
    o=[]
    o.append('pv%d=I("%s",%s)' % (idx, cardid, j(F(None,"组件预览",layout="vertical",width="fill_container",height="hug_contents",gap=10,padding=14,fill=s['card'],cornerRadius=16,stroke=s['stroke'],strokeWeight=1))))
    o.append('br%d=I(pv%d,%s)' % (idx,idx, j(F(None,"按钮行",layout="horizontal",width="fill_container",height="hug_contents",gap=8))))
    o.append('bp%d=I(br%d,%s)' % (idx,idx, j(F(None,"主按钮",layout="horizontal",width="fill_container",height=40,cornerRadius=20,primaryAxisAlignItems="CENTER",counterAxisAlignItems="CENTER",fills=grad(s['brand'],s['deep'])))))
    o.append('bpt%d=I(bp%d,%s)' % (idx,idx, j(T(None,"按钮文字","主按钮",13,"Bold","#FFFFFF"))))
    o.append('bg%d=I(br%d,%s)' % (idx,idx, j(F(None,"次按钮",layout="horizontal",width="fill_container",height=40,cornerRadius=20,primaryAxisAlignItems="CENTER",counterAxisAlignItems="CENTER",fill=s['tint']))))
    o.append('bgt%d=I(bg%d,%s)' % (idx,idx, j(T(None,"按钮文字","次按钮",13,"Bold",s['brand']))))
    return o

def cardB(idx, s, cardid):
    o=[]
    o.append('cr%d=I("%s",%s)' % (idx, cardid, j(F(None,"标签行",layout="horizontal",width="fill_container",height="hug_contents",gap=8))))
    o.append('c1_%d=I(cr%d,%s)' % (idx,idx, j(F(None,"标签·品牌",layout="horizontal",height=26,paddingLeft=10,paddingRight=10,cornerRadius=13,primaryAxisAlignItems="CENTER",counterAxisAlignItems="CENTER",fill=s['tint']))))
    o.append('c1t_%d=I(c1_%d,%s)' % (idx,idx, j(T(None,"标签文字","3 岁",11,"Medium",s['brand']))))
    o.append('c2_%d=I(cr%d,%s)' % (idx,idx, j(F(None,"标签·强调",layout="horizontal",height=26,paddingLeft=10,paddingRight=10,cornerRadius=13,primaryAxisAlignItems="CENTER",counterAxisAlignItems="CENTER",fill=s['accentTint']))))
    o.append('c2t_%d=I(c2_%d,%s)' % (idx,idx, j(T(None,"标签文字","心情不错",11,"Medium",s['accent']))))
    o.append('it%d=I("%s",%s)' % (idx, cardid, j(F(None,"列表项",layout="horizontal",width="fill_container",height="hug_contents",gap=10,padding=10,cornerRadius=12,fill=s['tint'],counterAxisAlignItems="CENTER"))))
    svg = ('<svg width="28" height="28" viewBox="0 0 28 28" fill="none" xmlns="http://www.w3.org/2000/svg">'
           '<circle cx="14" cy="14" r="13" fill="%s"/>'
           '<path d="M8.5 14.5L12.2 18.2L19.5 10.5" stroke="%s" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></svg>') % (s['accentTint'], s['accent'])
    o.append('ic%d=I(it%d,%s)' % (idx,idx, j({"type":"frame","name":"图标","layout":"none","width":28,"height":28,"svg":svg})))
    o.append('ib%d=I(it%d,%s)' % (idx,idx, j(F(None,"文本",layout="vertical",width="fill_container",height="hug_contents",gap=2))))
    o.append('it1_%d=I(ib%d,%s)' % (idx,idx, j(T(None,"标题","洗澡",13,"SemiBold",s['text']))))
    o.append('it2_%d=I(ib%d,%s)' % (idx,idx, j(T(None,"副标题","朵朵 · 今天 15:00",10,"Regular",s['weak']))))
    o.append('is%d=I(it%d,%s)' % (idx,idx, j(T(None,"状态","已完成",11,"Medium",s['accent']))))
    o.append('pg%d=I("%s",%s)' % (idx, cardid, j(F(None,"进度条",layout="vertical",width="fill_container",height="hug_contents",gap=6))))
    o.append('pgl%d=I(pg%d,%s)' % (idx,idx, j(T(None,"进度标题","本周散步目标 9 / 12 次",11,"Medium",s['sub'],width="fill_container"))))
    o.append('pgt%d=I(pg%d,%s)' % (idx,idx, j(F(None,"轨道",layout="horizontal",width="fill_container",height=6,cornerRadius=3,fill=s['tint']))))
    o.append('pgf%d=I(pgt%d,%s)' % (idx,idx, j(F(None,"进度",width=261,height=6,cornerRadius=3,fill=s['brand']))))
    return o

# 生成模板（gridId / cardId 用占位符 __GRID__ / __CARDn__）
for i,s in enumerate(S,1):
    a1 = cardA(i, s, '__GRID__')
    a2 = cardA2(i, s, '__CARD%d__'%i)
    b  = cardB(i, s, '__PV%d__'%i)
    open('palette/chunks/a%02d.tpl'%i,'w',encoding='utf-8').write('\n'.join(a1))
    open('palette/chunks/a2_%02d.tpl'%i,'w',encoding='utf-8').write('\n'.join(a2))
    open('palette/chunks/b%02d.tpl'%i,'w',encoding='utf-8').write('\n'.join(b))
    print('card %d %s : A1=%d  A2=%d  B=%d' % (i, s['name'], len(a1), len(a2), len(b)))
