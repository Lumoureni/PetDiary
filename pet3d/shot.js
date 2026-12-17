// 用无头 Edge 打开查看器并截图（支持冻结时间点）
// 用法: node shot.js <out.png> [query] [width] [height] [waitMs]
const { spawn } = require('child_process');
const path = require('path');
const fs = require('fs');

const out = process.argv[2] || 'shot.png';
const query = process.argv[3] || '';
const w = process.argv[4] || '1280';
const h = process.argv[5] || '900';
const wait = process.argv[6] || '9000';

const edge = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const url = 'http://127.0.0.1:8765/viewer_alive.html' + (query ? '?' + query : '');
const profile = path.join(require('os').tmpdir(), 'edge-shot-' + Date.now());

const args = [
  '--headless=new',
  '--disable-gpu-sandbox',
  '--use-angle=swiftshader',
  '--enable-unsafe-swiftshader',
  '--ignore-gpu-blocklist',
  '--allow-file-access-from-files',
  '--hide-scrollbars',
  '--no-first-run',
  '--user-data-dir=' + profile,
  '--window-size=' + w + ',' + h,
  '--virtual-time-budget=' + wait,
  '--screenshot=' + path.resolve(out),
  url,
];

const p = spawn(edge, args, { stdio: ['ignore', 'pipe', 'pipe'] });
let err = '';
p.stderr.on('data', (d) => { err += d.toString(); });
p.on('close', (code) => {
  const ok = fs.existsSync(out) && fs.statSync(out).size > 1000;
  console.log(JSON.stringify({ code, ok, size: ok ? fs.statSync(out).size : 0, tail: err.slice(-400) }));
  try { fs.rmSync(profile, { recursive: true, force: true }); } catch (e) {}
  process.exit(ok ? 0 : 1);
});
