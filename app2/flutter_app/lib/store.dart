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
  Pet({required this.id, required this.name, required this.breed, required this.age, required this.weight});
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'breed': breed, 'age': age, 'weight': weight};
  factory Pet.fromJson(Map<String, dynamic> j) =>
      Pet(id: j['id'], name: j['name'], breed: j['breed'], age: j['age'], weight: j['weight']);
}

class Todo {
  String id, title, petName, time;
  bool done;
  bool overdue;
  Todo({
    required this.id,
    required this.title,
    required this.petName,
    required this.time,
    this.done = false,
    this.overdue = false,
  });
  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'petName': petName, 'time': time, 'done': done, 'overdue': overdue};
  factory Todo.fromJson(Map<String, dynamic> j) => Todo(
        id: j['id'],
        title: j['title'],
        petName: j['petName'],
        time: j['time'],
        done: j['done'] ?? false,
        overdue: j['overdue'] ?? false,
      );
}

class RecordItem {
  String id, category, title, detail;
  DateTime date;
  RecordItem({
    required this.id,
    required this.category,
    required this.title,
    required this.detail,
    required this.date,
  });
  Map<String, dynamic> toJson() =>
      {'id': id, 'category': category, 'title': title, 'detail': detail, 'date': date.toIso8601String()};
  factory RecordItem.fromJson(Map<String, dynamic> j) => RecordItem(
        id: j['id'],
        category: j['category'],
        title: j['title'],
        detail: j['detail'],
        date: DateTime.parse(j['date']),
      );
}

class Bill {
  String id, title, category;
  double amount;
  DateTime date;
  Bill({required this.id, required this.title, required this.category, required this.amount, required this.date});
  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'category': category, 'amount': amount, 'date': date.toIso8601String()};
  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
        id: j['id'],
        title: j['title'],
        category: j['category'],
        amount: (j['amount'] as num).toDouble(),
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

  /// 上月支出，用于「较上月增加 x%」
  double lastMonthTotal = 1189.00;

  /// 本周散步目标（设计稿 12 次）
  int walkGoal = 12;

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
      Bill(id: 'b1', title: '进口猫粮 2kg', category: '粮食', amount: 268.00, date: _day(3)),
      Bill(id: 'b2', title: '年度体检套餐', category: '医疗', amount: 386.00, date: _day(6)),
      Bill(id: 'b3', title: '豆腐猫砂 6L', category: '用品', amount: 89.00, date: _day(9)),
      Bill(id: 'b4', title: '冻干零食礼盒', category: '粮食', amount: 158.00, date: _day(11)),
      Bill(id: 'b5', title: '主食罐头 12 罐', category: '粮食', amount: 294.10, date: _day(17)),
      Bill(id: 'b6', title: '猫抓板', category: '用品', amount: 91.40, date: _day(21)),
      // 历史账单：合计 ¥7,333.50，累计支出 ¥8,620.00
      Bill(id: 'b7', title: '智能猫砂盆', category: '用品', amount: 1299.00, date: _day(55)),
      Bill(id: 'b8', title: '年度疫苗', category: '医疗', amount: 680.00, date: _day(80)),
      Bill(id: 'b9', title: '进口猫粮 2kg ×3', category: '粮食', amount: 804.00, date: _day(121)),
      Bill(id: 'b10', title: '宠物保险', category: '医疗', amount: 1560.00, date: _day(161)),
      Bill(id: 'b11', title: '猫爬架', category: '用品', amount: 899.50, date: _day(180)),
      Bill(id: 'b12', title: '冻干零食礼盒', category: '粮食', amount: 316.00, date: _day(215)),
      Bill(id: 'b13', title: '体检复查', category: '医疗', amount: 420.00, date: _day(251)),
      Bill(id: 'b14', title: '豆腐猫砂 6L ×2', category: '用品', amount: 178.00, date: _day(273)),
      Bill(id: 'b15', title: '主食罐头 12 罐', category: '粮食', amount: 660.00, date: _day(298)),
      Bill(id: 'b16', title: '疫苗加强', category: '医疗', amount: 517.00, date: _day(334)),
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

  /// 本月支出：近 30 天账单合计
  double get monthTotal {
    final from = _day(29);
    return bills.where((b) => !b.date.isBefore(from)).fold(0.0, (s, b) => s + b.amount);
  }

  double get totalSpend => bills.fold(0.0, (s, b) => s + b.amount);

  Map<String, double> get monthCategoryTotals {
    final from = _day(29);
    final m = <String, double>{};
    for (final b in bills.where((b) => !b.date.isBefore(from))) {
      m[b.category] = (m[b.category] ?? 0) + b.amount;
    }
    return m;
  }

  double get monthGrowth {
    if (lastMonthTotal <= 0) return 0;
    return (monthTotal - lastMonthTotal) / lastMonthTotal * 100;
  }

  InventoryItem? get lowestStock {
    if (inventory.isEmpty) return null;
    final list = inventory.where((e) => e.daysLeft >= 0).toList();
    if (list.isEmpty) return null;
    list.sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
    return list.first;
  }

  String get inventoryHint {
    final it = lowestStock;
    if (it == null) return '还没有库存记录，点右侧添加';
    if (it.daysLeft <= 0) return '${it.name}已经用完了，快去补货';
    return '按当前食量，${it.name}还能吃 ${it.daysLeft} 天';
  }

  String greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return '早上好，爪印日记';
    if (h < 14) return '中午好，爪印日记';
    if (h < 18) return '下午好，爪印日记';
    return '晚上好，爪印日记';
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
        'pets': pets.map((e) => e.toJson()).toList(),
        'todos': todos.map((e) => e.toJson()).toList(),
        'records': records.map((e) => e.toJson()).toList(),
        'bills': bills.map((e) => e.toJson()).toList(),
        'inventory': inventory.map((e) => e.toJson()).toList(),
      }),
    );
  }

  // ---------- 变更 ----------

  void _changed() {
    save();
    notifyListeners();
  }

  void toggleTodo(String id) {
    final t = todos.firstWhere((e) => e.id == id);
    t.done = !t.done;
    if (t.done) t.overdue = false;
    _changed();
  }

  void addTodo(String title, String time) {
    todos.insert(
      0,
      Todo(
        id: 't${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        petName: pets.isNotEmpty ? pets.first.name : '元宝',
        time: time,
      ),
    );
    _changed();
  }

  void removeTodo(String id) {
    todos.removeWhere((e) => e.id == id);
    _changed();
  }

  void addRecord(String category, String title, String detail) {
    final now = DateTime.now();
    records.insert(
      0,
      RecordItem(
        id: 'r${now.millisecondsSinceEpoch}',
        category: category,
        title: title,
        detail: detail.isEmpty ? '${monthDay(now)} · 手机记录' : detail,
        date: DateTime(now.year, now.month, now.day),
      ),
    );
    _changed();
  }

  void addBill(String title, String category, double amount) {
    final now = DateTime.now();
    bills.insert(
      0,
      Bill(
        id: 'b${now.millisecondsSinceEpoch}',
        title: title,
        category: category,
        amount: amount,
        date: DateTime(now.year, now.month, now.day),
      ),
    );
    _changed();
  }

  void addPet(String name, String breed, String age, String weight) {
    pets.add(Pet(
      id: 'p${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      breed: breed,
      age: age,
      weight: weight,
    ));
    _changed();
  }

  void addInventory(String name, String unit, double qty, double dailyUse) {
    inventory.add(InventoryItem(
      id: 'i${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      unit: unit,
      qty: qty,
      dailyUse: dailyUse,
    ));
    _changed();
  }

  void restock(String id, double add) {
    final it = inventory.firstWhere((e) => e.id == id);
    it.qty += add;
    _changed();
  }

  void setProfile(String nick, String cityName) {
    nickname = nick;
    city = cityName;
    _changed();
  }

  void setMood(String m) {
    mood = m;
    _changed();
  }

  void login(String p) {
    loggedIn = true;
    phone = p;
    _changed();
  }

  void logout() {
    loggedIn = false;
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
