import 'dart:convert';
import 'package:flutter/services.dart';

/// 设计稿规格加载器：assets/spec/*.json（由 Puppeteer 从设计稿导出 HTML 的真实排版提取）
class Specs {
  final Map<String, Map<String, dynamic>> _m;
  Specs(this._m);

  Map<String, dynamic> operator [](String key) {
    final s = _m[key];
    if (s == null) throw StateError('缺少设计稿规格：$key');
    return s;
  }

  bool has(String key) => _m.containsKey(key);

  static Future<Specs> load() async {
    final list = jsonDecode(await rootBundle.loadString('assets/manifest.json')) as List;
    final m = <String, Map<String, dynamic>>{};
    for (final e in list) {
      final key = (e as Map)['key'] as String;
      final raw = await rootBundle.loadString('assets/spec/$key.json');
      m[key] = jsonDecode(raw) as Map<String, dynamic>;
    }
    return Specs(m);
  }
}
