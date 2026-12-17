// 定位眼睛（贴图绿瞳 → UV → 顶点 → 3D 坐标）与各部位包围盒
const fs = require('fs'), zlib = require('zlib');
const b = fs.readFileSync('adult/model.glb');
const jsonLen = b.readUInt32LE(12);
const j = JSON.parse(b.slice(20, 20 + jsonLen).toString('utf8'));
const binStart = 20 + jsonLen + 8;
const pr = j.meshes[0].primitives[0];

function readPNG(b) {
  let o = 8, idat = [], w, h, bd, ct;
  while (o < b.length) {
    const len = b.readUInt32BE(o), type = b.slice(o + 4, o + 8).toString();
    if (type === 'IHDR') { w = b.readUInt32BE(o + 8); h = b.readUInt32BE(o + 12); bd = b[o + 16]; ct = b[o + 17]; }
    if (type === 'IDAT') idat.push(b.slice(o + 8, o + 8 + len));
    if (type === 'IEND') break;
    o += 12 + len;
  }
  const raw = zlib.inflateSync(Buffer.concat(idat));
  const ch = ({ 0: 1, 2: 3, 3: 1, 4: 2, 6: 4 })[ct];
  const bpp = ch * (bd / 8), stride = w * bpp;
  const out = Buffer.alloc(w * h * ch);
  let prev = Buffer.alloc(stride);
  for (let y = 0; y < h; y++) {
    const ft = raw[y * (stride + 1)];
    const line = Buffer.from(raw.slice(y * (stride + 1) + 1, (y + 1) * (stride + 1)));
    for (let x = 0; x < stride; x++) {
      const a = x >= bpp ? line[x - bpp] : 0, bb = prev[x], c = x >= bpp ? prev[x - bpp] : 0;
      let v = line[x];
      if (ft === 1) v += a; else if (ft === 2) v += bb; else if (ft === 3) v += (a + bb) >> 1;
      else if (ft === 4) { const pp = a + bb - c, pa = Math.abs(pp - a), pb = Math.abs(pp - bb), pc = Math.abs(pp - c); v += (pa <= pb && pa <= pc) ? a : (pb <= pc ? bb : c); }
      line[x] = v & 255;
    }
    line.copy(out, y * stride); prev = line;
  }
  return { w, h, ch, data: out };
}

const img = j.images[j.textures[1].source];
const bv = j.bufferViews[img.bufferView];
const buf = b.slice(binStart + (bv.byteOffset || 0), binStart + (bv.byteOffset || 0) + bv.byteLength);
const im = readPNG(buf);
console.log('tex', im.w, im.h, 'ch', im.ch);

const mask = new Uint8Array(im.w * im.h);
let greenCount = 0;
for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) {
  const i = (y * im.w + x) * im.ch;
  const r = im.data[i], g = im.data[i + 1], bl = im.data[i + 2];
  if (g > r + 15 && g > bl + 15 && g > 60) { mask[y * im.w + x] = 1; greenCount++; }
}
console.log('green px', greenCount);

function acc(idx, comps) {
  const a = j.accessors[idx], v = j.bufferViews[a.bufferView];
  const off = binStart + (v.byteOffset || 0) + (a.byteOffset || 0);
  const stride = v.byteStride || comps * 4, n = a.count;
  const out = new Float32Array(n * comps);
  for (let i = 0; i < n; i++) for (let c = 0; c < comps; c++) out[i * comps + c] = b.readFloatLE(off + i * stride + c * 4);
  return { out, n };
}
const P = acc(pr.attributes.POSITION, 3);
const UV = acc(pr.attributes.TEXCOORD_0, 2);
const n = P.n;
const W = new Float32Array(n * 3);
for (let i = 0; i < n; i++) { W[i * 3] = P.out[i * 3]; W[i * 3 + 1] = -P.out[i * 3 + 2]; W[i * 3 + 2] = P.out[i * 3 + 1]; }

let umin = 9, umax = -9, vmin = 9, vmax = -9;
for (let i = 0; i < n; i++) { const u = UV.out[i * 2], v = UV.out[i * 2 + 1]; if (u < umin) umin = u; if (u > umax) umax = u; if (v < vmin) vmin = v; if (v > vmax) vmax = v; }
console.log('uv range u', umin.toFixed(3), umax.toFixed(3), 'v', vmin.toFixed(3), vmax.toFixed(3));

const hits = [];
for (let i = 0; i < n; i++) {
  const px = Math.min(im.w - 1, Math.max(0, Math.round(UV.out[i * 2] * im.w)));
  const py = Math.min(im.h - 1, Math.max(0, Math.round(UV.out[i * 2 + 1] * im.h)));
  if (mask[py * im.w + px]) hits.push(i);
}
console.log('verts on green', hits.length);
function stats(a) {
  if (!a.length) return null;
  let x0 = 9, x1 = -9, y0 = 9, y1 = -9, z0 = 9, z1 = -9, sx = 0, sy = 0, sz = 0;
  for (const i of a) { const x = W[i * 3], y = W[i * 3 + 1], z = W[i * 3 + 2]; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; if (z < z0) z0 = z; if (z > z1) z1 = z; sx += x; sy += y; sz += z; }
  const m = a.length;
  return { n: m, cx: +(sx / m).toFixed(4), cy: +(sy / m).toFixed(4), cz: +(sz / m).toFixed(4), x: [+x0.toFixed(3), +x1.toFixed(3)], y: [+y0.toFixed(3), +y1.toFixed(3)], z: [+z0.toFixed(3), +z1.toFixed(3)] };
}
// 眼睛在头部前方 (z>0.2) 且 y 0.5~0.8
const front = hits.filter(i => W[i * 3 + 2] > 0.15 && W[i * 3 + 1] > 0.5 && W[i * 3 + 1] < 0.85);
console.log('front hits', front.length);
const Lh = front.filter(i => W[i * 3] < -0.03), Rh = front.filter(i => W[i * 3] >= -0.03);
console.log('eyeL', JSON.stringify(stats(Lh)));
console.log('eyeR', JSON.stringify(stats(Rh)));

// 耳朵：y>0.72 的左右两簇
const ears = [];
for (let i = 0; i < n; i++) if (W[i * 3 + 1] > 0.72) ears.push(i);
console.log('earL', JSON.stringify(stats(ears.filter(i => W[i * 3] < -0.03))));
console.log('earR', JSON.stringify(stats(ears.filter(i => W[i * 3] >= -0.03))));
// 耳尖
let tipL = null, tipR = null, tyL = -9, tyR = -9;
for (const i of ears) { const y = W[i * 3 + 1]; if (W[i * 3] < -0.03) { if (y > tyL) { tyL = y; tipL = i; } } else if (y > tyR) { tyR = y; tipR = i; } }
console.log('earTipL', [W[tipL * 3], W[tipL * 3 + 1], W[tipL * 3 + 2]].map(v => +v.toFixed(3)));
console.log('earTipR', [W[tipR * 3], W[tipR * 3 + 1], W[tipR * 3 + 2]].map(v => +v.toFixed(3)));

// 尾巴：x>0.26 且 y<0.14
const tail = [];
for (let i = 0; i < n; i++) if (W[i * 3] > 0.26 && W[i * 3 + 1] < 0.14) tail.push(i);
console.log('tail', JSON.stringify(stats(tail)));
// 尾尖：z 最大
let tip = tail[0]; for (const i of tail) if (W[i * 3 + 2] > W[tip * 3 + 2]) tip = i;
console.log('tailTip', [W[tip * 3], W[tip * 3 + 1], W[tip * 3 + 2]].map(v => +v.toFixed(3)));
// 尾根：z 最小
let root = tail[0]; for (const i of tail) if (W[i * 3 + 2] < W[root * 3 + 2]) root = i;
console.log('tailRoot', [W[root * 3], W[root * 3 + 1], W[root * 3 + 2]].map(v => +v.toFixed(3)));

// 身体躯干中心
console.log('all', JSON.stringify(stats(Array.from({ length: n }, (_, i) => i))));
