import sys, glob, os
from PIL import Image
src = sys.argv[1] if len(sys.argv) > 1 else 'frames_alpha'
out = sys.argv[2] if len(sys.argv) > 2 else 'pet_alive_alpha.webp'
fps = int(sys.argv[3]) if len(sys.argv) > 3 else 20
files = sorted(glob.glob(os.path.join(src, 'f*.png')))
print('frames', len(files))
imgs = [Image.open(f).convert('RGBA') for f in files]
# 裁掉四周全透明边，保持主体居中
bbox = None
for im in imgs:
    b = im.getbbox()
    if b is None: continue
    bbox = b if bbox is None else (min(bbox[0], b[0]), min(bbox[1], b[1]), max(bbox[2], b[2]), max(bbox[3], b[3]))
print('union bbox', bbox)
imgs = [im.crop(bbox) for im in imgs]
dur = int(1000 / fps)
imgs[0].save(out, save_all=True, append_images=imgs[1:], duration=dur, loop=0, quality=84, method=4, lossless=False, exact=True)
print('saved', out, os.path.getsize(out), imgs[0].size)
# 另存一张静态首帧 PNG，方便设计稿使用
imgs[0].save(out.replace('.webp', '_still.png'))
print('still', out.replace('.webp', '_still.png'))
