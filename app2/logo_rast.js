// 把新 LOGO（logo2/export/zhuayin-icon-app.svg）栅格化为应用内使用的 PNG
const fs = require('fs');
const path = require('path');
const puppeteer = require('../pptr/node_modules/puppeteer-core');

const ROOT = path.resolve(__dirname, '..');
const SVG = path.join(ROOT, 'logo2/export/zhuayin-icon-app.svg');
const OUT = path.join(__dirname, 'flutter_app/assets/img');
const RES = path.join(__dirname, 'flutter_app/android/app/src/main/res');

const EDGE = process.env.EDGE_PATH || 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe';

async function main() {
  fs.mkdirSync(OUT, { recursive: true });
  const svg = fs.readFileSync(SVG, 'utf8');
  const browser = await puppeteer.launch({ executablePath: EDGE, headless: 'new', args: ['--no-sandbox'] });
  const page = await browser.newPage();

  const shot = async (size, file, bg) => {
    await page.setViewport({ width: size, height: size, deviceScaleFactor: 1 });
    await page.setContent(
      `<!doctype html><html><body style="margin:0;padding:0;background:${bg};width:${size}px;height:${size}px;overflow:hidden">` +
        svg.replace('width="1024" height="1024"', `width="${size}" height="${size}"`) +
        `</body></html>`
    );
    await page.screenshot({ path: file, omitBackground: bg === 'transparent' });
    console.log('wrote', file, size + 'px');
  };

  // 应用内使用：按 3x 栅格化，128 设计尺寸 → 384px
  await shot(384, path.join(OUT, 'logo_app.png'), 'transparent');
  await shot(512, path.join(OUT, 'logo_app_512.png'), 'transparent');

  // Android 启动器图标（自适应图标前景 + 传统 mipmap）
  const sizes = { mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 };
  for (const [k, v] of Object.entries(sizes)) {
    const dir = path.join(RES, 'mipmap-' + k);
    if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
    await shot(v, path.join(dir, 'ic_launcher.png'), 'transparent');
  }

  // 自适应图标前景：108dp 画布，安全区 66dp 居中 → 前景整体占 108/66 比例
  for (const [k, v] of Object.entries({ mdpi: 108, hdpi: 162, xhdpi: 216, xxhdpi: 324, xxxhdpi: 432 })) {
    const dir = path.join(RES, 'mipmap-' + k);
    if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
    await page.setViewport({ width: v, height: v, deviceScaleFactor: 1 });
    const inner = Math.round(v * 66 / 108);
    const pad = Math.round((v - inner) / 2);
    await page.setContent(
      `<!doctype html><html><body style="margin:0;padding:${pad}px;background:transparent;width:${v}px;height:${v}px;box-sizing:border-box;overflow:hidden">` +
        svg.replace('width="1024" height="1024"', `width="${inner}" height="${inner}"`) +
        `</body></html>`
    );
    await page.screenshot({ path: path.join(dir, 'ic_launcher_foreground.png'), omitBackground: true });
    console.log('wrote fg', k, v);
  }

  await browser.close();
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
