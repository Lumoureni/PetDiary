import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 本地数据层（v0.1 内测形态）。
/// 数据全部存手机本地，接口层 [ApiClient] 已按 PRD 契约预留，
/// v0.2 接入自建后端后只需替换实现，客户端业务代码不改。

String _two(int v) => v < 10 ? '0$v' : '$v';

/// 设计稿里的日期写法：12月8日
String monthDay(DateTime d) => '${d.month}月${d.day}日';

class Pet {
  String id, name, breed, age, weight;
  DateTime? birthday;

  Pet({
    required this.id,
    required this.name,
    required this.breed,
    required this.age,
    required this.weight,
    this.birthday,
  });

  /// 年龄标签：有出生日期则自动计算（H-03③），否则回退旧的 age 字符串。
  String get ageLabel {
    final b = birthday;
    if (b == null) return age;
    return ageLabelFrom(b);
  }

  static String ageLabelFrom(DateTime birthday, [DateTime? now]) {
    final n = now ?? DateTime.now();
    var years = n.year - birthday.year;
    var months = n.month - birthday.month;
    if (n.day < birthday.day) months -= 1;
    if (months < 0) {
      years -= 1;
      months += 12;
    }
    if (years <= 0) return '$months个月';
    return months > 0 ? '$years岁$months个月' : '$years岁';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'breed': breed,
        'age': age,
        'weight': weight,
        if (birthday != null) 'birthday': birthday!.toIso8601String(),
      };
  factory Pet.fromJson(Map<String, dynamic> j) => Pet(
        id: j['id'],
        name: j['name'],
        breed: j['breed'],
        age: j['age'],
        weight: j['weight'],
        birthday: j['birthday'] != null ? DateTime.tryParse(j['birthday']) : null,
      );
}

class Todo {
  String id, title, petName, time;
  String repeatRule;
  DateTime? planTime;
  bool done;
  bool overdue;
  Todo({
    required this.id,
    required this.title,
    required this.petName,
    required this.time,
    this.repeatRule = '无',
    this.planTime,
    this.done = false,
    this.overdue = false,
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'petName': petName,
        'time': time,
        'repeatRule': repeatRule,
        if (planTime != null) 'planTime': planTime!.toIso8601String(),
        'done': done,
        'overdue': overdue,
      };
  factory Todo.fromJson(Map<String, dynamic> j) => Todo(
        id: j['id'],
        title: j['title'],
        petName: j['petName'],
        time: j['time'],
        repeatRule: j['repeatRule'] ?? '无',
        planTime: j['planTime'] != null ? DateTime.tryParse(j['planTime']) : null,
        done: j['done'] ?? false,
        overdue: j['overdue'] ?? false,
      );
}

class RecordItem {
  String id, category, title, detail;
  String petName;
  DateTime date;
  RecordItem({
    required this.id,
    required this.category,
    required this.title,
    required this.detail,
    required this.date,
    this.petName = '',
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'title': title,
        'detail': detail,
        'petName': petName,
        'date': date.toIso8601String(),
      };
  factory RecordItem.fromJson(Map<String, dynamic> j) => RecordItem(
        id: j['id'],
        category: j['category'],
        title: j['title'],
        detail: j['detail'],
        petName: j['petName'] ?? '',
        date: DateTime.parse(j['date']),
      );
}

class Bill {
  String id, title, category;

  /// 金额唯一真值：整数「分」（TD-05）；展示层用 [amount] 格式化为元。
  int amountCents;
  DateTime date;
  Bill({
    required this.id,
    required this.title,
    required this.category,
    required this.amountCents,
    required this.date,
  });

  double get amount => amountCents / 100;

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'category': category, 'amount_cents': amountCents, 'date': date.toIso8601String()};
  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
        id: j['id'],
        title: j['title'],
        category: j['category'],
        amountCents: j['amount_cents'] ?? (((j['amount'] as num?) ?? 0).toDouble() * 100).round(),
        date: DateTime.parse(j['date']),
      );
}

class InventoryItem {
  String id, name, unit;
  double qty, dailyUse;
  String link;
  InventoryItem({
    required this.id,
    required this.name,
    required this.unit,
    required this.qty,
    required this.dailyUse,
    this.link = '',
  });
  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'unit': unit, 'qty': qty, 'dailyUse': dailyUse, 'link': link};
  factory InventoryItem.fromJson(Map<String, dynamic> j) => InventoryItem(
        id: j['id'],
        name: j['name'],
        unit: j['unit'],
        qty: (j['qty'] as num).toDouble(),
        dailyUse: (j['dailyUse'] as num).toDouble(),
        link: j['link'] ?? '',
      );

  /// PRD 6.2：预计可用天数 = 当前数量 ÷ 日均消耗量，向上取整
  int get daysLeft => dailyUse <= 0 ? -1 : (qty / dailyUse).ceil();

  /// 订单链接平台识别（S-04②）
  String get platformName {
    final u = link.toLowerCase();
    if (u.contains('taobao') || u.contains('tmall') || u.contains('tb.cn')) return '淘宝';
    if (u.contains('jd.com') || u.contains('jd.hk')) return '京东';
    if (u.contains('pinduoduo') || u.contains('yangkeduo')) return '拼多多';
    if (u.contains('douyin') || u.contains('feigua')) return '抖音';
    return '其他';
  }

  static bool validLink(String url) {
    final u = url.trim();
    return u.isEmpty || Uri.tryParse(u)?.hasScheme == true && (u.startsWith('http://') || u.startsWith('https://'));
  }
}

/// 消耗记录（S-03④）：用于 14 天日均消耗计算。
class ConsumableLog {
  String id, itemId;
  double qty;
  DateTime date;
  ConsumableLog({required this.id, required this.itemId, required this.qty, required this.date});
  Map<String, dynamic> toJson() => {'id': id, 'itemId': itemId, 'qty': qty, 'date': date.toIso8601String()};
  factory ConsumableLog.fromJson(Map<String, dynamic> j) => ConsumableLog(
        id: j['id'],
        itemId: j['itemId'],
        qty: (j['qty'] as num).toDouble(),
        date: DateTime.parse(j['date']),
      );
}

/// 本地提醒消息（H-02 / P-20）：kind=inventory|todo，refId 指向对应实体。
class ReminderMessage {
  final String title, sub, kind, refId;
  const ReminderMessage({required this.title, required this.sub, required this.kind, required this.refId});
}

/// 预留接口层：v0.2 接入自建后端（Go 单体 + PostgreSQL）
class ApiClient {
  final String baseUrl;
  const ApiClient({this.baseUrl = ''});

  bool get enabled => baseUrl.isNotEmpty;

  Future<void> sendSmsCode(String phone) async {
    if (!enabled) throw UnimplementedError('本地模式：不发送真实短信');
    // TODO(v0.2): POST $baseUrl/api/v1/auth/sms/send
  }

  Future<Map<String, dynamic>> loginByCode(String phone, String code) async {
    if (!enabled) throw UnimplementedError('本地模式');
    // TODO(v0.2): POST $baseUrl/api/v1/auth/login
    return {};
  }

  Future<void> syncAll(Map<String, dynamic> payload) async {
    if (!enabled) return;
    // TODO(v0.2): POST $baseUrl/api/v1/sync
  }
}

/// v0.1 本地 Mock 短信网关：随机 6 位码 + 5 分钟 TTL + 60 秒重发 + 错误 5 次锁定 10 分钟。
/// 注意：客户端锁定与 TTL 仅用于内测演示，不得进入含真实用户数据的版本。
class MockSmsProvider {
  String? _code;
  DateTime? _sentAt;
  DateTime? _lockedUntil;
  int _errors = 0;

  static const ttl = Duration(minutes: 5);
  static const resend = Duration(seconds: 60);
  static const lockDuration = Duration(minutes: 10);

  bool get canResend => _sentAt == null || DateTime.now().difference(_sentAt!) >= resend;
  bool get locked => _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);
  int get secondsToResend =>
      _sentAt == null ? 0 : resend.inSeconds - DateTime.now().difference(_sentAt!).inSeconds;

  String send() {
    final rnd = Random();
    _code = List.generate(6, (_) => rnd.nextInt(10)).join();
    _sentAt = DateTime.now();
    _errors = 0;
    return _code!;
  }

  /// 返回 null 表示通过，否则返回错误文案
  String? verify(String input) {
    if (locked) return '错误次数过多，请 10 分钟后再试';
    if (_code == null) return '请先获取验证码';
    if (DateTime.now().difference(_sentAt!) > ttl) return '验证码已过期，请重新获取';
    if (input != _code) {
      _errors++;
      if (_errors >= 5) _lockedUntil = DateTime.now().add(lockDuration);
      return '验证码错误';
    }
    _code = null;
    return null;
  }
}

class Store extends ChangeNotifier {
  static const _kKey = 'zhuayin_store_v2';

  final ApiClient api = const ApiClient();
  final MockSmsProvider sms = MockSmsProvider();

  bool loggedIn = false;
  String phone = '';
  String nickname = '梨梨';
  String city = '上海静安';
  String mood = '心情不错';

  /// 养宠第 N 天（设计稿 428）
  int companionDays = 428;

  /// 连续陪伴天数（设计稿 26）
  int streakDays = 26;

  /// 上月支出（元），用于「较上月增加 x%」
  double lastMonthTotal = 1189.00;

  /// 本周散步目标（设计稿 12 次）
  int walkGoal = 12;

  // ---------- 智能提醒设置（M-05，持久化） ----------
  bool remindEnabled = true;
  String remindTime = '20:00';
  int remindAdvanceDays = 3;
  String dndStart = '22:00';
  String dndEnd = '08:00';

  /// 帮助与反馈提交留痕（M-08）
  List<String> feedback = [];

  /// 消息已读水位（H-02 未读红点）：messageCount 超过它即视为有未读
  int messagesSeenCount = 0;

  /// 消耗记录（S-03④）
  List<ConsumableLog> consumableLogs = [];

  List<Pet> pets = [];
  List<Todo> todos = [];
  List<RecordItem> records = [];
  List<Bill> bills = [];
  List<InventoryItem> inventory = [];

  Store() {
    seed();
  }

  static DateTime _day(int daysAgo) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day).subtract(Duration(days: daysAgo));
  }

  /// 种子数据：首屏可见文案与设计稿一致（宠物元宝、3 项待办、18 条本周记录、¥1,286.50 本月支出）
  void seed() {
    pets = [Pet(id: 'p1', name: '元宝', breed: '金渐层', age: '3岁', weight: '4.2kg')];

    todos = [
      Todo(id: 't1', title: '洗澡', petName: '元宝', time: '昨天 15:00', overdue: true),
      Todo(id: 't2', title: '喂食', petName: '元宝', time: '今天 20:00'),
      Todo(id: 't3', title: '驱虫', petName: '元宝', time: '今天 21:00', done: true),
    ];

    final today = _day(0);
    records = [
      RecordItem(
          id: 'r1',
          category: '洗护',
          title: '洗护 · 泡沫浴',
          detail: '${monthDay(today)} · 在家完成，吹毛很配合',
          date: today),
      RecordItem(
          id: 'r2',
          category: '散步',
          title: '傍晚散步 · 45 分钟',
          detail: '${monthDay(today)} · 静安公园，遇到两只柯基',
          date: today),
      RecordItem(
          id: 'r3',
          category: '就医',
          title: '年度体检 · 指标正常',
          detail: '${monthDay(_day(6))} · 安心宠物医院，体重 4.2kg',
          date: _day(6)),
    ];

    // 本周其余 15 条：散步 8 / 洗护 3 / 饮食 4，合计本周 散步 9 洗护 4 就医 1 饮食 4
    const walkTitles = ['傍晚散步 · 30 分钟', '晨间散步 · 20 分钟', '公园散步 · 40 分钟'];
    const careTitles = ['洗护 · 梳毛', '洗护 · 剪指甲', '洗护 · 泡沫浴'];
    const dietTitles = ['饮食 · 主食罐头', '饮食 · 冻干加餐', '饮食 · 换粮过渡'];
    var idx = 0;
    void fill(String category, List<String> titles, int count) {
      for (var i = 0; i < count; i++) {
        final d = _day(1 + (idx % 6));
        records.add(RecordItem(
          id: 'r${records.length + 1}',
          category: category,
          title: titles[i % titles.length],
          detail: '${monthDay(d)} · 手机记录',
          date: d,
        ));
        idx++;
      }
    }

    fill('散步', walkTitles, 8);
    fill('洗护', careTitles, 3);
    fill('饮食', dietTitles, 4);

    // 历史记录：补足设计稿「186 条」累计记录
    const histTitles = {
      '散步': ['傍晚散步 · 30 分钟', '晨间散步 · 20 分钟', '公园散步 · 40 分钟'],
      '洗护': ['洗护 · 梳毛', '洗护 · 剪指甲', '洗护 · 泡沫浴'],
      '就医': ['疫苗接种', '驱虫复查', '年度体检 · 指标正常'],
      '饮食': ['饮食 · 主食罐头', '饮食 · 冻干加餐', '饮食 · 换粮过渡'],
    };
    const histCats = ['散步', '洗护', '饮食', '散步', '就医', '散步', '饮食', '洗护'];
    for (var i = 0; i < 168; i++) {
      final cat = histCats[i % histCats.length];
      final titles = histTitles[cat]!;
      final d = _day(8 + (i * 2) % 420);
      records.add(RecordItem(
        id: 'r${records.length + 1}',
        category: cat,
        title: titles[i % titles.length],
        detail: '${monthDay(d)} · 手机记录',
        date: d,
      ));
    }

    // 账单：近 30 天 6 笔合计 ¥1,286.50（粮食 720.10 / 医疗 386.00 / 用品 180.40）
    bills = [
      Bill(id: 'b1', title: '进口猫粮 2kg', category: '粮食', amountCents: 26800, date: _day(3)),
      Bill(id: 'b2', title: '年度体检套餐', category: '医疗', amountCents: 38600, date: _day(6)),
      Bill(id: 'b3', title: '豆腐猫砂 6L', category: '用品', amountCents: 8900, date: _day(9)),
      Bill(id: 'b4', title: '冻干零食礼盒', category: '粮食', amountCents: 15800, date: _day(11)),
      Bill(id: 'b5', title: '主食罐头 12 罐', category: '粮食', amountCents: 29410, date: _day(17)),
      Bill(id: 'b6', title: '猫抓板', category: '用品', amountCents: 9140, date: _day(21)),
      // 历史账单：合计 ¥7,333.50，累计支出 ¥8,620.00
      Bill(id: 'b7', title: '智能猫砂盆', category: '用品', amountCents: 129900, date: _day(55)),
      Bill(id: 'b8', title: '年度疫苗', category: '医疗', amountCents: 68000, date: _day(80)),
      Bill(id: 'b9', title: '进口猫粮 2kg ×3', category: '粮食', amountCents: 80400, date: _day(121)),
      Bill(id: 'b10', title: '宠物保险', category: '医疗', amountCents: 156000, date: _day(161)),
      Bill(id: 'b11', title: '猫爬架', category: '用品', amountCents: 89950, date: _day(180)),
      Bill(id: 'b12', title: '冻干零食礼盒', category: '粮食', amountCents: 31600, date: _day(215)),
      Bill(id: 'b13', title: '体检复查', category: '医疗', amountCents: 42000, date: _day(251)),
      Bill(id: 'b14', title: '豆腐猫砂 6L ×2', category: '用品', amountCents: 17800, date: _day(273)),
      Bill(id: 'b15', title: '主食罐头 12 罐', category: '粮食', amountCents: 66000, date: _day(298)),
      Bill(id: 'b16', title: '疫苗加强', category: '医疗', amountCents: 51700, date: _day(334)),
    ];

    inventory = [
      InventoryItem(id: 'i1', name: '猫粮', unit: 'g', qty: 180, dailyUse: 60),
      InventoryItem(id: 'i2', name: '猫砂', unit: 'L', qty: 6, dailyUse: 0.6),
    ];
  }

  // ---------- 派生数据 ----------

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  int get todayRecordCount => records.where((r) => _sameDay(r.date, DateTime.now())).length;

  int get weekRecordCount {
    final from = _day(6);
    return records.where((r) => !r.date.isBefore(from)).length;
  }

  Map<String, int> get weekCategoryCounts {
    final from = _day(6);
    final m = <String, int>{};
    for (final r in records.where((r) => !r.date.isBefore(from))) {
      m[r.category] = (m[r.category] ?? 0) + 1;
    }
    return m;
  }

  int get weekWalkCount => weekCategoryCounts['散步'] ?? 0;

  int get doneCount => todos.where((t) => t.done).length;

  /// 本月支出（近 30 天）：先按「分」整数求和再转元，杜绝浮点累加误差（L-01 合计一致性）
  int get monthTotalCents {
    final from = _day(29);
    var sum = 0;
    for (final b in bills.where((b) => !b.date.isBefore(from))) {
      sum += b.amountCents;
    }
    return sum;
  }

  double get monthTotal => monthTotalCents / 100;

  int get totalSpendCents {
    var sum = 0;
    for (final b in bills) {
      sum += b.amountCents;
    }
    return sum;
  }

  double get totalSpend => totalSpendCents / 100;

  Map<String, int> get monthCategoryTotalsCents {
    final from = _day(29);
    final m = <String, int>{};
    for (final b in bills.where((b) => !b.date.isBefore(from))) {
      m[b.category] = (m[b.category] ?? 0) + b.amountCents;
    }
    return m;
  }

  Map<String, double> get monthCategoryTotals =>
      monthCategoryTotalsCents.map((k, v) => MapEntry(k, v / 100));

  double get monthGrowth {
    if (lastMonthTotal <= 0) return 0;
    return (monthTotal - lastMonthTotal) / lastMonthTotal * 100;
  }

  // ---------- 按自然月统计（P-08 月份切换，L-05） ----------

  bool _sameMonth(DateTime d, int year, int month) => d.year == year && d.month == month;

  List<Bill> billsOfMonth(int year, int month) =>
      bills.where((b) => _sameMonth(b.date, year, month)).toList();

  int monthTotalCentsFor(int year, int month) {
    var sum = 0;
    for (final b in billsOfMonth(year, month)) {
      sum += b.amountCents;
    }
    return sum;
  }

  double monthTotalFor(int year, int month) => monthTotalCentsFor(year, month) / 100;

  Map<String, int> monthCategoryTotalsCentsFor(int year, int month) {
    final m = <String, int>{};
    for (final b in billsOfMonth(year, month)) {
      m[b.category] = (m[b.category] ?? 0) + b.amountCents;
    }
    return m;
  }

  List<RecordItem> recordsOfMonth(int year, int month) =>
      records.where((r) => _sameMonth(r.date, year, month)).toList();

  InventoryItem? get lowestStock {
    if (inventory.isEmpty) return null;
    final scored = inventory.map((e) => MapEntry(e, predictedDays(e))).toList();
    final list = scored.where((e) => e.value != null).toList();
    if (list.isEmpty) return null;
    list.sort((a, b) => a.value!.compareTo(b.value!));
    return list.first.key;
  }

  String get inventoryHint {
    final it = lowestStock;
    if (it == null) return '还没有库存记录，点右侧添加';
    final d = predictedDays(it);
    if (d == null) return '${it.name}暂无预测，补充日均消耗后可估算';
    if (d <= 0) return '${it.name}已经用完了，快去补货';
    return '按当前食量，${it.name}还能吃 $d 天';
  }

  String greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return '早上好，爪印日记';
    if (h < 14) return '中午好，爪印日记';
    if (h < 18) return '下午好，爪印日记';
    return '晚上好，爪印日记';
  }

  // ---------- 提醒消息（H-02 / P-20） ----------

  bool _isTodayOrOverdue(Todo t) {
    if (t.done) return false;
    if (t.overdue) return true;
    final p = t.planTime;
    if (p != null && _sameDay(p, DateTime.now())) return true;
    return t.time.contains('今天');
  }

  /// 本地生成提醒：库存预测 ≤5 天 + 今日/逾期未完成待办
  List<ReminderMessage> buildMessages() {
    final out = <ReminderMessage>[];
    for (final it in inventory) {
      final d = predictedDays(it);
      if (d != null && d <= 5) {
        out.add(ReminderMessage(
          title: '库存提醒 · ${it.name}',
          sub: d <= 0 ? '已用完，去补充' : '还能用 $d 天',
          kind: 'inventory',
          refId: it.id,
        ));
      }
    }
    for (final t in todos.where(_isTodayOrOverdue)) {
      out.add(ReminderMessage(
        title: '待办${t.overdue ? '逾期' : '今日'} · ${t.title}',
        sub: t.time,
        kind: 'todo',
        refId: t.id,
      ));
    }
    return out;
  }

  int get messageCount => buildMessages().length;

  bool get hasUnreadMessages => messageCount > messagesSeenCount;

  void markMessagesSeen() {
    messagesSeenCount = messageCount;
    _changed();
  }

  // ---------- 持久化 ----------

  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_kKey);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      loggedIn = j['loggedIn'] ?? false;
      phone = j['phone'] ?? '';
      nickname = j['nickname'] ?? nickname;
      city = j['city'] ?? city;
      mood = j['mood'] ?? mood;
      companionDays = j['companionDays'] ?? companionDays;
      streakDays = j['streakDays'] ?? streakDays;
      lastMonthTotal = (j['lastMonthTotal'] as num?)?.toDouble() ?? lastMonthTotal;
      walkGoal = j['walkGoal'] ?? walkGoal;
      remindEnabled = j['remindEnabled'] ?? remindEnabled;
      remindTime = j['remindTime'] ?? remindTime;
      remindAdvanceDays = j['remindAdvanceDays'] ?? remindAdvanceDays;
      dndStart = j['dndStart'] ?? dndStart;
      dndEnd = j['dndEnd'] ?? dndEnd;
      if (j['feedback'] != null) feedback = (j['feedback'] as List).map((e) => e.toString()).toList();
      messagesSeenCount = j['messagesSeenCount'] ?? messagesSeenCount;
      if (j['consumableLogs'] != null) {
        consumableLogs = (j['consumableLogs'] as List).map((e) => ConsumableLog.fromJson(e)).toList();
      }
      if (j['pets'] != null) pets = (j['pets'] as List).map((e) => Pet.fromJson(e)).toList();
      if (j['todos'] != null) todos = (j['todos'] as List).map((e) => Todo.fromJson(e)).toList();
      if (j['records'] != null) records = (j['records'] as List).map((e) => RecordItem.fromJson(e)).toList();
      if (j['bills'] != null) bills = (j['bills'] as List).map((e) => Bill.fromJson(e)).toList();
      if (j['inventory'] != null) {
        inventory = (j['inventory'] as List).map((e) => InventoryItem.fromJson(e)).toList();
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(
      _kKey,
      jsonEncode({
        'loggedIn': loggedIn,
        'phone': phone,
        'nickname': nickname,
        'city': city,
        'mood': mood,
        'companionDays': companionDays,
        'streakDays': streakDays,
        'lastMonthTotal': lastMonthTotal,
        'walkGoal': walkGoal,
        'remindEnabled': remindEnabled,
        'remindTime': remindTime,
        'remindAdvanceDays': remindAdvanceDays,
        'dndStart': dndStart,
        'dndEnd': dndEnd,
        'feedback': feedback,
        'messagesSeenCount': messagesSeenCount,
        'consumableLogs': consumableLogs.map((e) => e.toJson()).toList(),
        'pets': pets.map((e) => e.toJson()).toList(),
        'todos': todos.map((e) => e.toJson()).toList(),
        'records': records.map((e) => e.toJson()).toList(),
        'bills': bills.map((e) => e.toJson()).toList(),
        'inventory': inventory.map((e) => e.toJson()).toList(),
      }),
    );
  }

  // ---------- 变更 API（S2.2：面板唯一写入口，内部负责变更 + 通知 + 持久化） ----------

  // Windows 时钟粒度较粗，microsecondsSinceEpoch 连续调用可能相同；加自增序号保证唯一。
  static int _seq = 0;
  String _newId(String prefix) => '$prefix${DateTime.now().millisecondsSinceEpoch}_${_seq++}';

  void _changed() {
    save();
    notifyListeners();
  }

  // ----- 待办 -----

  void addTodo(
    String title,
    String time, {
    String? petName,
    DateTime? planTime,
    String repeatRule = '无',
  }) {
    todos.insert(
      0,
      Todo(
        id: _newId('t'),
        title: title,
        petName: petName ?? (pets.isNotEmpty ? pets.first.name : '元宝'),
        time: time,
        planTime: planTime,
        repeatRule: repeatRule,
      ),
    );
    _changed();
  }

  void setTodoDone(String id, bool done) {
    final t = todos.firstWhere((e) => e.id == id);
    t.done = done;
    if (done) t.overdue = false;
    _changed();
  }

  void toggleTodo(String id) {
    final t = todos.firstWhere((e) => e.id == id);
    setTodoDone(id, !t.done);
  }

  void updateTodo(
    String id, {
    String? title,
    String? petName,
    String? time,
    DateTime? planTime,
    String? repeatRule,
  }) {
    final t = todos.firstWhere((e) => e.id == id);
    if (title != null) t.title = title;
    if (petName != null) t.petName = petName;
    if (time != null) t.time = time;
    if (planTime != null) t.planTime = planTime;
    if (repeatRule != null) t.repeatRule = repeatRule;
    _changed();
  }

  void removeTodo(String id) {
    todos.removeWhere((e) => e.id == id);
    _changed();
  }

  // ----- 记录 -----

  void addRecord(String category, String title, String detail, {DateTime? date, String? petName}) {
    final now = DateTime.now();
    records.insert(
      0,
      RecordItem(
        id: _newId('r'),
        category: category,
        title: title,
        detail: detail.isEmpty ? '${monthDay(now)} · 手机记录' : detail,
        petName: petName ?? (pets.isNotEmpty ? pets.first.name : ''),
        date: date ?? DateTime(now.year, now.month, now.day),
      ),
    );
    _changed();
  }

  void removeRecord(String id) {
    records.removeWhere((e) => e.id == id);
    _changed();
  }

  // ----- 账单（金额一律「分」） -----

  void addBill(String title, String category, int amountCents, {DateTime? date}) {
    final now = DateTime.now();
    bills.insert(
      0,
      Bill(
        id: _newId('b'),
        title: title,
        category: category,
        amountCents: amountCents,
        date: date ?? DateTime(now.year, now.month, now.day),
      ),
    );
    _changed();
  }

  void removeBill(String id) {
    bills.removeWhere((e) => e.id == id);
    _changed();
  }

  // ----- 宠物 -----

  void addPet(
    String name,
    String breed,
    String age,
    String weight, {
    DateTime? birthday,
    String? avatarPath,
  }) {
    final p = Pet(
      id: _newId('p'),
      name: name,
      breed: breed,
      age: birthday != null ? Pet.ageLabelFrom(birthday) : age,
      weight: weight,
      birthday: birthday,
    );
    pets.add(p);
    // 首只宠物自动设为默认（M-04④）：列表顺序即默认顺序，始终把默认放最前。
    if (pets.length == 1) {
      // 无需移动
    }
    _changed();
  }

  void updatePet(
    String id, {
    String? name,
    String? breed,
    String? age,
    String? weight,
    DateTime? birthday,
    String? avatarPath,
  }) {
    final p = pets.firstWhere((e) => e.id == id);
    if (name != null) p.name = name;
    if (breed != null) p.breed = breed;
    if (weight != null) p.weight = weight;
    if (birthday != null) {
      p.birthday = birthday;
      p.age = Pet.ageLabelFrom(birthday);
    } else if (age != null) {
      p.age = age;
    }
    _changed();
  }

  void removePet(String id) {
    if (pets.length <= 1) return; // 最后一只不可删
    pets.removeWhere((e) => e.id == id);
    _changed();
  }

  /// M-03② 切换当前宠物：把目标挪到列表首位（首页状态卡读 first）。
  void switchDefaultPet(String id) {
    final i = pets.indexWhere((e) => e.id == id);
    if (i <= 0) return;
    final p = pets.removeAt(i);
    pets.insert(0, p);
    _changed();
  }

  // ----- 资料与设置 -----

  void setProfile(String nick, String cityName) {
    nickname = nick;
    city = cityName;
    _changed();
  }

  void updateProfile({String? nickname, String? city, String? avatarPath}) {
    if (nickname != null && nickname.trim().isNotEmpty) this.nickname = nickname.trim();
    if (city != null) this.city = city;
    _changed();
  }

  void updateReminderSettings({
    bool? enabled,
    String? remindTime,
    int? advanceDays,
    String? dndStart,
    String? dndEnd,
  }) {
    remindEnabled = enabled ?? remindEnabled;
    this.remindTime = remindTime ?? this.remindTime;
    remindAdvanceDays = advanceDays ?? remindAdvanceDays;
    this.dndStart = dndStart ?? this.dndStart;
    this.dndEnd = dndEnd ?? this.dndEnd;
    _changed();
  }

  void addFeedback(String text) {
    if (text.trim().isEmpty) return;
    feedback.insert(0, text.trim());
    _changed();
  }

  void setMood(String m) {
    mood = m;
    _changed();
  }

  // ----- 库存 -----

  void addInventory(String name, String unit, double qty, double dailyUse, {String link = ''}) {
    inventory.add(InventoryItem(
      id: _newId('i'),
      name: name,
      unit: unit,
      qty: qty,
      dailyUse: dailyUse,
      link: link,
    ));
    _changed();
  }

  void updateInventoryItem(String id, {String? name, String? unit, double? qty, double? dailyUse, String? link}) {
    final it = inventory.firstWhere((e) => e.id == id);
    if (name != null) it.name = name;
    if (unit != null) it.unit = unit;
    if (qty != null) it.qty = qty;
    if (dailyUse != null) it.dailyUse = dailyUse;
    if (link != null) it.link = link;
    _changed();
  }

  /// 记录消耗（S-03）：delta>0 为消耗量；数量不可为负；写入 consumableLogs。
  void consumeInventory(String id, double delta) {
    final it = inventory.firstWhere((e) => e.id == id);
    if (delta <= 0 || it.qty - delta < 0) return;
    it.qty -= delta;
    consumableLogs.insert(0, ConsumableLog(id: _newId('c'), itemId: id, qty: delta, date: DateTime.now()));
    _changed();
  }

  void restock(String id, double add) {
    final it = inventory.firstWhere((e) => e.id == id);
    it.qty += add;
    _changed();
  }

  void removeInventoryItem(String id) {
    inventory.removeWhere((e) => e.id == id);
    consumableLogs.removeWhere((e) => e.itemId == id);
    _changed();
  }

  /// 最近 14 天实际日均消耗（S-01③ 中间优先级）
  double? dailyUse14(String itemId) {
    final from = DateTime.now().subtract(const Duration(days: 14));
    var sum = 0.0;
    var n = 0;
    for (final l in consumableLogs.where((e) => e.itemId == itemId && !e.date.isBefore(from))) {
      sum += l.qty;
      n++;
    }
    if (n == 0) return null;
    return sum / 14;
  }

  /// 品类默认日均消耗（S-01③ 第三优先级）：名称包含关键字即命中；MVP 默认值取自种子口径。
  static const Map<String, double> categoryDailyDefaults = {
    '猫粮': 60,
    '狗粮': 100,
    '猫砂': 0.6,
    '罐头': 2,
    '零食': 1,
  };

  double? categoryDailyDefault(String name) {
    for (final e in categoryDailyDefaults.entries) {
      if (name.contains(e.key)) return e.value;
    }
    return null;
  }

  /// 预测可用天数（S-01②③④）：日均=手动 > 14 日均 > 品类默认；全无 → null（展示「暂无预测」）。
  int? predictedDays(InventoryItem it) {
    var use = it.dailyUse;
    if (use <= 0) use = dailyUse14(it.id) ?? 0;
    if (use <= 0) use = categoryDailyDefault(it.name) ?? 0;
    if (use <= 0) return null;
    return (it.qty / use).ceil();
  }

  // ----- 账号 -----

  void login(String p) {
    loggedIn = true;
    phone = p;
    _changed();
  }

  void logout() {
    loggedIn = false;
    _changed();
  }

  /// M-07①② 数据导出：全量业务数据 JSON
  String exportAllJson() => jsonEncode({
        'exported_at': DateTime.now().toIso8601String(),
        'profile': {'phone': phone, 'nickname': nickname, 'city': city},
        'pets': pets.map((e) => e.toJson()).toList(),
        'todos': todos.map((e) => e.toJson()).toList(),
        'records': records.map((e) => e.toJson()).toList(),
        'bills': bills.map((e) => e.toJson()).toList(),
        'inventory': inventory.map((e) => e.toJson()).toList(),
        'consumable_logs': consumableLogs.map((e) => e.toJson()).toList(),
      });

  /// M-07④ 账号注销：清空本地数据并回到未登录态
  void resetAccount() {
    pets = [];
    todos = [];
    records = [];
    bills = [];
    inventory = [];
    consumableLogs = [];
    feedback = [];
    loggedIn = false;
    phone = '';
    _changed();
  }

  /// 导出为同步载荷（v0.2 接口用）
  Map<String, dynamic> toSyncPayload() => {
        'pets': pets.map((e) => e.toJson()).toList(),
        'todos': todos.map((e) => e.toJson()).toList(),
        'records': records.map((e) => e.toJson()).toList(),
        'bills': bills.map((e) => e.toJson()).toList(),
        'inventory': inventory.map((e) => e.toJson()).toList(),
      };

  static String money(double v, {bool decimals = true}) {
    final s = decimals ? v.toStringAsFixed(2) : v.toStringAsFixed(0);
    final parts = s.split('.');
    final String part = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < part.length; i++) {
      if (i > 0 && (part.length - i) % 3 == 0) buf.write(',');
      buf.write(part[i]);
    }
    return decimals ? '$buf.${parts[1]}' : '$buf';
  }

  static String two(int v) => _two(v);
}
