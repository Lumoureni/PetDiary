# -*- coding: utf-8 -*-
"""把 Ardot 导出的每页 HTML 合并成一个可交互的 App。
严格保留导出产物的全部视觉属性，只做作用域隔离（类名 / id / 字体 / 图片）。"""
import os, re, shutil, json

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, 'src')
OUT = os.path.join(ROOT, 'dist')

PAGES = [
    ('home',        '01 首页',              'home_html'),
    ('record',      '02 日常记录',          'pages/p02'),
    ('ledger',      '03 宠物账本',          'pages/p03'),
    ('mine',        '04 我的',              'pages/p04'),
    ('login-code',  '00 登录 · 验证码登录', 'pages/l1'),
    ('login-pwd',   '00 登录 · 密码登录',   'pages/l2'),
    ('star',        '05 繁星 · 星空视图',   'pages/s5'),
    ('star-detail', '06 繁星 · 纪念卡详情', 'pages/s6'),
    ('star-lit',    '07 繁星 · 点亮成功',   'pages/s7'),
    ('star-msg',    '08 繁星 · 留言面板',   'pages/s8'),
    ('splash-1',    '09 启动 · 01 爪印落下', 'pages/a1'),
    ('splash-2',    '10 启动 · 02 徽标成形', 'pages/a2'),
    ('splash-3',    '11 启动 · 03 猫探头',   'pages/a3'),
    ('splash-4',    '12 启动 · 04 加载完成', 'pages/a4'),
]

URL_RE = re.compile(r'url\(([^)]*)\)')


def scope(key, html):
    body = html[html.index('<body>') + 6: html.rindex('</body>')]
    styles = re.findall(r'<style>(.*?)</style>', body, re.S)
    markup = re.sub(r'<style>.*?</style>', '', body, flags=re.S)
    css = '\n'.join(styles)

    # --- 资源路径 ---
    css = re.sub(r'assets/(img[\w.]+)', lambda m: 'assets/img/%s_%s' % (key, m.group(1)), css)
    markup = re.sub(r'assets/(img[\w.]+)', lambda m: 'assets/img/%s_%s' % (key, m.group(1)), markup)
    css = re.sub(r'assets/fonts/font_f(\d+)',
                 lambda m: 'assets/fonts/%s_f%s' % (key, m.group(1)), css)

    # --- 字体族名隔离 ---
    css = css.replace('pagx-font-f', key + '-font-f')
    markup = markup.replace('pagx-font-f', key + '-font-f')

    # --- 类名隔离（先保护 url() 内容） ---
    holds = []

    def hold(m):
        holds.append(m.group(1))
        return 'url(__URL%d__)' % (len(holds) - 1)

    css = URL_RE.sub(hold, css)
    css = re.sub(r'\.([A-Za-z_][\w-]*)', lambda m: '.%s-%s' % (key, m.group(1)), css)
    css = re.sub(r'url\(__URL(\d+)__\)', lambda m: 'url(%s)' % holds[int(m.group(1))], css)

    def cls_attr(m):
        return 'class="%s"' % ' '.join('%s-%s' % (key, c) for c in m.group(1).split())

    markup = re.sub(r'class="([^"]*)"', cls_attr, markup)

    # --- id 隔离（含 url(#id) / href="#id" 引用） ---
    markup = re.sub(r'\sid="([^"]+)"', lambda m: ' id="%s-%s"' % (key, m.group(1)), markup)
    markup = re.sub(r'url\(#([^)]+)\)', lambda m: 'url(#%s-%s)' % (key, m.group(1)), markup)
    markup = re.sub(r'href="#([^"]+)"', lambda m: 'href="#%s-%s"' % (key, m.group(1)), markup)
    css = re.sub(r'url\(#([^)]+)\)', lambda m: 'url(#%s-%s)' % (key, m.group(1)), css)

    return css, markup


def main():
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(os.path.join(OUT, 'assets', 'fonts'))
    os.makedirs(os.path.join(OUT, 'assets', 'img'))

    css_all, markup_all, manifest = [], [], []
    for key, title, rel in PAGES:
        d = os.path.join(SRC, rel)
        html = open(os.path.join(d, 'index.html'), encoding='utf-8').read()
        css, markup = scope(key, html)
        css_all.append('/* ===== %s ===== */\n%s' % (title, css))
        markup_all.append(
            '<section class="screen" data-screen="%s" data-title="%s">\n%s\n</section>'
            % (key, title, markup.strip()))
        manifest.append({'key': key, 'title': title})

        fdir = os.path.join(d, 'assets', 'fonts')
        for f in os.listdir(fdir):
            shutil.copy(os.path.join(fdir, f),
                        os.path.join(OUT, 'assets', 'fonts', '%s_%s' % (key, f.replace('font_', ''))))
        adir = os.path.join(d, 'assets')
        for f in os.listdir(adir):
            if f.startswith('img'):
                shutil.copy(os.path.join(adir, f),
                            os.path.join(OUT, 'assets', 'img', '%s_%s' % (key, f)))

    tpl = open(os.path.join(ROOT, 'template.html'), encoding='utf-8').read()
    tpl = tpl.replace('/*__PAGE_CSS__*/', '\n'.join(css_all))
    tpl = tpl.replace('<!--__SCREENS__-->', '\n'.join(markup_all))
    tpl = tpl.replace('__MANIFEST__', json.dumps(manifest, ensure_ascii=False))
    open(os.path.join(OUT, 'index.html'), 'w', encoding='utf-8').write(tpl)

    shutil.copy(os.path.join(ROOT, 'app.css'), os.path.join(OUT, 'app.css'))
    shutil.copy(os.path.join(ROOT, 'app.js'), os.path.join(OUT, 'app.js'))
    print('screens:', len(manifest))
    print('index.html', os.path.getsize(os.path.join(OUT, 'index.html')))
    print('fonts', len(os.listdir(os.path.join(OUT, 'assets', 'fonts'))),
          'imgs', len(os.listdir(os.path.join(OUT, 'assets', 'img'))))


if __name__ == '__main__':
    main()
