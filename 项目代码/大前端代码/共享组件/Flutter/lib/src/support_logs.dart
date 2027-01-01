import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'contract.dart';
import 'form.dart';
import 'localization.dart';
import 'store.dart';

String logLabel(BuildContext context, WorkbenchContract contract, String key) {
  final language = switch (WorkbenchLocaleScope.of(context).locale) {
    'zh-Hans' => 'zh-CN',
    'zh-Hant' => 'zh-TW',
    final locale => locale,
  };
  return contract.data['supportLogs']['labels'][language][key] as String;
}

class SupportLogs extends StatefulWidget {
  const SupportLogs({
    super.key,
    required this.store,
    required this.mode,
    required this.onTheme,
  });

  final WorkbenchStore store;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onTheme;

  @override
  State<SupportLogs> createState() => _SupportLogsState();
}

class _SupportLogsState extends State<SupportLogs> with WidgetsBindingObserver {
  final search = TextEditingController();
  List<Json> views = [];
  int selected = 0, minutes = 15, revision = 0;
  DateTime? from, to;
  String? problem;
  bool loading = false, hidden = false;
  Json? page;
  List<Json> rows = [];

  final saved = <Json>[], history = <Json>[];
  final extra = <String, String>{};
  Timer? ticker;
  int interval = 0, editorKey = 0;
  bool showMemory = false, exactEnd = false;
  Json? operations;
  final analyses = <String, String>{};
  bool get admin => !widget.store.supportOnly;
  String get language => switch (WorkbenchLocaleScope.of(context).locale) {
    'zh-Hans' => 'zh-CN',
    'zh-Hant' => 'zh-TW',
    final locale => locale,
  };

  void stop() {
    ticker?.cancel();
    interval = 0;
  }

  void clearDraft() {
    search.clear();
    extra.clear();
    editorKey++;
  }

  void clearPrivate() {
    stop();
    saved.clear();
    history.clear();
    showMemory = false;
    operations = null;
    analyses.clear();
  }

  Json snapshot() => {
    'selected': selected,
    'minutes': minutes,
    'query': search.text.trim(),
    'from': from,
    'to': to,
    'exact': exactEnd,
    ...extra,
  };
  int indexOf(List<Json> list, Json draft) =>
      list.indexWhere((item) => mapEquals(item, draft));
  void remember(List<Json> list, Json draft) {
    final index = indexOf(list, draft);
    if (index >= 0) list.removeAt(index);
    list.insert(0, draft);
    if (list.length > 8) list.removeLast();
  }

  void restore(Json draft) {
    invalidate(() {
      clearDraft();
      selected = draft['selected'];
      minutes = draft['minutes'];
      from = draft['from'];
      to = draft['to'];
      exactEnd = draft['exact'];
      search.text = draft['query'];
      for (final key in [
        'scene',
        'service',
        'level',
        'client',
        'status',
        'version',
        'user',
      ]) {
        if (draft.containsKey(key)) extra[key] = draft[key];
      }
      showMemory = false;
    });
    query();
  }

  void drill(
    Map<String, String> values, {
    bool monitor = false,
    DateTime? around,
  }) {
    invalidate(() {
      clearDraft();
      extra.addAll(values);
      search.text = extra.remove('query') ?? '';
      if (monitor) minutes = 5;
      if (around != null) {
        final now = DateTime.now();
        final lower = now
            .subtract(const Duration(hours: 24))
            .add(const Duration(seconds: 1));
        minutes = 0;
        exactEnd = true;
        from = around.subtract(const Duration(minutes: 5));
        to = around.add(const Duration(minutes: 5));
        if (from!.isBefore(lower)) from = lower;
        if (to!.isAfter(now)) to = now;
      }
    });
    query();
  }

  void changeWindow(int direction) {
    final end = DateTime.parse(page!['to']).toLocal();
    final span = end.difference(DateTime.parse(page!['from']).toLocal());
    final next = end.add(span * direction);
    final now = DateTime.now();
    invalidate(() {
      minutes = 0;
      exactEnd = true;
      to = next.isAfter(now) ? now : next;
      from = to!.subtract(span);
    });
    query();
  }

  Future<void> operate(String action, [Json params = const {}]) async {
    if (loading || views.isEmpty) return;
    stop();
    final body = {
      'viewId': views[selected]['id'],
      'action': action,
      'language': language,
      ...params,
    };
    await load(
      () async => object(
        await widget.store.request(
          '/support/logs/ops',
          method: 'POST',
          body: body,
        ),
      ),
      (data) {
        if (action == 'analyze') {
          analyses[params['traceId']] = data['source'] == 'ai'
              ? data['text']
              : '';
          return;
        }
        for (final key in ['monitor', 'tickets', 'alerts']) {
          for (final row in records(data[key])) {
            if (!services.contains(row['service']))
              throw const FormatException();
          }
        }
        operations = data;
      },
    );
    if (mounted && problem == null && action != 'analyze' && action != 'list') {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(label('updated'))));
    }
  }

  String label(String key) => logLabel(context, widget.store.contract, key);
  List<String> get services => List<String>.from(views[selected]['services']);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    access();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clearPrivate();
    search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      hidden = true;
      invalidate(() {
        clearPrivate();
        views = [];
        reset();
      });
    } else if (state == AppLifecycleState.resumed && hidden) {
      hidden = false;
      access();
    }
  }

  void reset() {
    selected = 0;
    minutes = 15;
    from = to = null;
    clearDraft();
    exactEnd = false;
  }

  // 编辑、切视图、离开页面后，旧响应不得覆盖当前条件。
  void invalidate(VoidCallback change, {bool keepInterval = false}) =>
      setState(() {
        if (!keepInterval) stop();
        operations = null;
        analyses.clear();
        revision++;
        loading = false;
        problem = null;
        page = null;
        rows = [];
        change();
      });

  Future<void> load(
    Future<Json> Function() request,
    void Function(Json) apply,
  ) async {
    final id = ++revision;
    setState(() {
      loading = true;
      problem = null;
    });
    try {
      final value = await request();
      if (mounted && id == revision) apply(value);
    } catch (error) {
      if (!mounted || id != revision) return;
      problem = switch (error) {
        ApiFailure(status: 400) => 'invalid',
        ApiFailure(status: 401 || 403) => 'denied',
        ApiFailure(status: 429) => 'busy',
        _ => 'failed',
      };
      page = null;
      rows = [];
      stop();
      operations = null;
      if (problem == 'denied') {
        clearPrivate();
        views = [];
        reset();
      }
    } finally {
      if (mounted && id == revision) setState(() => loading = false);
    }
  }

  Future<void> access() => load(
    () async => object(await widget.store.request('/support/logs/access')),
    (data) {
      if (data['allowed'] != true) {
        problem = 'denied';
        return;
      }
      final configured = records(data['views']);
      for (final view in configured) {
        final list = List<String>.from(view['services']);
        if (text(view, 'name').trim().isEmpty ||
            !RegExp(r'^[a-z][a-z0-9_-]{0,31}$').hasMatch(text(view, 'id')) ||
            list.isEmpty ||
            !list.every(
              const {'orders', 'identity', 'inventory', 'purchases'}.contains,
            )) {
          throw const FormatException();
        }
      }
      views = configured;
      if (views.isEmpty) problem = 'unconfigured';
    },
  );

  Future<void> query({bool more = false}) async {
    if (loading || views.isEmpty) return;
    ticker?.cancel();
    if (!more) {
      invalidate(() {}, keepInterval: true);
    } else {
      stop();
    }
    final input = search.text.trim();
    final quick = [
      ...services,
      'login',
      'account',
      'server',
      'rate',
      'report',
    ].where((key) => label(key) == input).firstOrNull;
    if (extra['status'] != null &&
        !RegExp(r'^[45][0-9]{2}$').hasMatch(extra['status']!)) {
      stop();
      setState(() => problem = 'invalid');
      return;
    }
    DateTime? through;
    if (minutes == 0 && !more) {
      final now = DateTime.now();
      // 共用时间选择器精确到分钟，结束分钟包含在内，当前分钟以此刻为限。
      final end = exactEnd
          ? to!
          : to!
                .add(const Duration(minutes: 1))
                .subtract(const Duration(microseconds: 1));
      through = end.isAfter(now) ? now : end;
      if (to!.isAfter(now) ||
          through.difference(from!).inMilliseconds < 1 ||
          from!.isBefore(now.subtract(const Duration(hours: 24)))) {
        setState(() => problem = 'invalid');
        return;
      }
    }
    final body = {
      'viewId': views[selected]['id'],
      'minutes': minutes,
      ...extra,
      if (extra.containsKey('status')) 'status': int.parse(extra['status']!),
      if (quick != null) ...{
        if (services.contains(quick)) 'service': quick else 'scene': quick,
      },
      'query': quick == null ? input : '',
      'before': more ? page!['nextBefore'] : 0,
      // 保留服务端返回的纳秒精度，翻页不让相对时间窗向前滑动。
      if (more || minutes == 0) ...{
        'from': more ? page!['from'] : from!.toUtc().toIso8601String(),
        'to': more ? page!['to'] : through!.toUtc().toIso8601String(),
      },
    };
    await load(
      () async => object(
        await widget.store.request(
          '/support/logs/query',
          method: 'POST',
          body: body,
        ),
      ),
      (data) {
        final start = DateTime.parse(data['from']);
        final end = DateTime.parse(data['to']);
        final buckets = List<int>.from(data['buckets']);
        final items = records(data['items']);
        if (!start.isBefore(end) ||
            buckets.length != 12 ||
            buckets.any((count) => count < 0) ||
            buckets.reduce((a, b) => a + b) != data['total'] ||
            data['nextBefore'] is! int ||
            data['nextBefore'] < 0 ||
            data['limited'] is! bool) {
          throw const FormatException();
        }
        if (data['limited']) DateTime.parse(data['oldestAt']);
        final allowed = services;
        for (final item in items) {
          final at = DateTime.parse(item['at']);
          final status = integer(item, 'status');
          if (at.isBefore(start) ||
              at.isAfter(end) ||
              !allowed.contains(item['service']) ||
              status < 400 ||
              status > 599 ||
              item['level'] != (status >= 500 ? 'error' : 'warn') ||
              item['durationMs'] is! int ||
              item['durationMs'] < 0 ||
              !RegExp(r'^[A-Z][A-Z0-9_]{0,63}$').hasMatch(item['code']) ||
              !ApiFailure.tracePattern.hasMatch(item['traceId'])) {
            throw const FormatException();
          }
        }
        for (final key in ['monitor', 'rank', 'groups']) {
          if (data[key] == null) continue;
          for (final row in records(data[key])) {
            if (!allowed.contains(row['service']) || row['count'] is! int)
              throw const FormatException();
          }
        }
        if (!more) remember(history, snapshot());
        if (interval > 0)
          ticker = Timer(Duration(seconds: interval), () {
            if (mounted && !hidden && !loading) query();
          });
        page = data;
        rows.addAll(items);
      },
    );
  }

  String stamp(String value) =>
      DateTime.parse(value).toLocal().toString().substring(0, 19);

  Future<void> pick(bool start) async {
    final chosen = await showWorkbenchDateTimePicker(
      context,
      (start ? from : to)!,
    );
    if (!mounted || chosen == null || views.isEmpty || minutes != 0) return;
    invalidate(() {
      exactEnd = false;
      if (start) {
        from = chosen;
      } else {
        to = chosen;
      }
    });
  }

  Widget header() => Wrap(
    spacing: 12,
    runSpacing: 8,
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label('title'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text(
            [
              label('searchTitle'),
              if (!admin) label('readOnly'),
              widget.store.actor?['name'],
            ].join('  ·  '),
          ),
        ],
      ),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const WorkbenchLanguagePicker(),
          PopupMenuButton<ThemeMode>(
            tooltip: workbenchText(context, '显示主题'),
            icon: const Icon(Icons.brightness_6_outlined),
            initialValue: widget.mode,
            onSelected: widget.onTheme,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: ThemeMode.system,
                child: WorkbenchText('跟随系统'),
              ),
              PopupMenuItem(value: ThemeMode.light, child: WorkbenchText('白天')),
              PopupMenuItem(value: ThemeMode.dark, child: WorkbenchText('黑夜')),
            ],
          ),
          OutlinedButton(
            onPressed: widget.store.logout,
            child: const WorkbenchText('退出'),
          ),
        ],
      ),
    ],
  );

  Widget choices(
    String key,
    int value,
    Map<int, String> options,
    ValueChanged<int> change,
  ) => DropdownButtonFormField<int>(
    key: ValueKey('$key-$value'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label(key)),
    items: [
      for (final entry in options.entries)
        DropdownMenuItem(
          value: entry.key,
          child: Text(entry.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (next) {
      if (next != null && value != next) invalidate(() => change(next));
    },
  );

  Widget scenes() => Wrap(
    spacing: 6,
    runSpacing: 4,
    children: [
      for (final key in [
        '',
        ...services.map((s) => s == 'identity' ? 'login' : s),
        'account',
        'rate',
        'server',
        'report',
      ])
        ChoiceChip(
          label: Text(label(key.isEmpty ? 'all' : key)),
          selected: key.isEmpty
              ? extra.isEmpty
              : extra['scene'] == key || extra['service'] == key,
          onSelected: (_) => drill(
            key.isEmpty
                ? {}
                : {
                    if (services.contains(key))
                      'service': key
                    else
                      'scene': key,
                  },
          ),
        ),
    ],
  );

  Widget advanced() => ExpansionTile(
    key: ValueKey('advanced-$editorKey'),
    initiallyExpanded: extra.keys.any((k) => k != 'scene' && k != 'service'),
    title: Text(label('moreFilters')),
    tilePadding: EdgeInsets.zero,
    children: [
      for (final pair in {
        'service': services,
        'level': ['warn', 'error'],
        'client': ['Web', 'Flutter'],
      }.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: DropdownButtonFormField<String>(
            initialValue: extra[pair.key] ?? '',
            isExpanded: true,
            decoration: InputDecoration(labelText: label(pair.key)),
            items: [
              for (final value in ['', ...pair.value])
                DropdownMenuItem(
                  value: value,
                  child: Text(
                    value == ''
                        ? label('all')
                        : pair.key == 'client'
                        ? value
                        : label(value),
                  ),
                ),
            ],
            onChanged: (value) => invalidate(() {
              if (value == null || value.isEmpty) {
                extra.remove(pair.key);
              } else {
                extra[pair.key] = value;
              }
              if (pair.key == 'service') extra.remove('scene');
            }),
          ),
        ),
      for (final key in ['status', 'version', if (admin) 'user'])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextFormField(
            initialValue: extra[key],
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: key == 'status'
                ? TextInputType.number
                : TextInputType.text,
            decoration: InputDecoration(
              labelText: label(key),
              hintText: key == 'user'
                  ? label('ident')
                  : key == 'status'
                  ? '404'
                  : '3.8',
            ),
            onChanged: (value) => invalidate(() {
              if (value.trim().isEmpty) {
                extra.remove(key);
              } else {
                extra[key] = value.trim();
              }
            }),
          ),
        ),
    ],
  );

  Widget tools() {
    final draft = snapshot(), index = indexOf(saved, draft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              onPressed: () => setState(() {
                if (index >= 0) {
                  saved.removeAt(index);
                } else {
                  remember(saved, draft);
                }
              }),
              icon: Icon(index >= 0 ? Icons.star : Icons.star_outline),
              label: Text(label(index >= 0 ? 'unstar' : 'star')),
            ),
            TextButton(
              onPressed: () => setState(() => showMemory = !showMemory),
              child: Text('${label('saved')} · ${label('history')}'),
            ),
            TextButton(
              onPressed: loading
                  ? null
                  : () => operations == null
                        ? operate('list')
                        : setState(() => operations = null),
              child: Text(label('ops')),
            ),
            if (minutes != 0)
              PopupMenuButton<int>(
                onSelected: (seconds) {
                  setState(() {
                    stop();
                    interval = seconds;
                  });
                  if (seconds > 0) query();
                },
                itemBuilder: (_) => [
                  for (final n in [0, 30, 60])
                    PopupMenuItem(
                      value: n,
                      child: Text(n == 0 ? label('pause') : '$n s'),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Wrap(
                    children: [
                      Text(
                        '${label("interval")} · ${interval == 0 ? label("pause") : "$interval s"}',
                      ),
                      const Icon(Icons.arrow_drop_down),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (showMemory) ...[
          Text(label('session')),
          for (final group in {'saved': saved, 'history': history}.entries) ...[
            Text(
              label(group.key),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (group.value.isEmpty) Text(label('none')),
            for (final item in group.value)
              ListTile(
                title: Text(
                  [
                    views[item['selected']]['name'],
                    item['minutes'] == 0
                        ? '${item['from']} – ${item['to']}'
                        : label('last${item['minutes']}'),
                    for (final k in ['scene', 'service', 'level'])
                      if (item[k] != null) label(item[k]),
                    for (final k in [
                      'client',
                      'version',
                      'status',
                      'user',
                      'query',
                    ])
                      if (item[k] != null && item[k] != '') item[k],
                  ].join(' · '),
                ),
                onTap: () => restore(item),
                trailing: IconButton(
                  tooltip: label('remove'),
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => group.value.remove(item)),
                ),
              ),
          ],
        ],
      ],
    );
  }

  Widget board(Json data) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final key in ['tickets', 'alerts']) ...[
            Text(label(key), style: Theme.of(context).textTheme.titleMedium),
            if (records(data[key]).isEmpty) Text(label('none')),
            for (final item in records(data[key]))
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    [
                      label(item['service']),
                      stamp(item['at']),
                      key == 'tickets'
                          ? item['code']
                          : '5xx × ${item['count']}',
                    ].join(' · '),
                  ),
                  if (item['resolved'] == true || item['ack'] == true)
                    Text(label(key == 'tickets' ? 'resolved' : 'acked'))
                  else if (admin)
                    TextButton(
                      onPressed: () => operate(
                        key == 'tickets' ? 'resolve' : 'ack',
                        {'id': item['id']},
                      ),
                      child: Text(label(key == 'tickets' ? 'resolve' : 'ack')),
                    ),
                ],
              ),
          ],
          Text(label('health'), style: Theme.of(context).textTheme.titleMedium),
          Text(label('threshold')),
          for (final item in records(data['monitor']))
            Builder(
              builder: (context) {
                var value = '${item['threshold']}';
                return Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () => drill({
                        'service': item['service'],
                        'scene': 'server',
                      }, monitor: true),
                      child: Text(
                        '${label(item['service'])} · ${item['count']} ${item['limited'] == true ? label('partial') : ''}',
                      ),
                    ),
                    if (admin) ...[
                      SizedBox(
                        width: 84,
                        child: TextFormField(
                          key: ValueKey(
                            '${item['service']}-${item['threshold']}',
                          ),
                          initialValue: value,
                          keyboardType: TextInputType.number,
                          onChanged: (v) => value = v,
                          decoration: InputDecoration(
                            labelText: item['service'],
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => operate('configure', {
                          'service': item['service'],
                          'threshold': int.tryParse(value),
                        }),
                        child: Text(label('save')),
                      ),
                    ] else
                      Text(value),
                  ],
                );
              },
            ),
        ],
      ),
    ),
  );

  Widget summary(Json data) {
    final start = DateTime.parse(data['from']),
        end = DateTime.parse(data['to']),
        now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 14,
          children: [
            Text('HTTP 5xx · ${data['errors']}'),
            Text('${label('users')} · ${data['users']}'),
            Text('${label('services')} · ${records(data['rank']).length}'),
            Text('${label('comparison')} · ${data['previous'] ?? '—'}'),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed:
                  start
                      .subtract(end.difference(start))
                      .isBefore(now.subtract(const Duration(hours: 24)))
                  ? null
                  : () => changeWindow(-1),
              child: Text(label('previous')),
            ),
            TextButton(
              onPressed: now.difference(end).inSeconds < 1
                  ? null
                  : () => changeWindow(1),
              child: Text(label('next')),
            ),
          ],
        ),
        for (final key in ['rank', 'groups', 'monitor'])
          if (records(data[key]).isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(label(key == 'monitor' ? 'health' : key)),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final row in records(data[key]))
                      ActionChip(
                        label: Text(
                          [
                            label(row['service']),
                            if (row['code'] != null) row['code'],
                            row['count'],
                            if (row['limited'] == true) label('partial'),
                          ].join(' · '),
                        ),
                        onPressed: () => drill({
                          'service': row['service'],
                          if (key == 'monitor') 'scene': 'server',
                          if (key == 'groups') ...{
                            'query': row['code'],
                            'status': '${row['status']}',
                          },
                        }, monitor: key == 'monitor'),
                      ),
                  ],
                ),
              ],
            ),
      ],
    );
  }

  Future<void> copy(String text) async {
    var result = 'copied';
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      result = 'copyFail';
    }
    if (mounted)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(label(result))));
  }

  Widget filters() => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          LayoutBuilder(
            builder: (context, size) {
              final width = size.maxWidth < 570
                  ? size.maxWidth
                  : (size.maxWidth - 16) / 2;
              return Wrap(
                spacing: 16,
                runSpacing: 18,
                children: [
                  SizedBox(
                    width: width,
                    child: choices(
                      'view',
                      selected,
                      {
                        for (int i = 0; i < views.length; i++)
                          i: views[i]['name'],
                      },
                      (index) {
                        selected = index;
                        clearDraft();
                      },
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: choices(
                      'range',
                      minutes,
                      {
                        5: label('last5'),
                        15: label('last15'),
                        30: label('last30'),

                        60: label('last60'),
                        360: label('last360'),
                        -1: label('today'),
                        1440: label('last1440'),
                        0: label('custom'),
                      },
                      (next) {
                        if (next == -1) {
                          final now = DateTime.now();
                          from = DateTime(now.year, now.month, now.day);
                          to = now;
                          exactEnd = true;
                          minutes = 0;
                          return;
                        }
                        if (next == 0) {
                          final now = DateTime.now();
                          to = DateTime(
                            now.year,
                            now.month,
                            now.day,
                            now.hour,
                            now.minute,
                          );
                          from = to!.subtract(
                            Duration(minutes: math.min(minutes, 1439)),
                          );
                        }
                        exactEnd = false;
                        minutes = next;
                      },
                    ),
                  ),
                ],
              );
            },
          ),
          if (minutes == 0)
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                for (final start in [true, false])
                  OutlinedButton.icon(
                    onPressed: () => pick(start),
                    icon: const Icon(Icons.schedule),
                    label: Text(
                      [
                        label(start ? 'from' : 'to'),
                        (start ? from : to).toString().substring(0, 16),
                      ].join('  '),
                    ),
                  ),
              ],
            ),
          scenes(),
          TextField(
            controller: search,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: label('find'),
              hintText: label('lookup'),
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (_) => invalidate(() {}),
            onSubmitted: (_) => query(),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: loading ? null : query,
                icon: const Icon(Icons.search),
                label: Text(label('run')),
              ),
              OutlinedButton(
                onPressed: () => invalidate(reset),
                child: Text(label('reset')),
              ),
              if (page != null)
                TextButton.icon(
                  onPressed: loading ? null : query,
                  icon: const Icon(Icons.refresh),
                  label: Text(label('refresh')),
                ),
            ],
          ),
          advanced(),
          tools(),
        ],
      ),
    ),
  );

  Widget histogram(Json data) {
    final counts = List<int>.from(data['buckets']);
    final peak = math.max(1, counts.reduce(math.max));
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          [label('results'), data['total']].join('  ·  '),
          style: theme.textTheme.titleLarge,
        ),
        if (data['limited'])
          Text(
            [
              label('limited'),
              label('oldest'),
              stamp(data['oldestAt']),
            ].join('  '),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final count in counts)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('$count', style: theme.textTheme.bodySmall),
                      ),
                      Container(
                        height: count == 0 ? 1 : math.max(3, 58 * count / peak),
                        color: count == 0
                            ? theme.colorScheme.outlineVariant
                            : theme.colorScheme.primary,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 10,
          children: [
            for (final side in ['from', 'to'])
              Text(stamp(data[side]), style: theme.textTheme.bodySmall),
          ],
        ),
        if (data['rank'] != null) summary(data),
        if (rows.isEmpty) Text(label('empty')),
      ],
    );
  }

  Widget entry(Json row) {
    final status = row['status'] as int;
    final advice = switch (status) {
      401 || 403 => 'authHint',
      404 => 'http404',
      429 => 'rateHint',
      >= 500 => 'serverHint',
      _ => 'clientHint',
    };
    final reply = label(switch (status) {
      401 => 'replyAuth',
      403 => 'replyForbidden',
      429 => 'replyRate',
      >= 500 => 'replyServer',
      _ => 'replyClient',
    });
    final client = row['client'];
    final analysis = analyses[row['traceId']];
    final colors = Theme.of(context).colorScheme;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Wrap(
        spacing: 12,
        children: [
          Text(
            'HTTP $status',
            style: TextStyle(
              color: status >= 500 ? colors.error : colors.primary,
            ),
          ),
          Text(row['service']),
          Text(label(row['level'])),
        ],
      ),
      subtitle: Text([stamp(row['at']), row['code']].join('  ·  ')),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.only(bottom: 16),
      children: [
        Text([label('duration'), row['durationMs'], 'ms'].join(' ')),
        Text(label('traceId')),
        SelectableText(row['traceId']),
        const SizedBox(height: 8),
        Text(label('advice'), style: Theme.of(context).textTheme.titleMedium),
        Text(label(advice)),
        if (status == 404) Text(label('clientHint')),
        SelectableText('${label('reply')} · $reply'),
        Text(label('timeline'), style: Theme.of(context).textTheme.titleMedium),
        if (row['receivedAt'] != null)
          Text('${label("received")} · ${stamp(row["receivedAt"])}'),
        if (row['authorizedAt'] != null)
          Text('${label("authorize")} · ${stamp(row["authorizedAt"])}'),
        Text('${label("responded")} · ${stamp(row["at"])}'),
        if (client != null)
          Text(
            '${label("report")} · ${client["platform"]} ${client["version"]} · ${client["elapsedMs"]} ms',
          ),
        Wrap(
          spacing: 8,
          children: [
            for (final key in ['service', 'status', 'code'])
              TextButton(
                onPressed: () =>
                    drill({(key == 'code' ? 'query' : key): '${row[key]}'}),
                child: Text(label(key)),
              ),
            TextButton(
              onPressed: () => copy(row['traceId']),
              child: Text(label('copyTrace')),
            ),
            TextButton(
              onPressed: () => copy(reply),
              child: Text(label('copyReply')),
            ),
            TextButton(
              onPressed: () => operate('analyze', {'traceId': row['traceId']}),
              child: Text(label('analysis')),
            ),
            if (admin)
              TextButton(
                onPressed: () => operate('create', {'traceId': row['traceId']}),
                child: Text(label('create')),
              ),
            if (admin && row['userId'] != null)
              TextButton(
                onPressed: () => drill({
                  'user': row['userId'],
                }, around: DateTime.parse(row['at']).toLocal()),
                child: Text('${label("nearby")} · ${row["userId"]}'),
              ),
          ],
        ),
        if (analysis != null)
          Text(
            '${analysis.isEmpty ? label("fallback") + " · " + label(advice) : analysis} ${label("note")}',
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      header(),
      const SizedBox(height: 20),
      if (views.isNotEmpty) filters(),
      if (operations != null) board(operations!),
      const SizedBox(height: 18),
      if (loading) LinearProgressIndicator(semanticsLabel: label('loading')),
      if (problem != null)
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(label(problem!)),
            if (views.isEmpty)
              OutlinedButton(onPressed: access, child: Text(label('retry'))),
          ],
        )
      else if (page != null) ...[
        histogram(page!),
        ...rows.map(entry),
        if (page!['nextBefore'] > 0)
          OutlinedButton(
            onPressed: loading ? null : () => query(more: true),
            child: Text(label('more')),
          ),
      ] else if (!loading)
        Text(label('idle')),
    ],
  );
}
