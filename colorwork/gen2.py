import json, collections, os

NIGHT = {'#120F2E':'#1A1118','#292652':'#35212B','#5445A1':'#7A4638','#2A2552':'#35212B','#5546A0':'#7A4638'}
SHADOW = {'#6B57A6':'#8A5A3C','#5C4D80':'#6B4A36','#8C78CC':'#C07640','#6E57B8':'#A8642E','#8B78CC':'#B86E38'}

G = {
 # ---- brand orange ----
 '#8B78CC':'#C96A22', '#8C78CC':'#C96A22', '#7C68C4':'#B5581C', '#6E5BB5':'#A8511A',
 '#7A66C0':'#A8511A', '#6E57B8':'#A8511A', '#5643A6':'#8F4416', '#5B47A8':'#8A3F14',
 '#5546A0':'#8A3F14', '#7A64C4':'#B5581C', '#5B4A86':'#8A3F14',
 '#A88FE3':'#E8955A', '#A393DB':'#D98C50', '#9E85DB':'#C96A22', '#B8A1F0':'#F0B07C',
 '#B59EED':'#E8955A', '#CDB9EC':'#F2C49A',
 '#9A93C4':'#A89887', '#9B8FC0':'#B09A84',
 # ---- light tints ----
 '#FCFBFF':'#FFFBF5', '#F3F0FC':'#FDF1E4', '#F1ECFB':'#FDF1E4', '#F6F3FF':'#FFF6EB',
 '#FAF7FF':'#FFF7EC', '#F7F5FC':'#FCF5EC', '#FCFAFF':'#FFFAF3', '#F1EEFB':'#FCF2E4',
 '#EFEBF6':'#F8F0E6', '#F3F0F9':'#FAF4EB', '#F6F3FC':'#FDF3E6', '#F5F0FF':'#FFF6EA',
 '#F3EEFF':'#FFF5E8', '#F1ECFC':'#FCF2E5', '#F0EAFB':'#FBF1E3', '#EFE8FB':'#FAF0E1',
 '#EDE9FA':'#F8F0E2', '#EEE9FB':'#F8F0E2', '#EEEBF8':'#F8F1E6', '#E3DEEE':'#EBE0D2',
 '#E4D4F5':'#F5E2CB', '#E4E0F5':'#F0E4D5', '#E6E1F0':'#EFE4D6', '#DCD7EE':'#E8DACA',
 '#D8D3E8':'#E5D7C6', '#C9C3E6':'#DCC7AF',
 # ---- strokes ----
 '#E9E4F6':'#F1E3D2', '#D1C7E5':'#E8D5BD', '#EEEBF8':'#F5EADC', '#E4E0F2':'#EEE0CF',
 '#D9D2E6':'#E6D5BF', '#A8A2B8':'#BBAE9F', '#B5AEC6':'#C2B4A4', '#B8A3E0':'#EBC9A8',
 '#B8A8DE':'#E9C7A6', '#A79FBF':'#AD9D8E', '#8E88A6':'#9A8B7E',
 # ---- text neutrals ----
 '#2E2A3D':'#3A2F28', '#5B5670':'#65564A', '#4A4358':'#4E4239', '#6F687D':'#786A5E',
 '#6B6780':'#786A5E', '#8B8499':'#958679', '#9992A8':'#A39385', '#8A8399':'#958679',
 '#B4AEC8':'#BDB0A2',
 # ---- accents ----
 '#F7ADCC':'#F9B99B', '#FFF1F6':'#FFF2E9', '#C98295':'#D47A5E', '#EDF8F5':'#F1F6EA',
 '#58A18F':'#5F9E78', '#0A0A1F':'#140E0A',
}

def hexc(c): return '#%02X%02X%02X'%(round(c['r']*255),round(c['g']*255),round(c['b']*255))
def rgb(h):
    h=h.lstrip('#'); return {'r':round(int(h[0:2],16)/255,4),'g':round(int(h[2:4],16)/255,4),'b':round(int(h[4:6],16)/255,4)}
def tohex(c): return '#%02X%02X%02X'%(round(c['r']*255),round(c['g']*255),round(c['b']*255))

lines=[l for l in open('nodes.jsonl',encoding='utf-8').read().split('\n') if l.strip()]
roots=[json.loads(l) for l in lines[1:]]
NIGHT_ROOTS={'25:23','25:139','25:225','25:341'}

ops=[]; stats=collections.Counter(); unchanged=collections.Counter()

def mapcol(h, night, shadow=False):
    if shadow and h in SHADOW: return SHADOW[h]
    if night and h in NIGHT: return NIGHT[h]
    return G.get(h)

def conv_paint(p, night):
    t=p.get('type')
    if t=='SOLID':
        h=hexc(p['color']); nh=mapcol(h,night)
        if not nh: unchanged[h]+=1; return None
        stats[h+' -> '+nh]+=1
        return {'type':'SOLID','color':rgb(nh),'opacity':p.get('opacity',1),'visible':p.get('visible',True),'blendMode':p.get('blendMode','NORMAL')}
    if t.startswith('GRADIENT'):
        changed=False; stops=[]
        for s in p['gradientStops']:
            h=hexc(s['color']); nh=mapcol(h,night)
            c=dict(s['color'])
            if nh: changed=True; stats[h+' -> '+nh]+=1; c.update(rgb(nh))
            else: unchanged[h]+=1
            stops.append({'color':c,'position':s['position'],'boundVariables':s.get('boundVariables',{})})
        if not changed: return None
        return {'type':t,'gradientStops':stops,'gradientTransform':p['gradientTransform'],'opacity':p.get('opacity',1),'visible':p.get('visible',True),'blendMode':p.get('blendMode','NORMAL')}
    return None

def conv_effect(e, night):
    if 'color' not in e: return None
    h=hexc(e['color']); nh=mapcol(h,night,True)
    if not nh: unchanged[h]+=1; return None
    stats[h+' -> '+nh]+=1
    ne=dict(e); c=dict(e['color']); c.update(rgb(nh)); ne['color']=c
    return ne

def walk(n, top, night):
    if n['id']=='25:1': night=True
    upd={}
    f=[conv_paint(p,night) for p in (n.get('fills') or [])]
    if any(f): upd['fills']=[x if x else p for x,p in zip(f,n['fills'])]
    s=[conv_paint(p,night) for p in (n.get('strokes') or [])]
    if any(s): upd['strokes']=[x if x else p for x,p in zip(s,n['strokes'])]
    e=[conv_effect(x,night) for x in (n.get('effects') or [])]
    if any(e): upd['effects']=[x if x else p for x,p in zip(e,n['effects'])]
    if upd:
        if set(upd.keys())=={'fills'} and len(upd['fills'])==1 and upd['fills'][0]['type']=='SOLID' and upd['fills'][0]['opacity']==1:
            upd={'fill':tohex(upd['fills'][0]['color'])}
        ops.append({'id':n['id'],'u':upd,'name':n.get('name'),'top':top})
    for c in n.get('children') or []:
        if isinstance(c,dict): walk(c, top, night)

for r in roots:
    walk(r, r['id'], r['id'] in NIGHT_ROOTS)

print('ops',len(ops))
print('unchanged:',dict(unchanged))
print('mapping:')
for k,v in sorted(stats.items()): print('  ',k,v)
json.dump(ops,open('ops.json','w',encoding='utf-8'),ensure_ascii=False)

lines=[]
for o in ops:
    lines.append('U("%s",%s)'%(o['id'], json.dumps(o['u'],ensure_ascii=False,separators=(',',':'))))
os.makedirs('chunks',exist_ok=True)
for f in os.listdir('chunks'): os.remove(os.path.join('chunks',f))
chunks=[lines[i:i+25] for i in range(0,len(lines),25)]
for i,c in enumerate(chunks):
    open('chunks/c%02d.txt'%i,'w',encoding='utf-8').write('\n'.join(c))
print('chunks',len(chunks))
