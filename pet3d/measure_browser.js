// 在浏览器里用「烘焙后的真实几何体 + 贴图颜色」测量眼睛包络（地面真值）
const puppeteer = require('puppeteer-core');
const edge = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';

(async () => {
  const browser = await puppeteer.launch({
    executablePath: edge, headless: 'new',
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-first-run', '--window-size=900,700'],
  });
  try {
    const page = await browser.newPage();
    await page.goto('http://127.0.0.1:8765/viewer_alive.html?t=0&state=idle&model=adult/model_lite.glb', { waitUntil: 'load', timeout: 120000 });
    for (let i = 0; i < 240; i++) {
      if (await page.evaluate(() => window.__ready === true)) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    const res = await page.evaluate(async () => {
      // 重新加载模型，拿到 GLTF 原始结构并按 three 的方式烘焙
      const THREE = await import('three');
      const { GLTFLoader } = await import('three/addons/GLTFLoader.js');
      const gltf = await new Promise((ok, no) => new GLTFLoader().load('adult/model_lite.glb', ok, undefined, no));
      const out = [];
      gltf.scene.updateMatrixWorld(true);
      gltf.scene.traverse((o) => {
        if (!o.isMesh) return;
        const g = o.geometry.clone();
        g.applyMatrix4(o.matrixWorld);
        const pos = g.attributes.position, uv = g.attributes.uv;
        const img = o.material.map.image;
        // 画到 canvas 取像素
        const c = document.createElement('canvas');
        c.width = img.width; c.height = img.height;
        const ctx = c.getContext('2d', { willReadFrequently: true });
        ctx.drawImage(img, 0, 0);
        const px = ctx.getImageData(0, 0, img.width, img.height).data;
        const lin = (v) => { v /= 255; return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); };
        const pts = [];
        let minY = 1e9, maxY = -1e9, minX = 1e9, maxX = -1e9;
        for (let i = 0; i < pos.count; i++) {
          const x = pos.getX(i), y = pos.getY(i), z = pos.getZ(i);
          minY = Math.min(minY, y); maxY = Math.max(maxY, y);
          minX = Math.min(minX, x); maxX = Math.max(maxX, x);
          if (z < 0.18 || y < 0.50 || y > 0.80) continue;
          const u = uv.getX(i), v = uv.getY(i);
          const tx = Math.min(img.width - 1, Math.max(0, Math.round(u * img.width)));
          const ty = Math.min(img.height - 1, Math.max(0, Math.round(v * img.height)));
          const k = (ty * img.width + tx) * 4;
          const r = px[k], gg = px[k + 1], bb = px[k + 2];
          const R = lin(r), G = lin(gg), B = lin(bb);
          const lum = 0.2126 * R + 0.7152 * G + 0.0722 * B;
          const green = G > R * 1.08 && G > B * 1.08 && G > 0.03;
          const dark = lum < 0.035;
          if (green || dark) pts.push([x, y, z, green ? 1 : 0]);
        }
        out.push({ verts: pos.count, bbox: { minX, maxX, minY, maxY }, eyeVerts: pts.length });
        // 按 x 聚类成两只眼
        let cA = -0.105, cB = 0.035;
        let A = [], B = [];
        for (let it = 0; it < 15; it++) {
          A = pts.filter((p) => Math.abs(p[0] - cA) < Math.abs(p[0] - cB));
          B = pts.filter((p) => Math.abs(p[0] - cA) >= Math.abs(p[0] - cB));
          cA = A.reduce((s, p) => s + p[0], 0) / A.length;
          cB = B.reduce((s, p) => s + p[0], 0) / B.length;
        }
        const rep = (a, name) => {
          let x0 = 9, x1 = -9, y0 = 9, y1 = -9, z0 = 9, z1 = -9, sx = 0, sy = 0;
          a.forEach((p) => { x0 = Math.min(x0, p[0]); x1 = Math.max(x1, p[0]); y0 = Math.min(y0, p[1]); y1 = Math.max(y1, p[1]); z0 = Math.min(z0, p[2]); z1 = Math.max(z1, p[2]); sx += p[0]; sy += p[1]; });
          const cx = sx / a.length, cy = sy / a.length;
          let vx = 0, vy = 0, cxy = 0;
          a.forEach((p) => { vx += (p[0] - cx) ** 2; vy += (p[1] - cy) ** 2; cxy += (p[0] - cx) * (p[1] - cy); });
          vx /= a.length; vy /= a.length; cxy /= a.length;
          const th = 0.5 * Math.atan2(2 * cxy, vx - vy);
          const g = a.filter((p) => p[3]);
          let gx0 = 9, gx1 = -9, gy0 = 9, gy1 = -9, gsx = 0, gsy = 0;
          g.forEach((p) => { gx0 = Math.min(gx0, p[0]); gx1 = Math.max(gx1, p[0]); gy0 = Math.min(gy0, p[1]); gy1 = Math.max(gy1, p[1]); gsx += p[0]; gsy += p[1]; });
          return {
            name, n: a.length,
            bbox: [x0, y0, x1, y1].map((v) => +v.toFixed(4)),
            bboxCenter: [+((x0 + x1) / 2).toFixed(4), +((y0 + y1) / 2).toFixed(4)],
            half: [+((x1 - x0) / 2).toFixed(4), +((y1 - y0) / 2).toFixed(4)],
            centroid: [+cx.toFixed(4), +cy.toFixed(4)],
            angleDeg: +(th * 180 / Math.PI).toFixed(1),
            zRange: [+z0.toFixed(4), +z1.toFixed(4)],
            green: g.length ? { n: g.length, center: [+(gsx / g.length).toFixed(4), +(gsy / g.length).toFixed(4)], bbox: [gx0, gy0, gx1, gy1].map((v) => +v.toFixed(4)) } : null,
          };
        };
        out.push(rep(A, 'LEFT'));
        out.push(rep(B, 'RIGHT'));
      });
      return out;
    });
    console.log(JSON.stringify(res, null, 1));
  } finally { await browser.close(); }
})().catch((e) => { console.error('FATAL', e.message); process.exit(1); });
