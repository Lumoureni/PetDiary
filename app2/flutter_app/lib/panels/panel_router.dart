import 'package:flutter/material.dart';
import '../panels.dart';
import '../store.dart';

/// 面板打开器：各域面板文件提供的 show* 函数（自管 ZySheet 底部面板或 ZyDialog 居中弹层）
typedef PanelOpener = Future<void> Function(BuildContext context, Store store);

/// 派生面板注册表（M8）：面板 ID（P-01~P-22）→ 打开器。
/// 各域面板文件在 register*Panels() 中注册；入口统一走 [open]，未注册 id 用 Toast 兜底（V-2）。
class PanelRouter {
  static final Map<String, PanelOpener> _registry = {};

  static void register(Map<String, PanelOpener> panels) => _registry.addAll(panels);

  static bool isRegistered(String id) => _registry.containsKey(id);

  static Iterable<String> get registeredIds => _registry.keys;

  static Future<void> open(BuildContext context, Store store, String id) async {
    final fn = _registry[id];
    if (fn == null) {
      zyToast(context, '该功能暂未开放');
      return;
    }
    await fn(context, store);
  }
}
