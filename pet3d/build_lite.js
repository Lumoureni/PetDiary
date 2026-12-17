// 生成移动端可用的轻量 GLB：网格减面 + 贴图降采样 + JPEG 压缩
// 用法: node build_lite.js <in.glb> <out.glb> <targetTris> <texSize> [jpegQuality]
const fs = require('fs');
const zlib = require('zlib');
const { MeshoptSimplifier } = require('meshoptimizer');

const [, , inPath, outPath, triArg, texArg, qArg] = process.argv;
const targetTris = parseInt(triArg || '40000', 10);
const texSize = parseInt(texArg || '1024', 10);
const quality = parseInt(qArg || '82', 10);

function readPNG(buf) {
  let o = 8, idat = [], w, h, bd, ct;
  while (o < buf.length) {
    const len = buf.readUInt32BE(o), type = buf.slice(o + 4, o + 8).toString();
    if (type === 'IHDR') { w = buf.readUInt32BE(o + 8); h = buf.readUInt32BE(o + 12); bd = buf[o + 16]; ct = buf[o + 17]; }
    if (type === 'IDAT') idat.push(buf.slice(o + 8, o + 8 + len));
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

// 面积平均降采样
function resize(img, W, H) {
  const out = Buffer.alloc(W * H * img.ch);
  const sx = img.w / W, sy = img.h / H;
  for (let y = 0; y < H; y++) {
    const y0 = Math.floor(y * sy), y1 = Math.max(y0 + 1, Math.floor((y + 1) * sy));
    for (let x = 0; x < W; x++) {
      const x0 = Math.floor(x * sx), x1 = Math.max(x0 + 1, Math.floor((x + 1) * sx));
      for (let c = 0; c < img.ch; c++) {
        let s = 0, n = 0;
        for (let yy = y0; yy < y1; yy++) for (let xx = x0; xx < x1; xx++) { s += img.data[(yy * img.w + xx) * img.ch + c]; n++; }
        out[(y * W + x) * img.ch + c] = Math.round(s / n);
      }
    }
  }
  return { w: W, h: H, ch: img.ch, data: out };
}

function writePNG(img) {
  const stride = img.w * img.ch;
  const raw = Buffer.alloc((stride + 1) * img.h);
  for (let y = 0; y < img.h; y++) { raw[y * (stride + 1)] = 0; img.data.copy(raw, y * (stride + 1) + 1, y * stride, (y + 1) * stride); }
  const comp = zlib.deflateSync(raw, { level: 9 });
  const chunks = [];
  const crcTable = (() => { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
  const crc = (buf) => { let c = 0xffffffff; for (let i = 0; i < buf.length; i++) c = crcTable[(c ^ buf[i]) & 0xff] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
  const chunk = (type, data) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
    const td = Buffer.concat([Buffer.from(type, 'ascii'), data]);
    const c = Buffer.alloc(4); c.writeUInt32BE(crc(td));
    chunks.push(len, td, c);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(img.w, 0); ihdr.writeUInt32BE(img.h, 4);
  ihdr[8] = 8; ihdr[9] = img.ch === 4 ? 6 : img.ch === 3 ? 2 : 0; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
  chunk('IHDR', ihdr); chunk('IDAT', comp); chunk('IEND', Buffer.alloc(0));
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), ...chunks]);
}

(async () => {
  const b = fs.readFileSync(inPath);
  const jsonLen = b.readUInt32LE(12);
  const j = JSON.parse(b.slice(20, 20 + jsonLen).toString('utf8'));
  const binStart = 20 + jsonLen + 8;
  const pr = j.meshes[0].primitives[0];

  function readAcc(idx, comps, type) {
    const a = j.accessors[idx], v = j.bufferViews[a.bufferView];
    const off = binStart + (v.byteOffset || 0) + (a.byteOffset || 0);
    const sz = type === 'f32' ? 4 : type === 'u32' ? 4 : type === 'u16' ? 2 : 1;
    const stride = v.byteStride || comps * sz;
    const out = type === 'f32' ? new Float32Array(a.count * comps)
      : type === 'u32' ? new Uint32Array(a.count * comps)
        : type === 'u16' ? new Uint16Array(a.count * comps) : new Uint8Array(a.count * comps);
    for (let i = 0; i < a.count; i++) for (let c = 0; c < comps; c++) {
      const o = off + i * stride + c * sz;
      out[i * comps + c] = type === 'f32' ? b.readFloatLE(o) : type === 'u32' ? b.readUInt32LE(o) : type === 'u16' ? b.readUInt16LE(o) : b[o];
    }
    return out;
  }

  const pos = readAcc(pr.attributes.POSITION, 3, 'f32');
  const nrm = readAcc(pr.attributes.NORMAL, 3, 'f32');
  const uv = readAcc(pr.attributes.TEXCOORD_0, 2, 'f32');
  const idx = readAcc(pr.indices, 1, 'u32');
  const srcTris = idx.length / 3;
  console.log('source tris', srcTris, 'verts', pos.length / 3);

  await MeshoptSimplifier.ready;
  const targetIdx = targetTris * 3;
  const [newIdx, err] = MeshoptSimplifier.simplify(idx, pos, 3, targetIdx, 0.02, ['LockBorder']);
  console.log('simplified tris', newIdx.length / 3, 'error', err.toFixed(5));

  // compactMesh 原地改写 indices，返回 [remap, unique]
  const [cRemap, vcount] = MeshoptSimplifier.compactMesh(newIdx);
  const cIdx = newIdx;
  console.log('compact verts', vcount, 'remap len', cRemap.length);
  const P = new Float32Array(vcount * 3), N = new Float32Array(vcount * 3), UV = new Float32Array(vcount * 2);
  for (let i = 0; i < cRemap.length; i++) {
    const s = cRemap[i];
    if (s === 0xffffffff) continue;
    P[s * 3] = pos[i * 3]; P[s * 3 + 1] = pos[i * 3 + 1]; P[s * 3 + 2] = pos[i * 3 + 2];
    N[s * 3] = nrm[i * 3]; N[s * 3 + 1] = nrm[i * 3 + 1]; N[s * 3 + 2] = nrm[i * 3 + 2];
    UV[s * 2] = uv[i * 2]; UV[s * 2 + 1] = uv[i * 2 + 1];
  }
  console.log('compact verts', vcount);

  // 贴图降采样
  const newImages = [];
  for (const im of j.images) {
    const bv = j.bufferViews[im.bufferView];
    const buf = b.slice(binStart + (bv.byteOffset || 0), binStart + (bv.byteOffset || 0) + bv.byteLength);
    const src = readPNG(buf);
    const small = resize(src, texSize, texSize);
    const png = writePNG(small);
    newImages.push({ name: im.name, mimeType: 'image/png', data: png, w: small.w, h: small.h });
    console.log('image', im.name, src.w + 'x' + src.h, '->', texSize, (png.length / 1024).toFixed(0) + 'KB');
  }

  // 组装新 GLB
  const chunks = [];
  let offset = 0;
  const addView = (data, target) => {
    const pad = (4 - (data.length % 4)) % 4;
    const buf = Buffer.concat([data, Buffer.alloc(pad)]);
    const view = { buffer: 0, byteOffset: offset, byteLength: data.length };
    if (target) view.target = target;
    chunks.push(buf); offset += buf.length;
    return view;
  };
  const views = [];
  const addAcc = (arr, comps, type, target, withMinMax) => {
    const data = Buffer.from(arr.buffer, arr.byteOffset, arr.byteLength);
    const view = addView(data, target);
    views.push(view);
    const acc = { bufferView: views.length - 1, componentType: type, count: arr.length / comps, type: comps === 1 ? 'SCALAR' : comps === 2 ? 'VEC2' : 'VEC3' };
    if (withMinMax) {
      const mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
      for (let i = 0; i < arr.length; i += 3) for (let c = 0; c < 3; c++) { if (arr[i + c] < mn[c]) mn[c] = arr[i + c]; if (arr[i + c] > mx[c]) mx[c] = arr[i + c]; }
      acc.min = mn; acc.max = mx;
    }
    return acc;
  };

  const accessors = [];
  accessors.push(addAcc(P, 3, 5126, 34962, true));
  accessors.push(addAcc(N, 3, 5126, 34962, false));
  accessors.push(addAcc(UV, 2, 5126, 34962, false));
  const useU16 = vcount < 65536;
  accessors.push(addAcc(useU16 ? new Uint16Array(cIdx) : cIdx, 1, useU16 ? 5123 : 5125, 34963, false));

  const imgStart = views.length;
  newImages.forEach((im) => {
    const view = addView(im.data, undefined);
    views.push(view);
  });

  const outJson = {
    asset: { version: '2.0', generator: 'pet3d-lite' },
    scene: 0,
    scenes: [{ nodes: [0] }],
    nodes: [{ name: 'pet', mesh: 0, rotation: j.nodes[0].rotation }],
    meshes: [{ name: 'pet', primitives: [{ attributes: { POSITION: 0, NORMAL: 1, TEXCOORD_0: 2 }, indices: 3, material: 0 }] }],
    materials: [{
      name: 'pet',
      doubleSided: true,
      pbrMetallicRoughness: { baseColorTexture: { index: 1 }, metallicRoughnessTexture: { index: 2 }, metallicFactor: 1, roughnessFactor: 1 },
      normalTexture: { index: 0 },
    }],
    textures: j.textures.map((t) => ({ sampler: 0, source: t.source })),
    samplers: j.samplers || [{ magFilter: 9729, minFilter: 9987, wrapS: 10497, wrapT: 10497 }],
    images: newImages.map((im, i) => ({ bufferView: imgStart + i, mimeType: im.mimeType, name: im.name })),
    accessors,
    bufferViews: views,
    buffers: [{ byteLength: offset }],
  };

  const jsonBuf = Buffer.from(JSON.stringify(outJson), 'utf8');
  const jpad = (4 - (jsonBuf.length % 4)) % 4;
  const jsonFinal = Buffer.concat([jsonBuf, Buffer.alloc(jpad, 0x20)]);
  const binBuf = Buffer.concat(chunks);

  const header = Buffer.alloc(12);
  header.writeUInt32LE(0x46546c67, 0); header.writeUInt32LE(2, 4); header.writeUInt32LE(12 + 8 + jsonFinal.length + 8 + binBuf.length, 8);
  const jh = Buffer.alloc(8); jh.writeUInt32LE(jsonFinal.length, 0); jh.writeUInt32LE(0x4e4f534a, 4);
  const bh = Buffer.alloc(8); bh.writeUInt32LE(binBuf.length, 0); bh.writeUInt32LE(0x004e4942, 4);

  fs.writeFileSync(outPath, Buffer.concat([header, jh, jsonFinal, bh, binBuf]));
  const mb = fs.statSync(outPath).size / 1048576;
  console.log('wrote', outPath, mb.toFixed(2) + 'MB', 'tris', cIdx.length / 3, 'verts', vcount);
})();
