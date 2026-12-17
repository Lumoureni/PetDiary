// 一次性工具：从烘焙 PNG 图层中擦除文字像素（改进版）。
// spec 里每个字符的 ch.r 宽度为 0，只有 x 坐标；字形宽度按 fs 估算。
// 每段文字用一个覆盖矩形，取上下不含任何文字的“干净行”做垂直插值填充。
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const SPEC_DIR = 'D:/Project/app2/flutter_app/assets/spec';
const IMG_DIR = 'D:/Project/app2/flutter_app/assets/svgimg';

function decodePNG(file) {
  const b = fs.readFileSync(file);
  let o = 8, w, h, ct, id = [];
  while (o < b.length) {
    const len = b.readUInt32BE(o), t = b.toString('ascii', o + 4, o + 8), d = b.slice(o + 8, o + 8 + len);
    if (t === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); ct = d[9]; }
    if (t === 'IDAT') id.push(d);
    o += 12 + len;
  }
  const raw = zlib.inflateSync(Buffer.concat(id));
  const ch = ct === 6 ? 4 : ct === 2 ? 3 : 1;
  const stride = w * ch, out = Buffer.alloc(h * stride);
  let pos = 0;
  function paeth(a, b, c) { const p = a + b - c, pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c); return pa <= pb && pa <= pc ? a : pb <= pc ? b : c; }
  for (let y = 0; y < h; y++) {
    const f = raw[pos++];
    for (let x = 0; x < stride; x++) {
      const a = x >= ch ? out[y * stride + x - ch] : 0;
      const bb = y > 0 ? out[(y - 1) * stride + x] : 0;
      const c = y > 0 && x >= ch ? out[(y - 1) * stride + x - ch] : 0;
      let v = raw[pos++];
      if (f === 1) v += a; else if (f === 2) v += bb; else if (f === 3) v += Math.floor((a + bb) / 2); else if (f === 4) v += paeth(a, bb, c);
      out[y * stride + x] = v & 255;
    }
  }
  return { w, h, ch, out };
}
const crcT = (() => { const t = new Int32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; t[n] = c; } return t; })();
function crc(buf) { let c = -1; for (let i = 0; i < buf.length; i++) c = crcT[(c ^ buf[i]) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; }
function chunk(type, data) { const b = Buffer.alloc(12 + data.length); b.writeUInt32BE(data.length, 0); b.write(type, 4, 'ascii'); data.copy(b, 8); b.writeUInt32BE(crc(b.slice(4, 8 + data.length)), 8 + data.length); return b; }
function encodePNG(img) {
  const { w, h, ch, out } = img;
  const scan = Buffer.alloc(h * (w * ch + 1));
  for (let y = 0; y < h; y++) { scan[y * (w * ch + 1)] = 0; out.copy(scan, y * (w * ch + 1) + 1, y * w * ch, (y + 1) * w * ch); }
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = ch === 4 ? 6 : 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(scan)), chunk('IEND', Buffer.alloc(0))]);
}
function rectOf(n) { return n.r || [0, 0, 0, 0]; }
function effRect(n) {
  const r = rectOf(n), ch = n.ch || [];
  if (!ch.length) return r;
  let l = 1e9, t = 1e9, rr = -1e9, b = -1e9;
  for (const c of ch) {
    const q = c.r || [0, 0, 0, 0];
    const cw = q[2] > 0 ? q[2] : (c.fs || n.fs || 14) * 1.0;
    l = Math.min(l, q[0]); t = Math.min(t, q[1]);
    rr = Math.max(rr, q[0] + cw); b = Math.max(b, q[1] + q[3]);
  }
  return l > 1e8 ? r : [l, t, rr - l, b - t];
}
function inside(a, b) { return a[0] >= b[0] - 0.5 && a[1] >= b[1] - 0.5 && a[0] + a[2] <= b[0] + b[2] + 0.5 && a[1] + a[3] <= b[1] + b[3] + 0.5; }
function overlaps(a, b) { return a[0] < b[0] + b[2] && a[0] + a[2] > b[0] && a[1] < b[1] + b[3] && a[1] + a[3] > b[1]; }

function eraseRegions(img, regions, scale, origin) {
  const { w, h, ch, out } = img;
  // 区域是整页绝对坐标；小卡片图需要减去自身在整页中的原点。
  const ox = origin ? origin[0] : 0, oy = origin ? origin[1] : 0;
  const regs = regions.map(r => ({
    x0: Math.max(0, Math.floor((r[0] - ox) * scale) - 5),
    y0: Math.max(0, Math.floor((r[1] - oy) * scale) - 5),
    x1: Math.min(w, Math.ceil((r[0] + r[2] - ox) * scale) + 5),
    y1: Math.min(h, Math.ceil((r[1] + r[3] - oy) * scale) + 6),
  })).filter(r => r.x1 > r.x0 && r.y1 > r.y0);
  // for each region find nearest “clean” rows (rows not covered by any region) above/below
  for (const rg of regs) {
    for (let x = rg.x0; x < rg.x1; x++) {
      let sy = rg.y0 - 1, ey = rg.y1;
      const covered = y => regs.some(o => x >= o.x0 && x < o.x1 && y >= o.y0 && y < o.y1);
      while (sy >= 0 && covered(sy)) sy--;
      while (ey < h && covered(ey)) ey++;
      if (sy < 0) sy = 0; if (ey >= h) ey = h - 1;
      const sIdx = (sy * w + x) * ch, eIdx = (ey * w + x) * ch;
      for (let y = rg.y0; y < rg.y1; y++) {
        const t = (y - rg.y0) / Math.max(1, rg.y1 - rg.y0 - 1);
        for (let c = 0; c < 3; c++) {
          const val = Math.round(out[sIdx + c] * (1 - t) + out[eIdx + c] * t);
          out[(y * w + x) * ch + c] = val;
        }
        if (ch === 4) out[(y * w + x) * ch + 3] = 255;
      }
    }
  }
  return regs.length;
}

function processPage(key) {
  const spec = JSON.parse(fs.readFileSync(path.join(SPEC_DIR, key + '.json'), 'utf8'));
  const textRects = [], imgs = [];
  function walk(n) {
    if (n.k === 'text') { const e = effRect(n); if (e[2] > 0 && e[3] > 0) textRects.push(e); }
    if (n.k === 'img' && n.src) imgs.push({ src: n.src, r: rectOf(n) });
    for (const k of (n.kids || [])) walk(k);
  }
  walk(spec);
  const byImg = new Map();
  for (const im of imgs) {
    // 整页底图只取完全落在其中的文字；小卡片图取与其相交的文字（这些文字被烘焙进卡片图）。
    const isFull = im.r[2] >= 380 && im.r[3] >= 800;
    const regs = textRects.filter(tr => isFull ? inside(tr, im.r) : overlaps(tr, im.r));
    if (regs.length) byImg.set(im.src, { regs, origin: isFull ? null : im.r });
  }
  let total = 0;
  for (const [src, entry] of byImg) {
    const regs = entry.regs;
    const origin = entry.origin;
    const file = path.join('D:/Project/app2/flutter_app', src);
    if (!fs.existsSync(file)) continue;
    const img = decodePNG(file);
    const scale = img.w / (origin ? origin[2] : 390);
    total += eraseRegions(img, regs, scale, origin);
    fs.writeFileSync(file, encodePNG(img));
  }
  console.log(key + ': ' + textRects.length + ' texts, ' + byImg.size + ' imgs, erased ' + total);
}
for (const f of fs.readdirSync(SPEC_DIR).filter(x => x.endsWith('.json'))) processPage(path.basename(f, '.json'));
console.log('ALL DONE');
