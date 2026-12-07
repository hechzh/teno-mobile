import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core/model.dart';
import '../lib/features/personal_home.dart';
import '../lib/features/personal_import.dart';
import '../lib/features/personal_library.dart';
import '../lib/l10n/generated/app_localizations.dart';
import '../lib/ui/personal_widgets.dart';
import 'fixtures.dart';
import 'personal_test.dart' show CoreHost;

class WorkspaceHost extends CoreHost {
  final workspaces = <Json>[
    {'id': 'personal', 'title': 'Personal workspace', 'folder_id': null},
    {'id': 'studio', 'title': '产品设计', 'folder_id': 'studio'},
  ];
  String selected = '';

  @override
  Future<String> platformCommand(String command, String? body) async {
    if (command != 'workspace_destination') {
      return super.platformCommand(command, body);
    }
    if (body != null) selected = text(object(jsonDecode(body))['folder_id']);
    return jsonEncode({'folder_id': selected});
  }

  @override
  Future<String> request(String method, String path, String? body) async {
    final uri = Uri.parse(path);
    if (uri.path == '/api/v1/personal/workspaces') {
      if (method == 'GET') return jsonEncode({'items': workspaces});
      final changed = {
        'id': 'new-space',
        'title': object(jsonDecode(body!))['title'],
        'folder_id': 'new-space',
      };
      workspaces.add(changed);
      return jsonEncode(changed);
    }
    if (uri.path == '/api/v1/library/items' &&
        uri.queryParameters.containsKey('workspace_id')) {
      requests.add(path);
      final space = uri.queryParameters['workspace_id'];
      final byType = uri.queryParameters['type'];
      final values = space == 'personal'
          ? (byType == 'folder'
                ? [
                    {
                      'id': 'project-folder',
                      'type': 'folder',
                      'title': '内部评审',
                      'child_count': 2,
                    },
                    {
                      'id': 'interview-folder',
                      'type': 'folder',
                      'title': '客户访谈',
                      'child_count': 1,
                    },
                  ]
                : [
                    {
                      ...reviewRecordings.first,
                      'type': 'recording',
                      'title': '录音卡试用与产品定价讨论',
                    },
                    {
                      ...reviewRecordings.first,
                      'id': 'record-2',
                      'type': 'recording',
                      'title': 'App 发布验收讨论',
                    },
                    {
                      'id': 'guide',
                      'type': 'file',
                      'title': '移动端验收清单',
                      'kind': 'document',
                    },
                  ])
          : space == 'studio' && byType != 'recent_files'
          ? [
              {
                'id': 'hardware-folder',
                'type': 'folder',
                'title': '硬件验证',
                'folder_id': 'studio',
                'child_count': 1,
              },
            ]
          : space == 'studio'
          ? [
              {
                ...reviewRecordings.first,
                'type': 'recording',
                'title': '样机交互讨论',
              },
            ]
          : <Json>[];
      return jsonEncode({'items': values, 'total': values.length});
    }
    if (uri.path.startsWith('/api/v1/library/search')) {
      requests.add(path);
      if (uri.path.endsWith('/options')) return '{"folders":[],"speakers":[]}';
      final match = uri.queryParameters['workspace_id'] == 'studio';
      return jsonEncode({
        'items': [
          if (match)
            {
              'item': {
                ...reviewRecordings.first,
                'type': 'recording',
                'title': '样机交互讨论',
              },
              'matches': [],
            },
        ],
        'total': match ? 1 : 0,
      });
    }
    return super.request(method, path, body);
  }
}

Future<void> screenshot(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  final dir = Platform.environment['TENO_NOTE_TABS_SCREENSHOTS'];
  if (dir == null) return;
  await tester.runAsync(() async {
    final frame =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await frame.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(dir).create(recursive: true);
    await File('$dir/$name-zh.png').writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    for (final font in {
      'Inter': 'assets/fonts/InterVariable.ttf',
      'NotoSansSC': 'assets/fonts/NotoSansSC-Regular.ttf',
      'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
    }.entries) {
      await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
    }
  });

  testWidgets(
    'skipped card recordings show their reason and never count as saved',
    (tester) async {
      final host = WorkspaceHost()..state = reviewState(connected: true);
      final state = host.state;
      state.device.identifier = 'card';
      state.device.receiving = true;
      state.device.syncStage = 'receiving';
      final skipped = {
        'dir': 'REC',
        'name': 'bad',
        'sync_task': true,
        'sync_skipped': true,
        'sync_last_reply': 'MCU&U&ERR',
      };
      state.device.filesJson = jsonEncode([
        skipped,
        {'dir': 'REC', 'name': 'good', 'sync_task': true, 'sync_active': true},
      ]);
      state.draftsJson = '[]';
      final model = TenoModel(host: host)
        ..changed(state)
        ..personalCore = true;
      addTearDown(model.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: personalTheme(false),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PersonalHome(model),
        ),
      );
      await tester.tap(find.text('0 of 2 saved'));
      await tester.pump();
      expect(model.recorderBatch.currentFile?.name, 'good');
      expect(
        find.text('Skipped after two retries · Card read error'),
        findsOneWidget,
      );
      state.device.receiving = false;
      state.device.syncStage = '';
      state.device.filesJson = jsonEncode([skipped]);
      state.draftsJson = jsonEncode([
        {
          'id': 'verified',
          'source': 'jwd_ble',
          'jwd_device': 'card',
          'jwd_directory': 'REC',
          'jwd_file': 'good',
          'folder_id': '',
        },
      ]);
      model.changed(state);
      await tester.pump();
      expect(find.text('Saved 1 · Skipped 1'), findsOneWidget);
      expect(model.recorderBatch.currentFile, isNull);
      final restored = TenoModel(host: host)..changed(state);
      addTearDown(restored.dispose);
      expect(restored.recorderBatch.inFolder('').single.skipped, isTrue);
      expect(
        restored.recorderBatch.progress(restored.recorderBatch.inFolder('')),
        isNull,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('a filename match leaves only the newly saved copy in the batch', () {
    final host = WorkspaceHost()..state = reviewState(connected: true);
    final state = host.state;
    state.device.identifier = 'test-card';
    state.device.receiving = true;
    final rows = [
      for (final dir in ['A', 'B']) {'dir': dir, 'name': 'same'},
    ];
    state.device.filesJson = jsonEncode([
      for (final row in rows) {...row, 'sync_task': true},
    ]);
    state.draftsJson = '[]';
    final model = TenoModel(host: host)..changed(state);
    addTearDown(model.dispose);
    expect(model.recorderBatch.inFolder(''), hasLength(2));
    state.device.receiving = false;
    state.device.filesJson = jsonEncode([
      for (final row in rows) {...row, 'sync_previously_saved': true},
    ]);
    state.draftsJson = jsonEncode([
      {
        'id': 'new-copy',
        'source': 'jwd_ble',
        'jwd_device': 'test-card',
        'jwd_directory': 'A',
        'jwd_file': 'same',
      },
    ]);
    model.changed(state);
    expect(model.recorderBatch.inFolder('').single.localId, 'new-copy');
    expect(model.recorderBatch.currentFile, isNull);
  });

  testWidgets('recorder batch hides only its verified copies while expanded', (
    tester,
  ) async {
    final host = WorkspaceHost()
      ..state = reviewState(connected: true, networkAvailable: false);
    final state = host.state;
    state.device.identifier = 'halo';
    state.device.receiving = true;
    state.device.syncStage = 'receiving';
    Json task(String name) => {
      'name': name,
      'dir': 'A',
      'folder_id': '',
      'sync_task': true,
    };
    Json draft(String id, String name, String title) => {
      'id': id,
      'title': title,
      'source': 'jwd_ble',
      'jwd_device': 'halo',
      'jwd_directory': 'A',
      'jwd_file': name,
      'folder_id': '',
      'status': 'saved',
    };
    final first = task('20261206_001');
    final second = task('20261206_002');
    final old = draft('old', '20261206_001', 'Earlier copy');
    state.device.filesJson = jsonEncode([
      {...first, 'sync_active': true},
      second,
    ]);
    state.draftsJson = jsonEncode([old]);
    final model = TenoModel(host: host)
      ..changed(state)
      ..personalCore = true;
    addTearDown(model.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: personalTheme(false),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PersonalHome(model),
      ),
    );
    await tester.pump();
    expect(find.text('0 of 2 saved'), findsOneWidget);
    expect(find.text('20261206_002'), findsNothing);
    final disclosure = tester.getSemantics(
      find.bySemanticsLabel(RegExp('0 of 2 saved')).first,
    );
    expect(
      disclosure.getSemanticsData().hasAction(ui.SemanticsAction.focus),
      isTrue,
    );
    disclosure.owner!.performAction(disclosure.id, ui.SemanticsAction.focus);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text('20261206_002'), findsOneWidget);
    expect(find.text('Earlier copy', skipOffstage: false), findsOneWidget);
    final verified = draft('new', '20261206_001', 'Saved first');
    state.device.filesJson = jsonEncode([
      {...second, 'sync_active': true},
    ]);
    state.draftsJson = jsonEncode([old, verified]);
    model.changed(state);
    await tester.pump();
    expect(find.text('1 of 2 saved'), findsOneWidget);
    expect(find.text('Saved first', skipOffstage: false), findsNothing);
    expect(find.text('Earlier copy', skipOffstage: false), findsOneWidget);
    await tester.tap(find.text('1 of 2 saved'));
    await tester.pump();
    expect(find.text('Saved first'), findsOneWidget);
    state.device.receiving = false;
    state.device.syncStage = '';
    state.device.filesJson = '[]';
    state.draftsJson = jsonEncode([
      old,
      verified,
      draft('second', '20261206_002', 'Saved second'),
    ]);
    model.changed(state);
    await tester.pump();
    expect(find.text('Synced 2 recordings'), findsOneWidget);
    state.session.scope = 'another-account';
    state.draftsJson = '[]';
    model.changed(state);
    await tester.pump();
    expect(find.text('Synced 2 recordings'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'preview queue and both system cards preserve the same transfer',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 940);
      addTearDown(tester.view.reset);
      final host = WorkspaceHost()
        ..state = reviewState(connected: true, scope: 'halo-preview');
      host.commandOverrides['jwd_debug'] = {
        'appearanceDate': '2026-12-05T17:14:00',
      };
      final state = host.state;
      const card = 'preview-recorder';
      const first = '2026-12-05 17:05:26',
          second = '2026-12-05 17:05:02',
          old = '2026-11-29 16:42:02';
      Json task(
        String name,
        int bytes,
        int durationMs, {
        bool active = false,
      }) => {
        'dir': 'SIM',
        'name': name,
        'size': bytes,
        'duration_ms': durationMs,
        'sync_task': true,
        'sync_active': active,
        if (active) 'transfer_rate_bps': 262144,
      };
      Json receipt(String id, String name, int ms) => {
        'id': id,
        'title': name,
        'duration_ms': ms,
        'source': 'jwd_ble',
        'simulated': true,
        'jwd_device': card,
        'jwd_directory': 'SIM',
        'jwd_file': name,
      };
      final earlier = receipt('old', old, 36000);
      state.draftsJson = jsonEncode([earlier]);
      state.device
        ..identifier = card
        ..rememberedIdentifier = card
        ..battery = '86%'
        ..syncStage = 'receiving'
        ..receiving = true
        ..receivedBytes = 262144
        ..expectedBytes = 4194304
        ..filesJson = jsonEncode([
          task(first, 4194304, 131000, active: true),
          task(second, 8388608, 483000),
        ]);
      final model = TenoModel(
        host: host,
        webExperience: true,
        simulatesRecorder: true,
      )..changed(state);
      addTearDown(model.dispose);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: personalTheme(false),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PersonalHome(model),
          ),
        ),
      );
      await tester.pumpAndSettle();
      const headline = '正在从 Halo 同步录音 · 第 1 / 2 条';
      expect(find.text(headline), findsOneWidget);
      expect(find.textContaining('2分11秒'), findsOneWidget);
      expect(find.textContaining('8分03秒'), findsOneWidget);
      expect(find.textContaining('36秒'), findsOneWidget);
      expect(find.text('256 KB/s（演示）'), findsOneWidget);
      await screenshot(tester, boundary, 'halo-transfer');

      await tester.tap(find.text('86%'));
      await tester.pumpAndSettle();
      expect(find.text('添加设备'), findsOneWidget);
      await screenshot(tester, boundary, 'halo-device-menu');
      await tester.tap(find.text('86%'));
      await tester.tap(find.text(headline));
      await tester.pumpAndSettle();
      expect(find.text(first), findsOneWidget);
      expect(find.text(second), findsOneWidget);
      expect(find.text(old), findsOneWidget);
      expect(find.textContaining('2分11秒'), findsNothing);
      Iterable<double?> bars() => tester
          .widgetList<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          )
          .map((bar) => bar.value);
      expect(bars(), [1 / 48, 1 / 16, 0.0]);
      await screenshot(tester, boundary, 'halo-queue');

      state.device
        ..connected = false
        ..authorized = false
        ..identifier = ''
        ..battery = ''
        ..receiving = false
        ..syncStage = 'waiting_device';
      model.changed(state);
      await tester.pumpAndSettle();
      expect(find.text('等待重连'), findsNWidgets(2));
      expect(find.text('未连接'), findsOneWidget);
      expect(bars(), [1 / 48, 1 / 16, 0.0]);
      await screenshot(tester, boundary, 'halo-interrupted');

      state.device
        ..connected = true
        ..authorized = true
        ..identifier = card
        ..battery = '86%'
        ..syncStage = ''
        ..filesJson = '[]';
      state.draftsJson = jsonEncode([
        receipt('b', second, 483000),
        receipt('a', first, 131000),
        earlier,
      ]);
      model.changed(state);
      await tester.pumpAndSettle();
      await tester.tap(find.text('已同步 2 条录音'));
      await tester.pumpAndSettle();
      for (final name in [first, second, old]) {
        expect(find.text(name), findsOneWidget);
      }
      expect(bars(), isEmpty);
      await screenshot(tester, boundary, 'halo-complete');

      for (final surface in [
        ('iOS 锁屏', '点击传输卡片，模拟解锁后返回 App', 'lock'),
        ('iOS 灵动岛', '点击灵动岛，返回 App 查看同步明细', 'island'),
      ]) {
        await tester.tap(find.text('已同步 2 条录音'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('App 内'));
        await tester.tap(find.text('App 内'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(surface.$1).last);
        await tester.pumpAndSettle();
        expect(find.text(surface.$2), findsOneWidget);
        expect(
          find.text('17:14'),
          surface.$3 == 'lock' ? findsNWidgets(2) : findsOneWidget,
        );
        if (surface.$3 == 'lock')
          expect(find.text('来自 Halo 的 2 个文件 · 已完成 2/2'), findsOneWidget);
        await screenshot(tester, boundary, 'halo-${surface.$3}');
        await tester.tap(find.bySemanticsLabel(RegExp('查看同步状态')).first);
        await tester.pumpAndSettle();
        expect(find.text('已同步 2 条录音'), findsOneWidget);
        expect(find.text('本次同步的 2 条录音'), findsNothing);
        expect(bars(), isEmpty);
        expect(find.text(first), findsOneWidget);
        expect(find.text(old), findsOneWidget);
      }
      expect(host.requests, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('personal home lists scoped files and creates a workspace', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.reset);
    final host = WorkspaceHost()..state = reviewState();
    host.state.draftsJson = jsonEncode([
      ...rows(jsonDecode(host.state.draftsJson)),
      {
        'id': 'local-studio',
        'title': '本机样机试用',
        'status': 'local',
        'folder_id': 'studio',
        'duration_ms': 11000,
      },
    ]);
    final model = TenoModel(host: host)
      ..changed(host.state)
      ..personalCore = true
      ..capabilities = {'library_stats': 1, 'library_filters': 1};
    addTearDown(model.dispose);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: personalTheme(false),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PersonalHome(model),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    expect(find.text('录音卡试用与产品定价讨论'), findsOneWidget);
    expect(find.text('全部文件夹'), findsOneWidget);
    expect(find.text('内容简报'), findsNothing);
    await screenshot(tester, boundary, 'workspace-home');
    await tap(find.text('个人空间'));
    await screenshot(tester, boundary, 'workspace-switch');
    await tap(find.widgetWithText(CheckedPopupMenuItem<String>, '产品设计'));
    expect(host.selected, 'studio');
    expect(find.text('样机交互讨论'), findsOneWidget);
    expect(find.text('录音卡试用与产品定价讨论'), findsNothing);
    await tap(find.text('查看全部'));
    expect(
      find.descendant(
        of: find.byType(PersonalListBody),
        matching: find.text('硬件验证'),
      ),
      findsOneWidget,
    );
    await screenshot(tester, boundary, 'workspace-library');
    await tap(find.byTooltip('我的文件分类'));
    await tap(find.text('本机文件'));
    expect(find.text('本机样机试用'), findsOneWidget);
    expect(find.text('Design review'), findsNothing);
    await tap(find.byTooltip('返回'));
    await tap(find.widgetWithText(NavigationDestination, '首页'));
    await tap(find.byTooltip('搜索'));
    await tester.enterText(find.byType(TextField), '样机');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('样机交互讨论'), findsOneWidget);
    expect(
      host.requests,
      contains('/api/v1/library/search/options?workspace_id=studio'),
    );
    await tap(find.byTooltip('返回'));
    await tap(find.text('产品设计'));
    await tap(find.text('新建工作空间'));
    await tester.enterText(find.byType(TextField), '试验空间');
    await tap(find.text('保存'));
    expect(host.selected, 'new-space');
    expect(find.text('试验空间'), findsOneWidget);
    expect(find.text('这个工作空间还没有文件'), findsOneWidget);
    expect(
      host.requests.any(
        (request) => request.contains('workspace_id=new-space'),
      ),
      true,
    );
  });

  testWidgets(
    'a recorder file stays visible when offline and refreshes after upload',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      addTearDown(tester.view.reset);
      final draft = {
        'id': 'offline-card',
        'title': '录音卡同步示例',
        'source': 'jwd_ble',
        'status': 'queued',
        'duration_ms': 8000,
      };
      final host = WorkspaceHost()
        ..state = reviewState(networkAvailable: false);
      host.state.device.receiving = true;
      host.state.device.syncStage = 'receiving';
      host.state.device.receivedBytes = 100;
      host.state.device.expectedBytes = 100;
      final model = TenoModel(host: host)
        ..changed(host.state)
        ..personalCore = true;
      addTearDown(model.dispose);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: personalTheme(false),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PersonalHome(model),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      final title = find.text('录音卡同步示例');
      expect(title, findsNothing);
      expect(find.text('99%'), findsOneWidget);
      host.state.device.receivedBytes = 63;
      host.state.device.filesJson = jsonEncode([
        {'name': 'JWD 录音 001', 'sync_task': true, 'sync_active': true},
      ]);
      for (final stage in {
        'waiting_data': '等待录音卡响应',
        'recovering': '正在恢复同步',
        'waiting_end': '等待录音卡确认',
      }.entries) {
        host.state.device.syncStage = stage.key;
        model.changed(host.state);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(stage.value), findsOneWidget);
        expect(find.text('63%'), findsOneWidget);
        expect(find.text('JWD 录音 001'), findsOneWidget);
        expect(find.byIcon(Icons.pause_circle_outline), findsNothing);
        if (stage.key == 'recovering')
          await screenshot(tester, boundary, 'recorder-recovery-home');
      }
      host.state.device.syncStage = 'verifying';
      model.changed(host.state);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('99%'), findsNothing);
      expect(find.text('正在校验完整录音'), findsOneWidget);
      expect(title, findsNothing);
      host.state = reviewState(sequence: 2, networkAvailable: false)
        ..draftsJson = jsonEncode([draft]);
      host.state.device.syncStage = 'cleaning';
      model.changed(host.state);
      await tester.pump(const Duration(milliseconds: 350));

      expect(title, findsOneWidget);
      expect(find.text('已保存在本机'), findsOneWidget);
      expect(find.text('网络不可用'), findsOneWidget);
      expect(find.text('正在清理卡内已保存的录音'), findsOneWidget);
      expect(host.requests, isEmpty);
      await screenshot(tester, boundary, 'recorder-cleanup-home');
      host.state.device.syncStage = 'cleanup_failed';
      model.changed(host.state);
      await tester.pumpAndSettle();
      expect(find.text('部分录音未能从录音卡删除'), findsOneWidget);
      expect(title, findsOneWidget);
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.byType(PersonalLocalPage), findsNothing);
      await screenshot(tester, boundary, 'recorder-offline-home');

      host.state = reviewState(sequence: 3)..draftsJson = jsonEncode([draft]);
      model.changed(host.state);
      await tester.pumpAndSettle();
      expect(find.text('网络不可用'), findsNothing);
      expect(find.text('等待上传'), findsOneWidget);
      expect(
        host.requests.any((path) => path.contains('type=recent_files')),
        isTrue,
      );

      host.requests.clear();
      host.state = reviewState(sequence: 4)
        ..draftsJson = jsonEncode([
          {...draft, 'recording_id': 'record-1', 'status': 'processing'},
        ]);
      model.changed(host.state);
      await tester.pumpAndSettle();
      expect(title, findsNothing);
      expect(find.text('录音卡试用与产品定价讨论'), findsOneWidget);
      expect(
        host.requests.any((path) => path.contains('type=recent_files')),
        isTrue,
      );
      await tester.tap(find.widgetWithText(NavigationDestination, '设置'));
      await tester.pumpAndSettle();
      final cloud = find.text('云端处理');
      await tester.ensureVisible(cloud);
      await tester.tap(cloud);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SwitchListTile, '云端处理'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsOneWidget);
      await screenshot(tester, boundary, 'cloud-processing');
    },
  );
}
