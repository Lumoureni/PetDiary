import glob, os, sys
from PIL import Image
src='frames_alpha'
files=sorted(glob.glob(os.path.join(src,'f*.png')))
print('total frames',len(files))
imgs=[Image.open(f).convert('RGBA') for f in files]
# 统一裁剪到并集 bbox
bbox=None
for im in imgs:
    b=im.getbbox()
    if b is None: continue
    bbox=b if bbox is None else (min(bbox[0],b[0]),min(bbox[1],b[1]),max(bbox[2],b[2]),max(bbox[3],b[3]))
imgs=[im.crop(bbox) for im in imgs]
W,H=imgs[0].size
print('frame size',W,H,'bbox',bbox)

# 抽稀：20fps 6s = 120 帧 -> 每 4 帧取 1 => 30 帧 (5fps)，够做轻量序列帧
step=4
sel=imgs[::step]
print('selected',len(sel))

# 1) sprite sheet 6 列
cols=6
rows=(len(sel)+cols-1)//cols
sheet=Image.new('RGBA',(cols*W,rows*H),(0,0,0,0))
for i,im in enumerate(sel):
    sheet.paste(im,((i%cols)*W,(i//cols)*H))
sheet.save('pet_sprite_sheet.png')
print('sheet',sheet.size,os.path.getsize('pet_sprite_sheet.png'))

# 2) 逐帧单图
os.makedirs('sprite_frames',exist_ok=True)
for i,im in enumerate(sel):
    im.save(f'sprite_frames/pet_{i:02d}.png')
print('frames saved',len(sel))

# 3) 三态关键帧（待机 / 开心 / 睡觉）
# 录制时间轴：0-3s idle, 3-6s happy, 6-9s sleep（record_transparent 为 6s 循环，这里按实际帧内容取代表帧）
for name,idx in [('idle',2),('happy',len(sel)//2),('sleep',len(sel)-3)]:
    sel[idx].save(f'pet_state_{name}.png')
    print('state',name,idx)
