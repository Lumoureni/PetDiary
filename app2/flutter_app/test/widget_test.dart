import 'package:flutter_test/flutter_test.dart';
import 'package:zhuayin_diary/specs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('14 屏设计规格均可加载', () async {
    final specs = await Specs.load();
    for (final key in [
      'home', 'record', 'ledger', 'mine',
      'login-code', 'login-pwd',
      'star', 'star-detail', 'star-lit', 'star-msg',
      'splash-1', 'splash-2', 'splash-3', 'splash-4',
    ]) {
      expect(specs.has(key), isTrue, reason: '缺少 $key');
    }
  });
}
