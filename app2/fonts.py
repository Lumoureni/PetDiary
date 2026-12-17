"""生成 Flutter 用字体：
- 收集设计稿全部文案字符 + GB2312 常用字 + ASCII/标点
- 对 Noto Sans SC（可变 wght）与 Inter（可变 opsz/wght）做子集化
输出到 app2/flutter_app/assets/fonts/
"""
import json, os, glob, sys
from fontTools.ttLib import TTFont
from fontTools import subset

sys.stdout.reconfigure(encoding='utf-8')
ROOT = 'D:/Project'
SPEC = os.path.join(ROOT, 'app2/flutter_app/assets/spec')
OUT = os.path.join(ROOT, 'app2/flutter_app/assets/fonts')
SRC = os.path.join(ROOT, 'app2/fonts_src')
os.makedirs(OUT, exist_ok=True)

chars = set()


def collect(node):
    if isinstance(node, dict):
        t = node.get('t')
        if isinstance(t, str):
            chars.update(t)
        for k, v in node.items():
            if k == 'kids' and isinstance(v, list):
                for c in v:
                    collect(c)
            elif k == 'ch' and isinstance(v, list):
                for c in v:
                    if isinstance(c, dict) and isinstance(c.get('c'), str):
                        chars.update(c['c'])


for f in glob.glob(os.path.join(SPEC, '*.json')):
    collect(json.load(open(f, encoding='utf-8')))

# ASCII + 常用标点
for cp in range(0x20, 0x7F):
    chars.add(chr(cp))
chars.update('，。、；：？！“”‘’（）《》【】—…·¥%+-×÷=@#&*')

# GB2312 全部汉字（6763）——保证用户输入的宠物名/待办标题有字形
for hi in range(0xB0, 0xF8):
    for lo in range(0xA1, 0xFF):
        try:
            chars.add(bytes([hi, lo]).decode('gb2312'))
        except Exception:
            pass

# 去掉 PUA 私用区（导出把可见文字转成了 PUA）
chars = {c for c in chars if not (0xE000 <= ord(c) <= 0xF8FF)}
text = ''.join(sorted(chars))
print('chars', len(chars))

opts = subset.Options()
opts.layout_features = ['*']
opts.notdef_outline = True
opts.recalc_bounds = True
opts.drop_tables += ['DSIG']
opts.name_IDs = ['*']

for src, out in [('NotoSansSC-VF.ttf', 'NotoSansSC.ttf'), ('Inter-VF.ttf', 'Inter.ttf')]:
    font = TTFont(os.path.join(SRC, src))
    sub = subset.Subsetter(options=opts)
    sub.populate(text=text)
    sub.subset(font)
    dst = os.path.join(OUT, out)
    font.save(dst)
    print(out, '%.2f MB' % (os.path.getsize(dst) / 1024 / 1024))
