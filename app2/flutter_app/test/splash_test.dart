import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhuayin_diary/screens.dart';

Widget wrap(Widget child, {bool disableAnimations = false}) => MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: MaterialApp(home: child),
    );

void main() {
  testWidgets('启动动画：1.9s 播完回调 onDone', (tester) async {
    var done = false;
    await tester.pumpWidget(wrap(SplashScreen(onDone: () => done = true)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(done, isFalse, reason: '500ms 时未播完');
    await tester.pump(const Duration(milliseconds: 600));
    expect(done, isFalse, reason: '1100ms 时未播完');
    await tester.pump(const Duration(milliseconds: 1500));
    expect(done, isTrue, reason: '累计 2600ms 内应完成');
  });

  testWidgets('启动动画：点击任意位置跳过', (tester) async {
    var done = false;
    await tester.pumpWidget(wrap(SplashScreen(onDone: () => done = true)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tapAt(const Offset(200, 400));
    await tester.pump(const Duration(milliseconds: 50));
    expect(done, isTrue, reason: '点击后应立即跳过进入首页');
  });

  testWidgets('启动动画：animate=false 直接静态进入', (tester) async {
    var done = false;
    await tester.pumpWidget(wrap(SplashScreen(animate: false, onDone: () => done = true)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(done, isTrue);
  });

  testWidgets('启动动画：减弱动态效果时静态徽标页', (tester) async {
    var done = false;
    await tester.pumpWidget(wrap(
      SplashScreen(onDone: () => done = true),
      disableAnimations: true,
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(done, isTrue, reason: '减弱动效时短暂停留后直接进入');
  });
}
