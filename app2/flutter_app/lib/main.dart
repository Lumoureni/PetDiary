import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  // 仅首次安装播放启动动画（原型 proto-16 通用规则）
  final prefs = await SharedPreferences.getInstance();
  final firstLaunch = prefs.getBool('splash_played') != true;
  if (firstLaunch) await prefs.setBool('splash_played', true);
  runApp(ZyApp(specs: specs, store: store, animateSplash: firstLaunch));
}

class ZyApp extends StatelessWidget {
  final Specs specs;
  final Store store;
  final bool animateSplash;
  const ZyApp({super.key, required this.specs, required this.store, this.animateSplash = true});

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
      home: Root(specs: specs, store: store, animateSplash: animateSplash),
    );
  }
}

class Root extends StatefulWidget {
  final Specs specs;
  final Store store;
  final bool animateSplash;
  const Root({super.key, required this.specs, required this.store, this.animateSplash = true});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  /// 启动动画是否完成；登录/主界面由 store.loggedIn 派生（注销/退出自动回登录页）
  bool _splashDone = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        Widget body;
        Color fill;
        final stage = !_splashDone ? 0 : (widget.store.loggedIn ? 2 : 1);
        switch (stage) {
          case 0:
            fill = const Color(0xFFFFFBF5);
            body = SplashScreen(
              specs: widget.specs,
              animate: widget.animateSplash,
              onDone: () => setState(() => _splashDone = true),
            );
            break;
          case 1:
            fill = const Color(0xFFFEF9F2);
            body = LoginScreen(
              specs: widget.specs,
              store: widget.store,
              onLogin: () => setState(() {}),
            );
            break;
          default:
            fill = const Color(0xFFFDF7F0);
            body = MainShell(
              specs: widget.specs,
              store: widget.store,
              onLogout: () => widget.store.logout(),
            );
        }
        return Scaffold(
          backgroundColor: fill,
          body: DesignFrame(fill: fill, child: body),
        );
      },
    );
  }
}
