const puppeteer = require('D:/Project/pptr/node_modules/puppeteer-core');
const path = require('path');
const fs = require('fs');

const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const ROOT = 'C:\\Users\\Administrator\\WorkBuddy\\2026-12-09-10-09-14';
const DIST = 'file:///' + path.join(ROOT, 'app/dist/index.html').replace(/\\/g, '/');
const OUT = path.join(ROOT, 'app/verify');

const sleep = ms => new Promise(r => setTimeout(r, ms));

(async () => {
  const log = [];
  const errors = [];
  try {
  fs.mkdirSync(OUT, { recursive: true });
  const browser = await puppeteer.launch({
    executablePath: EDGE, headless: 'new',
    args: ['--disable-gpu', '--allow-file-access-from-files', '--force-device-scale-factor=1'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 1280, height: 940, deviceScaleFactor: 1 });
  page.on('pageerror', e => errors.push(String(e)));
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });

  const cur = () => page.evaluate(() =>
    (document.querySelector('.screen.active') || {}).dataset?.screen || null);
  const shot = n => page.screenshot({ path: path.join(OUT, `flow_${n}.png`) });
  const tap = async (name, idx = 0) => {
    const ok = await page.evaluate((n, i) => {
      const s = document.querySelector('.screen.active');
      const el = s.querySelectorAll(`[data-name="${n}"]`)[i];
      if (!el) return false;
      el.dispatchEvent(new MouseEvent('click', { bubbles: true }));
      return true;
    }, name, idx);
    if (!ok) throw new Error('热区未找到: ' + name);
    await sleep(450);
  };

  const step = async (label, fn) => {
    await fn();
    log.push(`${label} -> ${await cur()}`);
  };

  await page.goto(DIST, { waitUntil: 'networkidle0' });
  await page.evaluate(() => document.fonts.ready);

  // 1. 启动动画自动播放
  await sleep(150); log.push('启动 0.15s -> ' + await cur());
  await sleep(400); log.push('启动 0.55s -> ' + await cur());
  await sleep(450); log.push('启动 1.0s -> ' + await cur());
  await sleep(500); log.push('启动 1.5s -> ' + await cur());
  await sleep(800); log.push('启动结束 -> ' + await cur());
  await shot('01_after_splash');

  // 2. 底部导航
  await step('点 标签-记录', () => tap('标签-记录'));
  await step('点 标签-账本', () => tap('标签-账本'));
  await step('点 标签-我的', () => tap('标签-我的'));
  await shot('02_mine');

  // 3. 我的 -> 天上繁星
  await step('点 天上繁星入口卡', () => tap('天上繁星入口卡'));
  await shot('03_star');
  await step('点 点亮按钮', () => tap('点亮按钮'));
  await shot('04_star_lit');
  await step('点 再点一次按钮(关闭弹层)', () => tap('再点一次按钮'));
  const litDismissed = await page.evaluate(() => {
    const s = document.querySelector('.screen[data-screen="star-lit"]');
    const m = s.querySelector('[data-name="遮罩"]');
    return m && m.classList.contains('dismissed');
  });
  log.push('点亮弹层已关闭: ' + litDismissed);

  // 4. 留言面板
  await step('点 留言按钮', () => tap('留言按钮'));
  await shot('05_star_msg');
  await step('点 发送按钮', () => tap('发送按钮'));

  // 5. 返回
  await step('点 返回按钮', () => tap('返回按钮'));
  await step('点 返回按钮', () => tap('返回按钮'));
  await step('点 返回按钮', () => tap('返回按钮'));

  // 6. 待办勾选
  await step('点 标签-首页', () => tap('标签-首页'));
  await tap('洗澡未完成');
  const done = await page.evaluate(() => {
    const s = document.querySelector('.screen[data-screen="home"]');
    return s.querySelector('[data-name="洗澡未完成"]').dataset.done;
  });
  log.push('洗澡待办 done=' + done);
  await shot('06_todo_checked');

  // 7. 登录链路
  await page.goto('about:blank');
  await page.goto(DIST + '#/login-code', { waitUntil: 'networkidle0' });
  await page.evaluate(() => document.fonts.ready);
  await sleep(400);
  await shot('07_login_code');
  await step('点 密码登录-未激活', () => tap('密码登录-未激活'));
  await shot('08_login_pwd');
  await step('点 登录主按钮', () => tap('登录主按钮'));
  await shot('09_after_login');

  } catch (e) {
    log.push('FAILED: ' + e.message);
  }
  try { await browser.close(); } catch (e) {}
  console.log(log.join('\n'));
  console.log('errors:', errors.length ? errors : 'none');
})();
