/**
 * 从设计稿逐页导出 HTML 提取「已解析布局」规格，供 Flutter 渲染。
 *  - 坐标/尺寸取浏览器真实排版（getBoundingClientRect），不在 Dart 侧重算 CSS
 *  - 文本取 data-pagx-text（导出把可见文字转成了 PUA 私用区码位）
 *  - 逐字符 span 矩形保留，保证字符位置与设计稿一致
 *  - SVG 截图存为 3x PNG；带 opacity/filter 的子树整体烘焙成一张图，避免 Flutter 侧二次叠加
 *  - 导出 HTML 丢失的 DROP_SHADOW 按节点 id 从设计稿节点数据补回
 */
const puppeteer = require('D:/Project/pptr/node_modules/puppeteer-core');
const fs = require('fs');
const path = require('path');

const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const ROOT = 'D:/Project';
const OUT = path.join(ROOT, 'app2/flutter_app/assets');
const SPEC = path.join(OUT, 'spec');
const SVGIMG = path.join(OUT, 'svgimg');
const IMGDIR = path.join(OUT, 'img');

const PAGES = [
  { key: 'home', dir: 'app/src/home_html', title: '01 首页' },
  { key: 'record', dir: 'app/src/pages/p02', title: '02 日常记录' },
  { key: 'ledger', dir: 'app/src/pages/p03', title: '03 宠物账本' },
  { key: 'mine', dir: 'app/src/pages/p04', title: '04 我的' },
  { key: 'login-code', dir: 'app/src/pages/l1', title: '00 登录 · 验证码登录' },
  { key: 'login-pwd', dir: 'app/src/pages/l2', title: '00 登录 · 密码登录' },
  { key: 'star', dir: 'app/src/pages/s5', title: '05 繁星 · 星空视图' },
  { key: 'star-detail', dir: 'app/src/pages/s6', title: '06 繁星 · 纪念卡详情' },
  { key: 'star-lit', dir: 'app/src/pages/s7', title: '07 繁星 · 点亮成功' },
  { key: 'star-msg', dir: 'app/src/pages/s8', title: '08 繁星 · 留言面板' },
  { key: 'splash-1', dir: 'app/src/pages/a1', title: '09 启动 · 01 爪印落下' },
  { key: 'splash-2', dir: 'app/src/pages/a2', title: '10 启动 · 02 徽标成形' },
  { key: 'splash-3', dir: 'app/src/pages/a3', title: '11 启动 · 03 猫探头' },
  { key: 'splash-4', dir: 'app/src/pages/a4', title: '12 启动 · 04 加载完成' },
];

const designNodes = JSON.parse(fs.readFileSync(path.join(ROOT, 'app2/design/nodes_map.json'), 'utf8'));

function parseColor(str, keepTransparent = false) {
  if (!str) return null;
  const m = str.match(/rgba?\(([^)]+)\)/);
  if (!m) {
    if (keepTransparent && str === 'transparent') return '#00000000';
    return null;
  }
  const p = m[1].split(',').map(s => parseFloat(s.trim()));
  const a = p.length > 3 ? p[3] : 1;
  if (a <= 0) return keepTransparent ? '#00000000' : null;
  const h = v => Math.round(v).toString(16).padStart(2, '0');
  return '#' + h(p[0]) + h(p[1]) + h(p[2]) + (a < 1 ? Math.round(a * 255).toString(16).padStart(2, '0') : '');
}

function parseGradient(bg) {
  if (!bg || bg === 'none' || !/gradient\(/.test(bg)) return null;
  const isRadial = bg.startsWith('radial-gradient');
  let inner = bg.slice(bg.indexOf('(') + 1, bg.lastIndexOf(')'));
  let angle = 180;
  const am = inner.match(/^(-?[\d.]+)deg\s*,\s*/);
  if (am) { angle = parseFloat(am[1]); inner = inner.slice(am[0].length); }
  const stops = [];
  const re = /(rgba?\([^)]+\)|#[0-9a-fA-F]{3,8})(?:\s+(-?[\d.]+)%)?/g;
  let m;
  while ((m = re.exec(inner))) {
    const c = parseColor(m[1], true);
    if (!c) continue;
    stops.push([m[2] !== undefined ? parseFloat(m[2]) / 100 : null, c]);
  }
  if (!stops.length) return null;
  const n = stops.length;
  stops.forEach((s, i) => { if (s[0] === null) s[0] = n === 1 ? 0 : i / (n - 1); });
  return { type: isRadial ? 'radial' : 'linear', angle, stops };
}

(async () => {
  for (const d of [SPEC, SVGIMG, IMGDIR]) fs.mkdirSync(d, { recursive: true });
  for (const f of fs.readdirSync(SVGIMG)) fs.unlinkSync(path.join(SVGIMG, f));
  const browser = await puppeteer.launch({
    executablePath: EDGE, headless: 'new',
    args: ['--disable-gpu', '--allow-file-access-from-files', '--force-device-scale-factor=1'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 3 });

  const manifest = [];
  for (const pg of PAGES) {
    const url = 'file:///' + path.join(ROOT, pg.dir, 'index.html').replace(/\\/g, '/');
    await page.goto(url, { waitUntil: 'networkidle0' });
    await page.evaluate(() => document.fonts.ready);
    await new Promise(r => setTimeout(r, 300));

    const tree = await page.evaluate(() => {
      const root = document.querySelector('.root0') || document.body.firstElementChild;
      const num = v => Math.round(parseFloat(v) * 100) / 100;
      function styleOf(el) {
        const cs = getComputedStyle(el);
        const r = el.getBoundingClientRect();
        return {
          r: [num(r.x), num(r.y), num(r.width), num(r.height)],
          bg: cs.backgroundColor, bgi: cs.backgroundImage, bgs: cs.backgroundSize, bgp: cs.backgroundPosition,
          br: [cs.borderTopLeftRadius, cs.borderTopRightRadius, cs.borderBottomRightRadius, cs.borderBottomLeftRadius].map(v => num(parseFloat(v) || 0)),
          bw: [cs.borderTopWidth, cs.borderRightWidth, cs.borderBottomWidth, cs.borderLeftWidth].map(v => num(parseFloat(v) || 0)),
          bc: cs.borderTopColor, op: num(parseFloat(cs.opacity)), ov: cs.overflow, filt: cs.filter,
          color: cs.color, ff: cs.fontFamily, fs: num(parseFloat(cs.fontSize)), fw: cs.fontWeight,
          lh: cs.lineHeight, ls: cs.letterSpacing, ta: cs.textAlign,
        };
      }
      const SKIP = new Set(['SCRIPT','STYLE','DEFS','CLIPPATH','LINEARGRADIENT','RADIALGRADIENT','STOP','PATH','RECT','CIRCLE','ELLIPSE','USE','G','MASK','FILTER','SYMBOL','TITLE','DESC','IMAGE','POLYGON','POLYLINE','LINE','TSPAN','TEXT']);
      const transparent = c => !c || c === 'transparent' || c === 'rgba(0, 0, 0, 0)';
      function decorated(st) {
        return !transparent(st.bg) || (st.bgi && st.bgi !== 'none') || st.bw.some(v => v > 0);
      }
      function walk(el) {
        const tag = el.tagName.toLowerCase();
        if (SKIP.has(el.tagName.toUpperCase())) return null;
        const st = styleOf(el);
        const base = { tag, id: el.id || null, name: el.getAttribute('data-name') || null, st, kids: [] };
        if (tag === 'svg') {
          if (st.r[2] <= 0 || st.r[3] <= 0) return null;   // 精灵 defs 容器
          base.kind = 'svg';
          return base;
        }
        const txt = el.getAttribute('data-pagx-text');
        if (txt !== null) {
          base.kind = 'text';
          base.text = txt;
          base.fontFamily = el.getAttribute('data-pagx-font-family') || null;
          base.fontStyle = el.getAttribute('data-pagx-font-style') || null;
          const chars = [];
          for (const sp of el.querySelectorAll('span')) {
            const sr = sp.getBoundingClientRect();
            if (sr.width <= 0 && sr.height <= 0) continue;
            const scs = getComputedStyle(sp);
            chars.push({ c: sp.textContent, r: [num(sr.x), num(sr.y), num(sr.width), num(sr.height)], color: scs.color, ff: scs.fontFamily, fs: num(parseFloat(scs.fontSize)), fw: scs.fontWeight });
          }
          base.chars = chars;
          return base;
        }
        for (const ch of el.children) { const k = walk(ch); if (k) base.kids.push(k); }
        if (!base.kids.length) {
          // 叶子：只有可见装饰或直接文本才保留
          let direct = '';
          for (const n of el.childNodes) if (n.nodeType === 3) direct += n.textContent;
          if (direct.trim()) {
            const rg = document.createRange();
            rg.selectNodeContents(el);
            const rects = [...rg.getClientRects()].map(r => [num(r.x), num(r.y), num(r.width), num(r.height)]);
            if (rects.length) {
              base.kind = 'text';
              base.text = direct.trim();
              base.fontFamily = el.getAttribute('data-pagx-font-family') || null;
              base.fontStyle = el.getAttribute('data-pagx-font-style') || null;
              base.textRects = rects;
              return base;
            }
          }
          if (!decorated(st)) return null;
          if (st.r[2] <= 0 || st.r[3] <= 0) return null;
        }
        return base;
      }
      return walk(root);
    });

    if (!tree) { console.log('!! no tree', pg.key); continue; }

    // 烘焙图片时隐藏文字字形：文字由 spec 的 text 节点在 Flutter 侧单独渲染，
    // 若同时烘焙进 PNG 会造成同一段文字绘制两次、出现重影。
    // 用 color:transparent 保留占位与排版，只去掉可见字形。
    await page.addStyleTag({ content: '[data-pagx-text],[data-pagx-text-part]{color:transparent!important;text-shadow:none!important;-webkit-text-stroke:0!important}' });

    let shotCount = 0;
    const imgCopied = new Set();
    async function shot(rect, prefix) {
      const file = `${pg.key}_${prefix}${shotCount++}.png`;
      await page.screenshot({ path: path.join(SVGIMG, file), clip: { x: rect[0], y: rect[1], width: rect[2], height: rect[3] } });
      return 'assets/svgimg/' + file;
    }
    async function process(node, parentBaked) {
      const st = node.st;
      const hasKids = node.kids && node.kids.length > 0;
      const isBlur = st.filt && st.filt.startsWith('blur(');
      const needBake = !parentBaked && !isBlur && (st.op < 1 || (st.filt && st.filt !== 'none')) && (hasKids || node.kind === 'svg');
      if (needBake) {
        node.kind = 'img';
        node.src = await shot(st.r, 'b');
        node.kids = [];
        node.chars = null; node.text = null;
        node.baked = true;
        return;
      }
      if (node.kind === 'svg') { node.src = await shot(st.r, 's'); return; }
      if (st.bgi && st.bgi.includes('url(')) {
        const m = st.bgi.match(/url\(["']?([^"')]+)["']?\)/);
        if (m) {
          // getComputedStyle 可能返回绝对 URL（http://host/assets/x.png / file:///...），
          // 直接 join 会得到不存在的路径导致图片被静默丢弃（宠物形象等照片层丢失的根因）。
          let u = decodeURIComponent(m[1]).replace(/^https?:\/\/[^/]+\//, '').replace(/^file:\/\/\//, '');
          let src = path.join(ROOT, pg.dir, u);
          if (!fs.existsSync(src)) src = path.join(ROOT, pg.dir, path.basename(u));
          const base = path.basename(u);
          if (fs.existsSync(src)) {
            if (!imgCopied.has(base)) { fs.copyFileSync(src, path.join(IMGDIR, base)); imgCopied.add(base); }
            node.img = 'assets/img/' + base;
          } else {
            console.log('!! bg image not found', pg.key, m[1]);
          }
        }
      }
      for (const k of node.kids || []) await process(k, false);
    }
    await process(tree, false);

    let shadowHits = 0, nodeCount = 0, blurCount = 0, spreadHits = 0;
    // 设计稿阴影在导出里是「无 id 的 blur 图层」，这里按几何匹配回 spread（导出丢弃了 spread）
    const designShadows = [];
    for (const [nid, nd] of Object.entries(designNodes)) {
      const rr = nd.absoluteBoundingBox || nd.boundingBox || null;
      for (const e of nd.effects || []) {
        if (e.type !== 'DROP_SHADOW' || e.visible === false) continue;
        designShadows.push({
          nid,
          w: nd.width, h: nd.height,
          dy: (e.offset && e.offset.y) || 0,
          dx: (e.offset && e.offset.x) || 0,
          radius: e.radius || 0,
          spread: e.spread || 0,
        });
      }
    }
    function attachBlur(node) {
      nodeCount++;
      const st = node.st;
      if (st.filt && st.filt.startsWith('blur(')) {
        blurCount++;
        const px = parseFloat(st.filt.slice(5));
        node.blur = px;
        // 匹配：设计节点尺寸相同、y 偏移 = dy、blur 半径 = 2 × CSS σ
        const cand = designShadows.filter(s =>
          Math.abs(s.w - st.r[2]) < 1.5 && Math.abs(s.h - st.r[3]) < 1.5 &&
          Math.abs(s.radius - px * 2) < 1.5);
        if (cand.length) {
          const best = cand[0];
          node.spread = best.spread;
          spreadHits++;
        }
      }
      for (const k of node.kids || []) attachBlur(k);
    }
    attachBlur(tree);

    function slim(node) {
      const st = node.st;
      const out = { k: node.kind || 'box', r: st.r };
      if (node.id) out.id = node.id;
      if (node.name) out.n = node.name;
      if (node.baked) { out.k = 'img'; out.src = node.src; return out; }
      const bg = parseColor(st.bg);
      if (bg) out.bg = bg;
      const grad = parseGradient(st.bgi);
      if (grad) out.grad = grad;
      if (node.img) { out.img = node.img; out.bgs = st.bgs; out.bgp = st.bgp; }
      if (st.br.some(v => v > 0)) out.br = st.br;
      if (st.bw.some(v => v > 0)) { out.bw = st.bw; out.bc = parseColor(st.bc); }
      if (st.op < 1) out.op = st.op;
      if (st.ov === 'hidden') out.clip = true;
      if (node.blur) out.blur = node.blur;
      if (node.spread) out.spread = node.spread;
      if (node.src) { out.k = 'img'; out.src = node.src; return out; }
      if (node.kind === 'text') {
        out.t = node.text;
        out.ff = node.fontFamily || st.ff;
        out.fw = node.fontStyle || st.fw;
        out.fs = st.fs;
        out.c = parseColor(st.color);
        out.lh = st.lh;
        if (st.ls && st.ls !== 'normal') out.ls = st.ls;
        if (st.ta && st.ta !== 'start') out.ta = st.ta;
        out.ch = (node.chars || []).map(c => ({ c: c.c, r: c.r, col: parseColor(c.color), ff: c.ff, fs: c.fs, fw: c.fw }));
        if (!out.ch.length && node.textRects) out.tr = node.textRects;
      }
      if (node.kids && node.kids.length) out.kids = node.kids.map(slim);
      return out;
    }
    const spec = slim(tree);
    spec.key = pg.key;
    spec.title = pg.title;
    fs.writeFileSync(path.join(SPEC, pg.key + '.json'), JSON.stringify(spec));
    const size = fs.statSync(path.join(SPEC, pg.key + '.json')).size;
    manifest.push({ key: pg.key, title: pg.title, shots: shotCount, blur: blurCount, spread: spreadHits, nodes: nodeCount });
    console.log(`${pg.key.padEnd(12)} nodes=${String(nodeCount).padStart(4)} shots=${String(shotCount).padStart(3)} blur=${String(blurCount).padStart(3)} spreadMatched=${String(spreadHits).padStart(3)} spec=${(size / 1024).toFixed(0)}KB`);
  }
  fs.writeFileSync(path.join(OUT, 'manifest.json'), JSON.stringify(manifest, null, 2));
  await browser.close();
  console.log('DONE');
})();
