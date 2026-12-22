import 'package:repair_shared/repair_shared.dart';

/// 使用宿主注入的连接，只接受维修平台 3.8 返回的两种环境。
Future<String> serviceMode(WorkbenchStore store) async {
  final data = object(await store.request('/healthz'));
  final mode = data['mode'];
  if (data['status'] != 'ok' ||
      data['version'] != '3.8' ||
      (mode != 'production' && mode != 'synthetic_demo')) {
    throw StateError('服务未就绪或版本不匹配');
  }
  return mode as String;
}
