/* 爪印日记 · 高保真原型交互层
   视觉完全来自设计稿导出数据，本文件只负责路由、热区与动效。 */
(function () {
  'use strict';

  var SCREENS = window.__SCREENS__ || [];
  var screensEl = document.getElementById('screens');
  var map = {};
  Array.prototype.forEach.call(screensEl.querySelectorAll('.screen'), function (s) {
    map[s.dataset.screen] = s;
  });

  var GROUPS = [
    { title: '启动动画', keys: ['splash-1', 'splash-2', 'splash-3', 'splash-4'] },
    { title: '登录', keys: ['login-code', 'login-pwd'] },
    { title: '主导航', keys: ['home', 'record', 'ledger', 'mine'] },
    { title: '天上繁星', keys: ['star', 'star-detail', 'star-lit', 'star-msg'] }
  ];
  var TITLE = {};
  SCREENS.forEach(function (s) { TITLE[s.key] = s.title; });

  var current = null;
  var stack = [];
  var toastTimer = null;

  /* ---------------- 路由 ---------------- */
  function show(key, transition) {
    var el = map[key];
    if (!el) return;
    if (current && map[current] && map[current] !== el) {
      map[current].classList.remove('active', 'enter', 'back', 'fade', 'cut', 'play');
    }
    el.classList.remove('enter', 'back', 'fade', 'cut');
    el.classList.add('active');
    if (transition) {
      void el.offsetWidth;
      el.classList.add(transition);
    }
    current = key;
    syncNav();
    if (location.hash !== '#/' + key) {
      history.replaceState(null, '', '#/' + key);
    }
  }

  function go(key, opts) {
    opts = opts || {};
    if (opts.root) stack.length = 0;
    else if (opts.push !== false && current) stack.push(current);
    show(key, opts.transition || 'enter');
  }

  function back() {
    var prev = stack.pop();
    show(prev || 'home', 'back');
  }

  /* ---------------- 侧栏 ---------------- */
  var navEl = document.getElementById('sideNav');
  var navItems = {};
  GROUPS.forEach(function (g) {
    var box = document.createElement('div');
    box.className = 'side-group';
    var t = document.createElement('div');
    t.className = 'side-group-t';
    t.textContent = g.title;
    box.appendChild(t);
    g.keys.forEach(function (k) {
      var b = document.createElement('button');
      b.type = 'button';
      b.className = 'side-item';
      b.innerHTML = '<span class="dot"></span><span></span>';
      b.lastChild.textContent = TITLE[k] || k;
      b.addEventListener('click', function () { jump(k); });
      navItems[k] = b;
      box.appendChild(b);
    });
    navEl.appendChild(box);
  });

  function syncNav() {
    Object.keys(navItems).forEach(function (k) {
      navItems[k].classList.toggle('on', k === current);
    });
  }

  function jump(key) {
    stack.length = 0;
    if (key.indexOf('splash') === 0) { playSplash(); return; }
    show(key, 'fade');
  }

  /* ---------------- Toast ---------------- */
  var toastEl = document.getElementById('toast');
  function toast(msg) {
    toastEl.textContent = msg;
    toastEl.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { toastEl.classList.remove('show'); }, 1700);
  }

  /* ---------------- 热区 ---------------- */
  function find(screenKey, name, idx) {
    var el = map[screenKey];
    if (!el) return null;
    var list = el.querySelectorAll('[data-name="' + name + '"]');
    return list[idx || 0] || null;
  }

  function hit(screenKey, name, handler, idx) {
    var t = find(screenKey, name, idx);
    if (!t) return;
    t.classList.add('tap');
    t.addEventListener('click', function (e) {
      e.stopPropagation();
      handler(t, e);
    });
  }

  function tapAll(screenKey, names, handler) {
    names.forEach(function (n) { hit(screenKey, n, handler); });
  }

  /* ---------------- 底部导航 ---------------- */
  var TABS = {
    '标签-首页': 'home',
    '标签-记录': 'record',
    '标签-账本': 'ledger',
    '标签-我的': 'mine'
  };
  ['home', 'record', 'ledger', 'mine'].forEach(function (k) {
    Object.keys(TABS).forEach(function (name) {
      hit(k, name, function () {
        if (TABS[name] === k) return;
        go(TABS[name], { root: true, transition: 'fade' });
      });
    });
  });

  /* ---------------- 01 首页 ---------------- */
  hit('home', '消息提醒按钮', function () { toast('消息提醒'); });
  hit('home', '宠物状态卡', function () { toast('宠物档案 · 元宝'); });
  hit('home', '补充库存入口', function () { toast('补充库存'); });
  tapAll('home', ['提醒事项入口', '饮食搭配入口', '库存提示入口', '健康档案入口'], function (t) {
    toast(t.getAttribute('data-name').replace('入口', ''));
  });
  tapAll('home', ['知识卡片-当前', '知识卡片-下一张'], function () { toast('养宠知识'); });
  hit('home', '查看全部待办', function () { toast('全部待办'); });
  hit('home', '添加待办按钮', function () { toast('添加待办事项'); });

  // 待办勾选：复用设计稿内「已完成」图形做状态切换
  var doneTpl = find('home', '驱虫已完成');
  var doneInner = doneTpl ? doneTpl.innerHTML : null;
  ['洗澡未完成', '喂食未完成', '驱虫已完成'].forEach(function (name) {
    hit('home', name, function (t) {
      if (!doneInner) return;
      if (t.dataset.done === '1') {
        t.innerHTML = t.dataset.orig;
        t.dataset.done = '0';
      } else {
        if (!t.dataset.orig) t.dataset.orig = t.innerHTML;
        t.innerHTML = doneInner;
        t.dataset.done = '1';
      }
    });
  });

  /* ---------------- 02 日常记录 ---------------- */
  tapAll('record', ['今天-选中', '本周', '本月'], function (t) {
    toast('时间筛选 · ' + t.getAttribute('data-name').replace('-选中', ''));
  });
  hit('record', '添加记录按钮', function () { toast('添加一条记录'); });
  tapAll('record', ['动态-洗护', '动态-散步', '动态-体检'], function (t) {
    toast(t.getAttribute('data-name').replace('动态-', '') + '记录');
  });
  hit('record', '小米手环联动条', function () { toast('小米手环联动'); });

  /* ---------------- 03 宠物账本 ---------------- */
  hit('ledger', '全部', function () { toast('全部账单'); });
  tapAll('ledger', ['账单-猫粮', '账单-体检', '账单-猫砂', '账单-零食'], function (t) {
    toast(t.getAttribute('data-name').replace('账单-', '') + '账单');
  });
  hit('ledger', '本月支出主卡', function () { toast('本月支出明细'); });

  /* ---------------- 04 我的 ---------------- */
  hit('mine', '编辑资料', function () { toast('编辑资料'); });
  hit('mine', '用户信息卡', function () { toast('个人资料'); });
  tapAll('mine', ['记录数据卡', '账本数据卡'], function (t) {
    toast(t.getAttribute('data-name').replace('数据卡', '数据'));
  });
  tapAll('mine', ['萌宠卡', '添加萌宠卡'], function (t) {
    toast(t.getAttribute('data-name') === '萌宠卡' ? '萌宠档案' : '添加萌宠');
  });
  hit('mine', '天上繁星入口卡', function () { go('star'); });
  tapAll('mine', ['设置项-智能提醒', '设置项-多人共养', '设置项-隐私与数据', '设置项-帮助与反馈'],
    function (t) { toast(t.getAttribute('data-name').replace('设置项-', '')); });

  /* ---------------- 登录 ---------------- */
  hit('login-code', '密码登录-未激活', function () {
    go('login-pwd', { push: false, transition: 'fade' });
  });
  hit('login-pwd', '验证码登录-未激活', function () {
    go('login-code', { push: false, transition: 'fade' });
  });
  hit('login-code', '获取验证码按钮', function () { toast('验证码已发送'); });
  hit('login-code', '手机号输入框', function () { toast('请输入手机号'); });
  hit('login-pwd', '手机号输入框', function () { toast('请输入手机号'); });
  hit('login-pwd', '密码输入框', function () { toast('请输入密码'); });
  hit('login-pwd', '忘记密码入口', function () { toast('找回密码'); });
  hit('login-pwd', '密码可见性切换', function () { toast('切换密码可见性'); });
  hit('login-code', '登录主按钮', function () { go('home', { root: true, transition: 'fade' }); });
  hit('login-pwd', '登录主按钮', function () { go('home', { root: true, transition: 'fade' }); });
  tapAll('login-code', ['微信登录按钮', '手机号登录按钮', '邮箱登录按钮'], function (t) {
    toast(t.getAttribute('data-name').replace('按钮', ''));
  });
  tapAll('login-pwd', ['微信登录按钮', '手机号登录按钮', '邮箱登录按钮'], function (t) {
    toast(t.getAttribute('data-name').replace('按钮', ''));
  });
  tapAll('login-code', ['注册入口', '协议文案'], function () { toast('用户协议与隐私政策'); });
  tapAll('login-pwd', ['注册入口', '协议文案'], function () { toast('用户协议与隐私政策'); });
  ['login-code', 'login-pwd'].forEach(function (k) {
    hit(k, '勾选框-已选中', function (t) {
      t.style.opacity = t.style.opacity === '0.25' ? '' : '0.25';
      toast(t.style.opacity ? '已取消同意协议' : '已同意协议');
    });
  });

  /* ---------------- 05 繁星 · 星空视图 ---------------- */
  hit('star', '返回按钮', back);
  hit('star', '列表切换', function () { toast('切换列表视图'); });
  hit('star', '点亮按钮', function () { go('star-lit', { transition: 'fade' }); });
  hit('star', '留言按钮', function () { go('star-msg'); });
  tapAll('star', ['豆豆卡片', '团子卡片', '奶糖卡片'], function () { go('star-detail'); });
  tapAll('star', ['星·豆豆', '星·团子', '星·奶糖'], function (t) {
    toast(t.getAttribute('data-name').replace('星·', '') + '的星');
  });
  hit('star', '当前星星卡', function () { go('star-detail'); });

  /* ---------------- 06 繁星 · 纪念卡详情 ---------------- */
  hit('star-detail', '返回按钮', back);
  hit('star-detail', '分享按钮', function () { toast('分享纪念卡'); });
  hit('star-detail', '点亮按钮', function () { go('star-lit', { transition: 'fade' }); });
  hit('star-detail', '写留言按钮', function () { go('star-msg'); });
  hit('star-detail', '查看全部', function () { toast('全部留言'); });
  hit('star-detail', '编辑故事', function () { toast('编辑故事'); });

  /* ---------------- 07 繁星 · 点亮成功 ---------------- */
  function dismissLit() {
    ['遮罩', '点亮成功弹层'].forEach(function (n) {
      var el = find('star-lit', n);
      if (el) el.classList.add('dismissed');
    });
  }
  hit('star-lit', '返回按钮', back);
  hit('star-lit', '写留言按钮', function () { go('star-msg'); });
  hit('star-lit', '再点一次按钮', dismissLit);
  hit('star-lit', '遮罩', dismissLit);
  // 弹层关闭后，底层即为星空视图，可继续操作
  hit('star-lit', '点亮按钮', function () { toast('已点亮'); });
  hit('star-lit', '留言按钮', function () { go('star-msg'); });

  /* ---------------- 08 繁星 · 留言面板 ---------------- */
  function dismissMsg() {
    ['遮罩', '留言面板'].forEach(function (n) {
      var el = find('star-msg', n);
      if (el) el.classList.add('dismissed');
    });
  }
  hit('star-msg', '关闭按钮', dismissMsg);
  hit('star-msg', '遮罩', dismissMsg);
  hit('star-msg', '发送按钮', function () { toast('留言已发送'); dismissMsg(); });
  tapAll('star-msg', ['快捷一', '快捷二', '快捷三'], function (t) {
    toast('快捷留言 · ' + t.getAttribute('data-name').replace('快捷', ''));
  });
  hit('star-msg', '输入框', function () { toast('写留言'); });
  tapAll('star-msg', ['图片按钮', '表情按钮'], function (t) {
    toast(t.getAttribute('data-name').replace('按钮', ''));
  });
  hit('star-msg', '返回按钮', back);
  hit('star-msg', '点亮按钮', function () { go('star-lit', { transition: 'fade' }); });

  /* ---------------- 启动动画 ---------------- */
  var SPLASH = [
    ['splash-1', 0],
    ['splash-2', 350],
    ['splash-3', 800],
    ['splash-4', 1300]
  ];
  var SPLASH_END = 1900;
  var splashTimers = [];

  function clearSplash() {
    splashTimers.forEach(clearTimeout);
    splashTimers = [];
  }

  function primeFinalOpacity(key) {
    var el = map[key];
    if (!el) return;
    Array.prototype.forEach.call(el.querySelectorAll('[data-name]'), function (n) {
      if (n.dataset.fo) return;
      var o = getComputedStyle(n).opacity;
      n.dataset.fo = '1';
      n.style.setProperty('--fo', o);
    });
  }

  function playSplash() {
    clearSplash();
    stack.length = 0;
    SPLASH.forEach(function (s) {
      splashTimers.push(setTimeout(function () {
        primeFinalOpacity(s[0]);
        show(s[0], 'cut');
        map[s[0]].classList.remove('play');
        void map[s[0]].offsetWidth;
        map[s[0]].classList.add('play');
      }, s[1]));
    });
    splashTimers.push(setTimeout(function () {
      go('home', { root: true, transition: 'fade' });
    }, SPLASH_END));
  }

  ['splash-1', 'splash-2', 'splash-3', 'splash-4'].forEach(function (k) {
    map[k].addEventListener('click', function () {
      clearSplash();
      go('home', { root: true, transition: 'fade' });
    });
  });

  document.getElementById('replaySplash').addEventListener('click', playSplash);

  /* ---------------- 设备缩放 ---------------- */
  var wrap = document.getElementById('deviceWrap');
  var device = document.getElementById('device');

  function fit() {
    var bare = window.innerWidth <= 520;
    document.body.classList.toggle('bare', bare);
    var sideW = bare ? 0 : 268;
    var pad = bare ? 0 : 56;
    var availW = window.innerWidth - sideW - pad;
    var availH = window.innerHeight - pad;
    var s = Math.min(availW / (390 + 24), availH / (844 + 24));
    if (bare) s = window.innerWidth / 390;
    s = Math.max(0.3, Math.min(s, 1.35));
    device.style.setProperty('--s', s);
    wrap.style.width = (390 + (bare ? 0 : 24)) * s + 'px';
    wrap.style.height = (844 + (bare ? 0 : 24)) * s + 'px';
  }
  window.addEventListener('resize', fit);
  fit();

  /* ---------------- 启动 ---------------- */
  var hash = (location.hash || '').replace('#/', '');
  if (map[hash]) show(hash, 'fade');
  else playSplash();
})();
