import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:repair_shared/repair_shared.dart';
import 'package:repair_shared/src/demo.dart';
import 'package:repair_shared/src/localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

const firstTrace = 'c21f6188-1e9d-411a-b30a-dfbafebb347c';
const secondTrace = '182e0588-77be-489d-97aa-2fae33264172';
const configured = {
  'allowed': true,
  'views': [
    {
      'id': 'field',
      'name': '维修订单',
      'services': ['orders', 'inventory'],
    },
    {
      'id': 'login',
      'name': '账号登录',
      'services': ['identity'],
    },
  ],
};
const start = '2026-01-01T00:00:00.123456789Z';
const end = '2026-01-01T00:15:00.123456789Z';

http.Response reply(Object? value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Json result({
  String service = 'orders',
  int status = 404,
  int before = 0,
  bool empty = false,
}) => {
  'from': start,
  'to': end,
  'oldestAt': start,
  'limited': true,
  'total': empty ? 0 : 2,
  'buckets': [...List.filled(11, 0), empty ? 0 : 2],
  'nextBefore': !empty && before == 0 ? 17 : 0,
  'items': [
    if (!empty)
      {
        'at': '2026-01-01T00:14:55Z',
        'service': service,
        'level': status >= 500 ? 'error' : 'warn',
        'status': status,
        'code': 'HTTP_$status',
        'traceId': before == 0 ? firstTrace : secondTrace,
        'durationMs': 45,
        'rawBody': 'private payload',
      },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final contract = WorkbenchContract(
    object(jsonDecode(File('assets/admin-ui.json').readAsStringSync())),
  );
  final labels = contract.data['supportLogs']['labels'];
  late List<String> calls;
  late List<Json> queries;
  late Future<http.Response> Function(Json) query;
  late http.Response permissions;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    WorkbenchTranslations.instance.locale = 'zh-Hans';
    calls = [];
    queries = [];
    permissions = reply(configured);
    query = (body) async => reply(result(before: body['before']));
  });

  WorkbenchStore create({bool admin = true, String role = 'support'}) {
    final demo = DemoLedger(contract);
    final actor = role == 'support'
        ? {
            ...demo.identity('admin'),
            'id': 'tech',
            'name': '支持人员',
            'role': 'support',
          }
        : demo.identity(role);
    return WorkbenchStore(
      contract,
      adminAuthentication: admin,
      endpoint: 'http://example.test',
      client: MockClient((request) async {
        final path = request.url.path.replaceFirst('/api/v38', '');
        final method = request.method;
        calls.add('$method $path');
        if (path == '/healthz') return reply({'mode': 'production'});
        if (path == '/login')
          return reply({'actor': actor, 'token': 'test-session'});
        expectSync(request.headers['authorization'], 'Bearer test-session');
        if (path == '/bootstrap')
          return reply({
            ...demo.snapshot(actor),
            'orderPage': {'page': 1, 'total': 3, 'totalPages': 1},
          });
        if (path == '/support/logs/access') return permissions;
        if (path == '/support/logs/query') {
          final body = object(jsonDecode(request.body));
          queries.add(body);
          return query(body);
        }
        if (path == '/support/logs/ops') {
          final body = object(jsonDecode(request.body));
          if (body['action'] == 'analyze')
            return reply({'source': 'rules', 'text': 'ignored'});
          return reply({
            'tickets': [],
            'alerts': [],
            'monitor': [
              {'service': 'orders', 'count': 1, 'threshold': 0},
            ],
          });
        }
        if (path == '/logout') return reply({});
        return reply({}, 403);
      }),
    );
  }

  Future<WorkbenchStore> open(
    WidgetTester tester, {
    String role = 'support',
    double width = 1250,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, width < 600 ? 844 : 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = create(role: role);
    await store.login('reader', 'secret');
    await tester.pumpWidget(WorkbenchApp(store: store, admin: true));
    await tester.pumpAndSettle();
    return store;
  }

  Future<void> tap(
    WidgetTester tester,
    String title, {
    bool last = false,
  }) async {
    final finder = last ? find.text(title).last : find.text(title).first;
    if (find.text(title).evaluate().isEmpty) {
      final backwards = const {
        '近 1 小时',
        '刷新',
        '清空',
        '退出',
        '查询',
      }.contains(title);
      await tester.scrollUntilVisible(
        find.text(title),
        backwards ? -180 : 180,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  test('客服不取业务数据，显式阻断业务请求与伪装写入，消费端拒绝客服身份', () async {
    final store = create();
    await store.login('reader', 'secret');
    expect(store.password, isEmpty);
    expect(store.synthetic, isFalse);
    expect(store.canReadSupportLogs, isTrue);
    await store.reload();
    for (final work in [
      () => store.request('/orders'),
      () => store.request('/bootstrap'),
      () => store.request('/support/logs/query'),
      () => store.request('/support/logs/access', method: 'POST'),
      () => store.request('/admin/support/readers'),
      () => store.create({}),
    ]) {
      await expectLater(work(), throwsA(isA<ApiFailure>()));
    }
    expect(calls, ['GET /healthz', 'POST /login']);
    await store.logout();
    expect(calls.last, 'POST /logout');
    expect(store.canReadSupportLogs, isFalse);
    final mobile = create(admin: false);
    await expectLater(
      mobile.login('reader', 'secret'),
      throwsA(isA<ApiFailure>()),
    );
    expect(mobile.actor, isNull);
    expect(mobile.token, isEmpty);
    for (final s in [
      create(role: 'dispatcher'),
      create(role: 'admin', admin: false),
    ]) {
      await s.login('business', 'secret');
      expect(s.canReadSupportLogs, isFalse);
      await expectLater(
        s.request('/support/logs/access'),
        throwsA(isA<ApiFailure>()),
      );
    }
    expect(calls, isNot(contains('GET /support/logs/access')));
  });

  test('独立合成演示不提供客服日志，即使演示角色是管理员', () async {
    final demo = WorkbenchStore(
      contract,
      endpoint: 'http://example.test',
      adminAuthentication: true,
      client: MockClient((request) async {
        calls.add(request.url.path);
        return request.url.path.endsWith('/healthz')
            ? reply({'mode': 'synthetic_demo'})
            : reply({}, 503);
      }),
    );
    await demo.openAdmin();
    expect(demo.actor?['role'], 'admin');
    expect(demo.synthetic, isTrue);
    expect(demo.canReadSupportLogs, isFalse);
    await expectLater(
      demo.request('/support/logs/access'),
      throwsA(isA<ApiFailure>()),
    );
    expect(calls, ['/api/v38/healthz', '/api/v38/login']);
  });

  test('管理端仅接受格式合规的业务失败排查码', () async {
    for (final trace in [firstTrace, 'private payload']) {
      final store = WorkbenchStore(
        contract,
        adminAuthentication: true,
        endpoint: 'http://example.test',
        client: MockClient(
          (_) async =>
              http.Response('{}', 404, headers: {'X-Repair-Trace-ID': trace}),
        ),
      );
      await expectLater(
        store.request('/orders/unknown'),
        throwsA(
          isA<ApiFailure>().having(
            (failure) => failure.traceId,
            'traceId',
            trace == firstTrace ? firstTrace : null,
          ),
        ),
      );
    }
  });

  testWidgets('日志查询主动查询，字段白名单、12 段统计、建议和服务端时间游标', (tester) async {
    final store = await open(tester);
    expect(calls, ['GET /healthz', 'POST /login', 'GET /support/logs/access']);
    expect(find.textContaining('日志查询'), findsOneWidget);
    for (final title in ['新建工单', '概览', '账号管理', '工单', '库存借还', '设置', '导出授权数据']) {
      expect(find.text(title), findsNothing);
    }
    const terms = '404';
    await tester.enterText(find.byType(TextField), terms);
    await tap(tester, '查询');
    expect(queries.single, {
      'minutes': 15,
      'viewId': 'field',
      'query': terms,
      'before': 0,
    });
    expect(find.text('查询结果  ·  2'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(11));
    expect(find.textContaining('部分时段'), findsOneWidget);
    await tap(tester, 'HTTP 404');
    expect(find.text(firstTrace), findsOneWidget);
    expect(find.text(labels['zh-CN']['clientHint']), findsOneWidget);
    expect(find.textContaining('private payload'), findsNothing);
    await tap(tester, '加载更多');
    expect(queries.last, {
      'minutes': 15,
      'viewId': 'field',
      'query': terms,
      'before': 17,
      'from': start,
      'to': end,
    });
    expect(find.text('HTTP 404'), findsNWidgets(2));
    await tap(tester, '刷新');
    expect(queries.last, queries.first);
    expect(find.text('HTTP 404'), findsOneWidget);
    await tap(tester, '清空');
    expect(find.text('HTTP 404'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    await tap(tester, '退出');
    expect(store.actor, isNull);
    expect(find.text('登录工作台'), findsOneWidget);
  });

  testWidgets('窄屏切换公司视图、预设与自定义时间，检验十语和明暗主题', (tester) async {
    final store = await open(tester, width: 390);
    query = (body) async => reply(result(service: 'identity', status: 403));
    await tap(tester, '维修订单');
    await tap(tester, '账号登录', last: true);
    await tap(tester, '近 15 分钟');
    await tap(tester, '近 1 小时', last: true);
    await tap(tester, '查询');
    expect(queries.single, {
      'viewId': 'login',
      'minutes': 60,
      'query': '',
      'before': 0,
    });
    await tap(tester, 'HTTP 403');
    expect(find.text(labels['zh-CN']['authHint']), findsOneWidget);
    await tap(tester, '近 1 小时');
    await tap(tester, '自定义', last: true);
    expect(find.textContaining('开始时间'), findsOneWidget);
    await tap(tester, '查询');
    final custom = queries.last;
    expect(custom['minutes'], 0);
    expect(
      DateTime.parse(custom['to'])
          .difference(DateTime.parse(custom['from']))
          .inSeconds,
      inInclusiveRange(3600, 3659),
    );
    const searchTitles = {
      'zh-CN': '日志查询',
      'zh-TW': '日誌查詢',
      'en': 'Log search',
      'ja': 'ログ検索',
      'fr': 'Recherche de journaux',
      'es': 'Búsqueda de registros',
      'de': 'Protokollsuche',
      'ru': 'Поиск по журналам',
      'ko': '로그 검색',
      'bo': 'ཐོ་དེབ་འཚོལ་ཞིབ།',
    };
    for (final language in WorkbenchTranslations.languages.keys) {
      await WorkbenchTranslations.instance.select(language);
      await tester.pumpAndSettle();
      final key = switch (language) {
        'zh-Hans' => 'zh-CN',
        'zh-Hant' => 'zh-TW',
        _ => language,
      };
      expect(find.text(labels[key]['run']), findsOneWidget);
      expect(find.textContaining(searchTitles[key]!), findsOneWidget);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('HTTP 403'),
        200,
        scrollable: list,
      );
      expect(find.textContaining(labels[key]['results']), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining(searchTitles[key]!),
        -200,
        scrollable: list,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await WorkbenchTranslations.instance.select('zh-Hans');
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.brightness_6_outlined));
    await tester.pumpAndSettle();
    await tap(tester, '黑夜');
    expect(store.themeName, 'dark');
    expect(queries.length, 2);
  });

  testWidgets('管理员保留业务导航，未配置或拒绝均不查询，授权后可重试', (tester) async {
    permissions = reply({'allowed': true, 'views': []});
    await open(tester, role: 'admin');
    expect(calls.last, 'GET /bootstrap');
    expect(find.text('新建工单'), findsOneWidget);
    await tap(tester, '内部日志平台');
    expect(find.text(labels['zh-CN']['unconfigured']), findsOneWidget);
    permissions = reply({'allowed': false, 'views': []});
    await tap(tester, '重试');
    expect(find.text(labels['zh-CN']['denied']), findsOneWidget);
    permissions = reply(configured);
    await tap(tester, '重试');
    expect(find.text(labels['zh-CN']['idle']), findsOneWidget);
    expect(queries, isEmpty);
    await tap(tester, '概览');
    expect(find.text('新建工单'), findsOneWidget);
  });

  testWidgets('快捷场景、收藏、查看诊断工单、手动分析及反筛不需要组合语句', (tester) async {
    await open(tester);
    await tap(tester, '工单异常');
    expect(queries.last['service'], 'orders');
    expect(queries.last['query'], '');
    await tap(tester, '收藏查询');
    await tap(tester, '工单与告警');
    expect(find.text('诊断工单'), findsOneWidget);
    expect(find.text('保存'), findsNothing);
    await tap(tester, '工单与告警');
    await tap(tester, 'HTTP 404');
    await tap(tester, 'AI 辅助分析');
    expect(find.textContaining('本地规则建议'), findsOneWidget);
    await tap(tester, '状态码');
    expect(queries.last['status'], 404);
    await tap(tester, '我的查询 · 最近查询');
    expect(find.text('仅本页保留'), findsOneWidget);
    expect(find.textContaining('维修订单 · 近 15 分钟 · 工单异常'), findsWidgets);
  });

  testWidgets('空结果、无效条件、限频、越权数据、权限撤回和过期会话均不回显敏感响应', (tester) async {
    final store = await open(tester);
    await tap(tester, '查询');
    expect(find.text('HTTP 404'), findsOneWidget);
    for (final item in <String, http.Response>{
      'invalid': reply({'message': 'private payload'}, 400),
      'empty': reply(result(empty: true)),
      'busy': reply({'message': 'private payload'}, 429),
      'failed': reply(result(service: 'identity')),
      'denied': reply({'message': 'private payload'}, 403),
    }.entries) {
      query = (_) async => item.value;
      await tap(tester, '查询');
      expect(find.text(labels['zh-CN'][item.key]), findsOneWidget);
      expect(find.textContaining('private payload'), findsNothing);
      expect(find.text('HTTP 404'), findsNothing);
    }
    expect(find.byType(TextField), findsNothing);
    await tap(tester, '重试');
    query = (_) async => reply({}, 401);
    await tap(tester, '查询');
    expect(store.actor, isNull);
    expect(find.text('登录工作台'), findsOneWidget);
  });

  testWidgets('条件变化丢弃迟到结果，转入后台清空并恢复后复核授权', (tester) async {
    final pending = Completer<http.Response>();
    query = (_) => pending.future;
    await open(tester);
    await tester.tap(find.text('查询'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '503');
    pending.complete(reply(result()));
    await tester.pumpAndSettle();
    expect(find.text('HTTP 404'), findsNothing);
    query = (_) async => reply(result(status: 503));
    await tap(tester, '查询');
    await tap(tester, 'HTTP 503');
    expect(find.text(labels['zh-CN']['serverHint']), findsOneWidget);
    final editor = tester.widget<TextField>(find.byType(TextField)).controller!;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(editor.text, isEmpty);
    permissions = reply({'allowed': false, 'views': []});
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(labels['zh-CN']['denied']), findsOneWidget);
    expect(calls.where((p) => p.endsWith('/access')).length, 2);
    expect(find.text('HTTP 503'), findsNothing);
  });
}
