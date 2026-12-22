import 'package:repair_shared/repair_shared.dart';

/// 创建后台独立会话。只检查服务模式，不执行自动登录。
Future<bool> allowAdminDemo(Uri origin) async {
  final contract = await WorkbenchContract.load();
  final store = WorkbenchStore(
    contract,
    endpoint: origin.origin,
    adminAuthentication: true,
  );
  try {
    await store.checkEnvironment();
    return store.demoAllowed;
  } finally {
    store.dispose();
  }
}
