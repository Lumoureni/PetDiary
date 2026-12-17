// 验证程序化蒙皮遮罩：确认尾巴/头/耳朵/呼吸区域互不干扰
const fs = require('fs');
const b = fs.readFileSync('adult/model.glb');
const jsonLen = b.readUInt32LE(12);
const j = JSON.parse(b.slice(20, 20 + jsonLen).toString('utf8'));
const binStart = 20 + jsonLen + 8;
const pr = j.meshes[0].primitives[0];
const a = j.accessors[pr.attributes.POSITION], bv = j.bufferViews[a.bufferView];
const off = binStart + (bv.byteOffset || 0) + (a.byteOffset || 0), stride = bv.byteStride || 12, n = a.count;
const W = new Float32Array(n * 3);
for (let i = 0; i < n; i++) { W[i * 3] = b.readFloatLE(off + i * stride); W[i * 3 + 1] = -b.readFloatLE(off + i * stride + 8); W[i * 3 + 2] = b.readFloatLE(off + i * stride + 4); }

const sst = (e0, e1, x) => { const t = Math.min(1, Math.max(0, (x - e0) / (e1 - e0))); return t * t * (3 - 2 * t); };

const TAIL_PIVOT = [0.27, 0.05, -0.44];
function tailMask(x, y, z) {
  const m = sst(0.235, 0.275, x) * (1 - sst(0.10, 0.15, y)) * (1 - sst(0.04, 0.10, z) * (1 - sst(0.27, 0.30, x)));
  const t = Math.min(1, Math.max(0, (z + 0.44) / 0.52));
  return m * t;
}
const headMask = (x, y, z) => sst(0.44, 0.53, y);
const earLMask = (x, y) => sst(0.815, 0.86, y) * (1 - sst(-0.15, -0.10, x));
const earRMask = (x, y) => sst(0.815, 0.86, y) * sst(0.05, 0.10, x);
const breathMask = (x, y) => sst(0.10, 0.20, y) * (1 - sst(0.40, 0.50, y));

function report(name, fn) {
  let c = 0, x0 = 9, x1 = -9, y0 = 9, y1 = -9, z0 = 9, z1 = -9;
  for (let i = 0; i < n; i++) {
    const x = W[i * 3], y = W[i * 3 + 1], z = W[i * 3 + 2];
    const w = fn(x, y, z);
    if (w > 0.5) { c++; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; if (z < z0) z0 = z; if (z > z1) z1 = z; }
  }
  console.log(name.padEnd(8), 'n=' + String(c).padStart(6), 'x[' + x0.toFixed(3) + ',' + x1.toFixed(3) + '] y[' + y0.toFixed(3) + ',' + y1.toFixed(3) + '] z[' + z0.toFixed(3) + ',' + z1.toFixed(3) + ']');
}
report('tail', tailMask);
report('head', headMask);
report('earL', earLMask);
report('earR', earRMask);
report('breath', breathMask);

// 重叠检查
let ov = 0, ov2 = 0;
for (let i = 0; i < n; i++) {
  const x = W[i * 3], y = W[i * 3 + 1], z = W[i * 3 + 2];
  const t = tailMask(x, y, z), h = headMask(x, y, z);
  if (t > 0.3 && h > 0.3) ov++;
  if (t > 0.3 && breathMask(x, y) > 0.3) ov2++;
}
console.log('overlap tail&head', ov, 'tail&breath', ov2);

// 尾巴遮罩俯视图（确认不含前爪）
const Wd = 56, Hd = 20;
const g = Array.from({ length: Hd }, () => new Array(Wd).fill(' '));
for (let i = 0; i < n; i++) {
  const x = W[i * 3], y = W[i * 3 + 1], z = W[i * 3 + 2];
  const w = tailMask(x, y, z);
  if (w <= 0.02) continue;
  const c = Math.min(Wd - 1, Math.max(0, Math.floor((x + 0.31) / 0.68 * (Wd - 1))));
  const r = Math.min(Hd - 1, Math.max(0, Math.floor((0.38 - z) / 0.92 * (Hd - 1))));
  const d = Math.min(9, Math.floor(w * 10));
  if (g[r][c] === ' ' || d > +g[r][c]) g[r][c] = String(d);
}
console.log('TAIL mask top view (front at top), digit = weight*10');
for (let r = 0; r < Hd; r++) console.log((0.38 - r * 0.92 / (Hd - 1)).toFixed(2).padStart(6) + ' ' + g[r].join(''));

// 头部遮罩前视图
const g2 = Array.from({ length: Hd }, () => new Array(Wd).fill(' '));
for (let i = 0; i < n; i++) {
  const x = W[i * 3], y = W[i * 3 + 1];
  const w = headMask(x, y);
  if (w <= 0.02) continue;
  const c = Math.min(Wd - 1, Math.max(0, Math.floor((x + 0.31) / 0.68 * (Wd - 1))));
  const r = Math.min(Hd - 1, Math.max(0, Math.floor((0.90 - y) / 0.90 * (Hd - 1))));
  const d = Math.min(9, Math.floor(w * 10));
  if (g2[r][c] === ' ' || d > +g2[r][c]) g2[r][c] = String(d);
}
console.log('HEAD mask front view');
for (let r = 0; r < Hd; r++) console.log((0.90 - r * 0.90 / (Hd - 1)).toFixed(2).padStart(6) + ' ' + g2[r].join(''));

// 耳朵遮罩前视图
const g3 = Array.from({ length: 12 }, () => new Array(Wd).fill(' '));
for (let i = 0; i < n; i++) {
  const x = W[i * 3], y = W[i * 3 + 1];
  const w = Math.max(earLMask(x, y), earRMask(x, y));
  if (w <= 0.02) continue;
  const c = Math.min(Wd - 1, Math.max(0, Math.floor((x + 0.31) / 0.68 * (Wd - 1))));
  const r = Math.min(11, Math.max(0, Math.floor((0.90 - y) / 0.14 * 11)));
  const d = Math.min(9, Math.floor(w * 10));
  if (g3[r][c] === ' ' || d > +g3[r][c]) g3[r][c] = String(d);
}
console.log('EAR mask front view y 0.76..0.90');
for (let r = 0; r < 12; r++) console.log((0.90 - r * 0.14 / 11).toFixed(2).padStart(6) + ' ' + g3[r].join(''));
