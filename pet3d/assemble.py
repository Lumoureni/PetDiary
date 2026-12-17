import sys, glob, os
from PIL import Image
src = 'frames'
files = sorted(glob.glob(os.path.join(src, 'f*.png')))
print('frames', len(files))
imgs = [Image.open(f).convert('RGB') for f in files]
fps = 24
dur = int(1000 / fps)
out = sys.argv[1] if len(sys.argv) > 1 else 'pet_alive.webp'
imgs[0].save(out, save_all=True, append_images=imgs[1:], duration=dur, loop=0, quality=82, method=4)
print('saved', out, os.path.getsize(out))
