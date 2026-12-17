import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'panels.dart';
import 'screens.dart';
import 'specs.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  });
  final specs = await Specs.load();
  final store = Store();
  await store.load();
  runApp(ZyApp(specs: specs, store: store));
}

class ZyApp extends StatelessWidget {
  final Specs specs;
  final Store store;
  const ZyApp({super.key, required this.specs, required this.store});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '爪印日记',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: Zy.font,
        colorScheme: ColorScheme.fromSeed(seedColor: Zy.brand),
        scaffoldBackgroundColor: Zy.page,
      ),
      home: Root(specs: specs, store: store),
    );
  }
}

/// 390×844 设计画布 → 真机等比缩放。
/// 优先「铺满」（宽度裁切不超过 10 设计像素），屏幕更高时底部用页面底色补齐。
class DesignFrame extends StatelessWidget {
  final Widget child;
  final Color fill;
  const DesignFrame({super.key, required this.child, this.fill = Zy.page});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      final s = math.min(math.max(w / 390.0, h / 844.0), w / 370.0);
      return Container(
        color: fill,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 390 * s,
          height: 844 * s,
          child: FittedBox(
            fit: BoxFit.contain,
            clipBehavior: Clip.none,
            child: SizedBox(width: 390, height: 844, child: child),
          ),
        ),
      );
    });
  }
}

class Root extends StatefulWidget {
  final Specs specs;
  final Store store;
  const Root({super.key, required this.specs, required this.store});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  int _stage = 0; // 0 启动 / 1 登录 / 2 主界面

  @override
  Widget build(BuildContext context) {
    Widget body;
    Color fill;
    switch (_stage) {
      case 0:
        fill = const Color(0xFFFFFBF5);
        body = SplashScreen(
          specs: widget.specs,
          onDone: () => setState(() => _stage = widget.store.loggedIn ? 2 : 1),
        );
        break;
      case 1:
        fill = const Color(0xFFFEF9F2);
        body = LoginScreen(
          specs: widget.specs,
          store: widget.store,
          onLogin: () => setState(() => _stage = 2),
        );
        break;
      default:
        fill = const Color(0xFFFDF7F0);
        body = MainShell(
          specs: widget.specs,
          store: widget.store,
          onLogout: () => setState(() => _stage = 1),
        );
    }
    return Scaffold(
      backgroundColor: fill,
      body: DesignFrame(fill: fill, child: body),
    );
  }
}
