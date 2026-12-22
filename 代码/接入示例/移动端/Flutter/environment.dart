import 'package:repair_shared/repair_shared.dart';

/// 由共享组件检查演示模式，断网时保持登录门禁。
Future<bool> allowDemo(WorkbenchStore store) async {
  await store.checkEnvironment();
  return store.demoAllowed;
}
