// 逐帧录制：冻结时间 → 用 __step(dt) 步进 → 截图 → ffmpeg 合成 MP4
// 用法: node record.js <out.mp4> [fps] [seconds] [size] [camQuery]
const puppeteer = require('puppeteer-core');
const path = require('path');
const fs = require('fs');
const { spawnSync } = require('child_process');

const out = process.argv[2] || 'pet_alive.mp4';
const fps = parseInt(process.argv[3] || '24', 10);
const seconds = parseFloat(process.argv[4] || '9');
const size = parseInt(process.argv[5] || '720', 10);
const cam = process.argv[6] || 'cam=18,10,2.15,0.44';

const edge = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const ffmpeg = path.join(__dirname, 'node_modules', 'ffmpeg-static', 'ffmpeg.exe');
const dir = path.join(__dirname, 'frames');
const url = 'http://127.0.0.1:8765/viewer_alive.html?t=0&state=idle&model=adult/model_lite.glb&' + cam;

// 状态时间线：待机 → 开心 → 睡觉
const timeline = [
  { until: 0.0, state: 'idle' },
  { until: 4.2, state: 'idle' },
  { until: 7.4, state: 'happy' },
  { until: 1e9, state: 'sleep' },
];

(async () => {
  fs.mkdirSync(dir, { recursive: true });
  const browser = await puppeteer.launch({
    executablePath: edge, headless: 'new',
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--hide-scrollbars', '--no-first-run', '--window-size=' + size + ',' + size],
  });
  let n = 0;
  try {
    const page = await browser.newPage();
    await page.setViewport({ width: size, height: size, deviceScaleFactor: 1 });
    const errs = [];
    page.on('pageerror', (e) => errs.push(e.message));
    await page.goto(url, { waitUntil: 'load', timeout: 120000 });
    for (let i = 0; i < 240; i++) {
      if (await page.evaluate(() => window.__ready === true)) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    // 隐藏面板，只留猫咪
    await page.addStyleTag({ content: '.panel,.tip{display:none !important;}' });
    const total = Math.round(fps * seconds);
    const dt = 1 / fps;
    const t0 = Date.now();
    for (let f = 0; f < total; f++) {
      const t = f * dt;
      const st = timeline.find((s) => t < s.until).state;
      await page.evaluate((s, d) => { window.__setState(s); window.__step(d); }, st, dt);
      await page.screenshot({ path: path.join(dir, 'f' + String(n).padStart(4, '0') + '.png') });
      n++;
      if (f % 24 === 0) console.log('frame', f, '/', total, 'state', st, ((Date.now() - t0) / 1000).toFixed(1) + 's');
    }
    if (errs.length) console.log('PAGE ERRORS', errs.slice(0, 5));
  } finally {
    await browser.close();
  }
  console.log('captured', n, 'frames');
  const r = spawnSync(ffmpeg, ['-y', '-framerate', String(fps), '-i', path.join(dir, 'f%04d.png'),
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '18', '-movflags', '+faststart', path.resolve(out)], { encoding: 'utf8' });
  console.log('ffmpeg exit', r.status, (r.stderr || '').slice(-300));
  console.log('out', path.resolve(out), fs.existsSync(out) ? fs.statSync(out).size : 0);
})().catch((e) => { console.error('FATAL', e.message); process.exit(1); });
