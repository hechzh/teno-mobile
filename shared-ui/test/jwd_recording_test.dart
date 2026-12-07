import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/features/recorder.dart';
import '../lib/features/personal_recorders.dart';
import '../lib/l10n/generated/app_localizations.dart';
import '../lib/main.dart';
import '../lib/platform/runtime.g.dart';
import 'fixtures.dart';
import 'personal_test.dart' as personal;

class JwdHost extends personal.CoreHost {
  bool denyProbe = false;
  Map<String, dynamic>? physicalConsent;
  @override
  Future<String> platformCommand(String command, String? body) async {
    if (command == 'recorder_identity_compat')
      physicalConsent = jsonDecode(body!);
    return super.platformCommand(command, body);
  }

  Completer<String>? preparation;
  @override
  Future<String> request(String method, String path, String? body) {
    if (method == 'POST' && path == '/api/v1/recorders/prepare') {
      calls.add('prepare');
      return preparation?.future ?? Future.value('{"ready":true}');
    }
    return super.request(method, path, body);
  }

  @override
  Future<void> controlDevice(
    DeviceAction action,
    String id,
    String name,
  ) async {
    if (denyProbe && action == DeviceAction.scan)
      throw StateError('Nearby devices permission denied');
    await super.controlDevice(action, id, name);
  }

  @override
  Future<void> bindDevice(
    String id,
    String name,
    String key,
    bool createNew,
  ) async {
    calls.add('bind:$createNew');
  }
}

final candidates = [
  {'name': 'Unrelated headphones', 'address': 'other', 'rssi': -20},
  {'name': 'HQ-10_P_FIXTURE', 'address': 'hq', 'name_match': true, 'rssi': -65},
  {'name': 'Advertised recorder', 'address': 'uuid', 'jwd': true, 'rssi': -70},
  {'name': 'Saved recorder', 'address': 'saved', 'has_key': true, 'rssi': -80},
  {
    'name': 'Unsupported recorder',
    'address': 'bad',
    'name_match': true,
    'gatt_status': 'unsupported',
  },
];

Future<void> openDevice(
  WidgetTester tester,
  JwdHost host, {
  bool manual = false,
}) async {
  host.state.device.identifier = '';
  host.state.device.candidatesJson = jsonEncode(candidates);
  final model = personal.coreModel(host)..changed(host.state);
  await tester.pumpWidget(TenoApp(model: model, initialize: false));
  await tester.tap(
    find.byTooltip(
      host.state.device.authorized ? 'My recorder' : 'Add recorder',
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
  if (manual) {
    final button = find.text('Scan for recorders');
    await tester.ensureVisible(button.first);
    await tester.tap(button.first);
    await tester.pump();
  }
}

Future<void> mountRecorder(WidgetTester tester, Widget page) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: page,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      180,
      scrollable: find
          .descendant(
            of: find.byType(DevicePage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'current authorized recorder works independently of cloud registration',
    (tester) async {
      final host = JwdHost()..state = reviewState(connected: true);
      host.commandOverrides['recorder_ownership'] = {'state': 'authorized'};
      host.overrides['/api/v1/recorders'] = {'items': []};
      host.overrides['/api/v1/recorders/operations/pending'] = {'items': []};
      final model = personal.coreModel(host)..changed(host.state);
      await mountRecorder(tester, MyRecordersPage(model));
      expect(
        find.text('Connected to this phone · Device code verified'),
        findsOneWidget,
      );
      expect(find.text('Transfer recorder'), findsNothing);
      expect(host.calls, isNot(contains('native:recorder_register_connected')));
      await tester.tap(find.text('Register in My recorders'));
      await tester.pumpAndSettle();
      expect(
        host.calls.where((c) => c == 'native:recorder_register_connected'),
        hasLength(1),
      );
      expect(find.byType(DevicePage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      host.state.device.connected = false;
      host.state.device.authorized = false;
      model.changed(host.state);
      await tester.pumpAndSettle();
      expect(
        find.text('Connected to this phone · Device code verified'),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      model.dispose();
    },
  );
  testWidgets(
    'ordinary code check and timeout have no identity confirmation or code recovery',
    (tester) async {
      final host = JwdHost();
      await openDevice(tester, host, manual: true);
      final model = tester.widget<DevicePage>(find.byType(DevicePage)).model;
      final state = reviewState(sequence: 2);
      state.device.identifier = 'radio-id';
      state.device.connected = true;
      state.device.busy = true;
      state.device.status = 'Connected. Checking device key…';
      state.device.candidatesJson = jsonEncode([
        {
          'address': 'radio-id',
          'gatt_status': 'verified',
          'identity_timeout': true,
          'compat_token': 'stale-compat',
        },
      ]);
      model.changed(state);
      await tester.pump();
      expect(find.text('Connected. Checking device key…'), findsOneWidget);
      expect(find.text('Authorize this recorder'), findsNothing);
      state.device.connected = false;
      state.device.busy = false;
      state.device.status =
          'Recorder authorization timed out. Check the original key.';
      model.changed(state);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No device-code response after 15 seconds. Retry the connection.',
        ),
        findsOneWidget,
      );
      expect(find.text('Retry connection'), findsOneWidget);
      expect(find.text('Restore original device code'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'pending ownership operation requires the current verified card and physical confirmation',
    (tester) async {
      final host = JwdHost();
      await openDevice(tester, host, manual: true);
      final model = tester.widget<DevicePage>(find.byType(DevicePage)).model;
      final state = reviewState(sequence: 2);
      state.device.connected = true;
      state.device.identifier = 'radio-id';
      state.device.candidatesJson = jsonEncode([
        {
          'name': 'Fixture card',
          'address': 'radio-id',
          'gatt_status': 'verified',
          'identity_timeout': true,
          'operation_compat': true,
          'compat_token': 'this-link',
        },
      ]);
      model.changed(state);
      await tester.pumpAndSettle();
      expect(find.text('Connecting your JWD recorder'), findsNothing);
      expect(host.physicalConsent, isNull);
      await tapVisible(tester, find.text('Authorize this recorder'));
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(host.physicalConsent, isNull);
      await tapVisible(tester, find.text('Authorize this recorder'));
      await tester.tap(find.text('Confirm and authorize'));
      await tester.pumpAndSettle();
      expect(host.physicalConsent, {
        'address': 'radio-id',
        'compat_token': 'this-link',
        'confirm': true,
      });
      await tester.pumpWidget(const SizedBox.shrink());
      expect(host.calls, contains('device:disconnect'));
    },
  );
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/InterVariable.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final personalCore in [true, false]) {
    testWidgets(
      'recording uses defaults without a setup gate (personal=$personalCore)',
      (tester) async {
        final host = JwdHost();
        host.state.session.optionsSet = false;
        host.state.session.cloudUpload = true;
        host.state.device.connected = true;
        host.state.device.authorized = true;
        host.state.device.status = 'Recorder connected';
        final model = personal.coreModel(host)..personalCore = personalCore;
        await tester.pumpWidget(TenoApp(model: model, initialize: false));
        await tester.pumpAndSettle();
        if (!personalCore) {
          await tester.tap(find.byTooltip('Create'));
          await tester.pumpAndSettle();
        }
        await tester.tap(
          personalCore
              ? find.byTooltip('Start recording')
              : find.text('Start recording'),
        );
        await tester.pumpAndSettle();
        expect(host.calls, contains('device:start'));
        expect(find.text('Recording preferences'), findsNothing);
        expect(
          host.calls.where((call) => call.startsWith('configure')),
          isEmpty,
        );
        expect(host.state.session.cloudUpload, isTrue);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets('manual device sync is available while cloud processing is off', (
    tester,
  ) async {
    final host = JwdHost();
    host.state.session.optionsSet = false;
    host.state.session.cloudUpload = false;
    host.state.device.connected = true;
    host.state.device.authorized = true;
    final model = personal.coreModel(host);
    await mountRecorder(tester, DevicePage(model));
    await tapVisible(tester, find.text('Transfer to Teno'));
    expect(host.calls, contains('device:sync'));
    expect(host.calls.where((call) => call.startsWith('configure')), isEmpty);
    expect(host.state.session.cloudUpload, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });
  testWidgets('foreground discovers silently without opening a device page', (
    tester,
  ) async {
    final host = JwdHost();
    final model = personal.coreModel(host);
    await tester.pumpWidget(TenoApp(model: model, initialize: false));
    await tester.pumpAndSettle();
    expect(
      host.calls.where((call) => call == 'device:discoverSilently'),
      hasLength(1),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(minutes: 1));
    expect(
      host.calls.where((call) => call == 'device:discoverSilently'),
      hasLength(1),
    );
    host.state.device.rememberedIdentifier = 'saved';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(
      host.calls.where((call) => call == 'device:discoverSilently'),
      hasLength(2),
    );
    expect(host.calls, isNot(contains('prepare')));
    expect(host.calls, isNot(contains('device:scan')));
    expect(host.calls, isNot(contains('device:start')));
    expect(find.byType(DevicePage), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('only confirmation removes the locally saved pairing', (
    tester,
  ) async {
    final host = JwdHost()..state = reviewState(connected: true);
    host.state.device.rememberedIdentifier = 'saved';
    host.state.device.name = 'HQ-10_12345678901';
    host.state.device.firmwareVersion = '1.2.3';
    final model = personal.coreModel(host);
    await mountRecorder(tester, DevicePage(model));
    expect(find.text('HQ-10_12345678901'), findsOneWidget);
    expect(find.text('Device key backup'), findsNothing);
    expect(find.text('Register in My recorders'), findsNothing);
    await tapVisible(tester, find.text('Firmware update'));
    expect(find.text('1.2.3'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Unpair recorder'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(host.calls, isNot(contains('device:unpair')));
    await tapVisible(tester, find.text('Unpair recorder'));
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(host.calls, contains('device:unpair'));
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });
  testWidgets(
    'opening or leaving device details does not interrupt silent discovery',
    (tester) async {
      final host = JwdHost();
      host.state.device.scanning = true;
      host.state.device.status = 'Searching for your JWD recorder';
      await openDevice(tester, host);
      expect(find.text('Halo'), findsOneWidget);
      expect(find.text('Searching for your JWD recorder'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(host.calls, isNot(contains('device:scan')));
      Navigator.of(tester.element(find.byType(DevicePage))).pop();
      await tester.pumpAndSettle();
      expect(host.calls, isNot(contains('device:disconnect')));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('serial and transfer failure belong to the current card', (
    tester,
  ) async {
    final host = JwdHost()..state = reviewState(connected: true);
    final device = host.state.device;
    device.name = 'VTR7860_P_D2A79E02';
    device.rememberedIdentifier = device.identifier;
    device.rememberedName = device.name;
    device.syncStage = 'failed';
    device.status = 'Could not verify the saved recording.';
    final model = personal.coreModel(host);
    await mountRecorder(tester, DevicePage(model));
    expect(find.text('Recorder connected'), findsOneWidget);
    expect(find.text('VTR7860_P_D2A79E02'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Transfer to Teno'),
        matching: find.text('Could not verify the saved recording.'),
      ),
      findsOneWidget,
    );
    final offline = reviewState(sequence: 2);
    offline.device.rememberedIdentifier = 'old';
    offline.device.rememberedName = 'VTR7860_P_D2A79E02';
    model.changed(offline);
    await tester.pump();
    expect(find.text('VTR7860_P_D2A79E02'), findsOneWidget);
    final next = reviewState(sequence: 3, connected: true);
    next.device.identifier = 'new';
    next.device.name = 'Recorder';
    next.device.rememberedIdentifier = 'old';
    next.device.rememberedName = 'VTR7860_P_D2A79E02';
    model.changed(next);
    await tester.pump();
    expect(find.text('VTR7860_P_D2A79E02'), findsNothing);
    expect(find.text('Not available yet'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets(
    'automatic discovery keeps nearby results collapsed until requested',
    (tester) async {
      final host = JwdHost();
      await openDevice(tester, host, manual: true);
      expect(host.calls.where((call) => call == 'device:scan').length, 1);
      expect(host.calls.where((c) => c == 'prepare' || c == 'device:scan'), [
        'prepare',
        'device:scan',
      ]);
      for (final row in candidates) {
        expect(find.text(row['name'] as String), findsNothing);
      }
      expect(find.text('Other Bluetooth devices (5)'), findsOneWidget);
      expect(find.text('Compatibility scan'), findsOneWidget);
      expect(find.text('Retry connection'), findsOneWidget);
      expect(host.calls, isNot(contains('device:start')));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('slow preparation falls back to offline scan only once', (
    tester,
  ) async {
    final host = JwdHost()..preparation = Completer<String>();
    await openDevice(tester, host, manual: true);
    expect(host.calls, contains('prepare'));
    expect(host.calls, isNot(contains('device:scan')));
    await tester.pump(const Duration(seconds: 2));
    host.preparation!.complete('{"ready":true}');
    await tester.pump();
    expect(host.calls.where((c) => c == 'device:scan'), hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('leaving while preparing prevents a late scan', (tester) async {
    final host = JwdHost()..preparation = Completer<String>();
    await openDevice(tester, host, manual: true);
    await tester.pumpWidget(const SizedBox.shrink());
    host.preparation!.complete('{"ready":true}');
    await tester.pump(const Duration(seconds: 3));
    expect(host.calls, isNot(contains('device:scan')));
  });
  testWidgets(
    'manual discovery checks unknown services before allowing connection',
    (tester) async {
      final host = JwdHost();
      await openDevice(tester, host);
      await tapVisible(tester, find.text('Other Bluetooth devices (5)'));
      await tapVisible(tester, find.text('Unrelated headphones'));
      expect(host.calls, contains('device:probe'));
      expect(host.calls, isNot(contains('device:connect')));
      final model = tester.widget<DevicePage>(find.byType(DevicePage)).model;
      final state = reviewState(sequence: 2);
      state.device.candidatesJson = jsonEncode([
        {
          'address': 'other',
          'name': 'Verified card',
          'gatt_status': 'verified',
        },
      ]);
      model.changed(state);
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Verified card'));
      expect(host.calls, contains('device:connect'));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('retry restarts automatic discovery without a selection page', (
    tester,
  ) async {
    final host = JwdHost();
    await openDevice(tester, host, manual: true);
    await tapVisible(tester, find.text('Retry connection'));
    expect(host.calls.where((call) => call == 'device:scan').length, 2);
    expect(host.calls.where((call) => call.startsWith('bind:')), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('leaving automatic verification cancels late connections', (
    tester,
  ) async {
    final host = JwdHost();
    await openDevice(tester, host, manual: true);
    final page = find.byType(DevicePage),
        model = tester.widget<DevicePage>(find.byType(DevicePage)).model;
    final state = reviewState(sequence: 2);
    state.device.busy = true;
    state.device.status = 'Verifying recorder protocol';
    model.changed(state);
    await tester.pump(const Duration(milliseconds: 300));
    Navigator.of(tester.element(page)).pop();
    await tester.pumpAndSettle();
    expect(host.calls, contains('device:disconnect'));
    expect(host.calls, isNot(contains('device:start')));
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('rejected code offers only original-code recovery', (
    tester,
  ) async {
    final host = JwdHost();
    await openDevice(tester, host);
    final model = tester.widget<DevicePage>(find.byType(DevicePage)).model;
    final state = reviewState(sequence: 2);
    state.device.identifier = 'hq';
    state.device.candidatesJson = jsonEncode([
      {'address': 'hq', 'gatt_status': 'verified', 'key_rejected': true},
    ]);
    model.changed(state);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Restore original device code'));
    expect(find.text('New unbound recorder'), findsNothing);
    await tester.enterText(find.byType(TextField), 'FixtureCode12345');
    await tester.tap(find.text('Use original key'));
    await tester.pumpAndSettle();
    expect(host.calls, contains('bind:false'));
    expect(host.calls, isNot(contains('bind:true')));
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    'scan permission failure can retry without binding or recording',
    (tester) async {
      final host = JwdHost()..denyProbe = true;
      await openDevice(tester, host, manual: true);
      expect(
        find.textContaining('Nearby devices permission denied'),
        findsOneWidget,
      );
      expect(find.text('Retry connection'), findsOneWidget);
      expect(host.calls.where((call) => call.startsWith('bind:')), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final connected in [true, false]) {
    testWidgets('does not scan while ${connected ? 'connected' : 'busy'}', (
      tester,
    ) async {
      final host = JwdHost();
      host.state.device.connected = connected;
      host.state.device.authorized = connected;
      host.state.device.busy = !connected;
      await openDevice(tester, host);
      expect(host.calls, isNot(contains('device:scan')));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final status in [
    'Waiting for recorder audio · Connecting',
    'Live audio format is unsupported or damaged. Import the complete recording after stopping.',
    'Live preview is off · Settings > Recorder',
  ]) {
    testWidgets(
      'legacy preview is hidden for $status at narrow width and large text',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 844);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final host = JwdHost()
          ..state = reviewState(connected: true, phase: 'recording');
        host.state.capture.previewStatus = status;
        final model = personal.coreModel(host)..changed(host.state);
        await tester.pumpWidget(TenoApp(model: model, initialize: false));
        await tester.tap(find.byTooltip('Start recording'));
        await tester.pumpAndSettle();

        final preview = find.text(
          'Transcription starts after recording is saved and uploaded. Cloud processing settings apply.',
        );
        await tester.scrollUntilVisible(
          preview,
          120,
          scrollable: find
              .descendant(
                of: find.byType(RecorderSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(preview, findsOneWidget);
        expect(find.text(status), findsNothing);
        expect(find.text('Live transcript'), findsNothing);
        expect(find.text('Pause'), findsOneWidget);
        expect(find.text('Stop'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final mode in ['light', 'dark', 'large']) {
    testWidgets('JWD release screenshots through actual navigation $mode', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(mode == 'large' ? 360 : 390, 844);
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      tester.platformDispatcher.textScaleFactorTestValue = mode == 'large'
          ? 1.5
          : 1;
      debugDisableShadows = false;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(() => debugDisableShadows = true);
      final boundary = GlobalKey();
      Future<void> capture(String name) async {
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        final directory = Platform.environment['TENO_PERSONAL_SCREENSHOTS'];
        if (directory == null) return;
        await tester.runAsync(() async {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('$directory/$mode/$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      final host = JwdHost();
      host.state.device.identifier = '';
      host.state.device.candidatesJson = jsonEncode(candidates);
      final model = personal.coreModel(host)..changed(host.state);
      model.personalSettings['theme'] = mode == 'dark' ? 'dark' : 'light';
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: TenoApp(model: model, initialize: false),
        ),
      );
      await tester.tap(find.byTooltip('Add recorder'));
      await tester.pumpAndSettle();

      final deviceContext = tester.element(find.byType(DevicePage));
      await tester.runAsync(() async {
        for (final asset in ['halo-wake', 'halo-charge']) {
          await precacheImage(
            AssetImage('assets/device-media/$asset.png'),
            deviceContext,
          );
        }
      });
      await tapVisible(tester, find.text('Connection help'));
      await capture('halo-wake');
      await tapVisible(tester, find.text('No response? Check charging'));
      await capture('halo-charge');
      await tapVisible(tester, find.text('Scan for recorders'));
      final scanning = reviewState(sequence: 2);
      scanning.device.scanning = true;
      scanning.device.status = 'Searching for your JWD recorder';
      model.changed(scanning);
      await capture('90-jwd-matches');
      scanning.device.scanning = false;
      scanning.device.busy = true;
      scanning.device.status = 'Verifying recorder protocol';
      model.changed(scanning);
      await capture('91-jwd-verifying');
      scanning.device.busy = false;
      scanning.device.identifier = 'hq';
      scanning.device.status =
          'Device key was rejected. Use the original key; the recorder was not reset.';
      scanning.device.candidatesJson = jsonEncode([
        {'address': 'hq', 'gatt_status': 'verified', 'key_rejected': true},
      ]);
      model.changed(scanning);
      await capture('92-jwd-binding');
      scanning.device.connected = true;
      scanning.device.busy = true;
      scanning.device.status = 'Connected. Checking device key…';
      scanning.device.candidatesJson = '[]';
      model.changed(scanning);
      await capture('97-jwd-verifying-device-code');
      scanning.device.busy = false;
      scanning.device.connected = false;
      scanning.device.status =
          'Recorder authorization timed out. Check the original key.';
      model.changed(scanning);
      await capture('98-jwd-device-code-timeout');
      scanning.device.connected = true;
      scanning.device.status = 'Reading recorder identity';
      scanning.device.candidatesJson = jsonEncode([
        {
          'address': 'hq',
          'name': 'HQ-10_P_TEST',
          'gatt_status': 'verified',
          'compat_token': 'fixture',
          'identity_timeout': true,
          'operation_compat': true,
        },
      ]);
      model.changed(scanning);
      await capture('99-jwd-operation-identity');
      await tapVisible(tester, find.text('Authorize this recorder'));
      await capture('100-jwd-confirm-pending-operation');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      scanning.device.authorized = true;
      scanning.device.name = 'VTR7860_P_D2A79E02';
      scanning.device.rememberedIdentifier = 'hq';
      scanning.device.rememberedName = scanning.device.name;
      scanning.device.firmwareVersion = '1.2.3';
      scanning.device.status = 'Recorder connected';
      scanning.device.candidatesJson = '[]';
      host.state = scanning;
      model.changed(scanning);
      await tester.pumpAndSettle();
      expect(find.text('Serial number'), findsOneWidget);
      await capture('101-jwd-current-recorder');
      await tester.pageBack();
      await tester.pumpAndSettle();
      final recording = reviewState(
        sequence: 3,
        phase: 'recording',
        connected: true,
      );
      recording.capture.notes = '';
      recording.capture.partial = '';
      recording.capture.segmentsJson = '[]';
      recording.capture.previewStatus =
          'Waiting for recorder audio · Transcription connected';
      host.state = recording;
      model.changed(recording);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Start recording'));
      await capture('93-jwd-post-recording');
      recording.capture.previewStatus =
          'Live audio format is unsupported or damaged. Import the complete recording after stopping.';
      model.changed(recording);
      await capture('94-jwd-legacy-status-hidden');
      recording.capture.previewStatus =
          'Live preview is off · Settings > Recorder';
      model.changed(recording);
      await capture('95-jwd-post-recording-local');
      recording.capture.previewStatus = 'Live';
      recording.capture.segmentsJson = jsonEncode([
        {'text': 'Synthetic preview text for layout review.'},
      ]);
      model.changed(recording);
      await tester.pumpAndSettle();
      expect(
        find.text('Synthetic preview text for layout review.'),
        findsNothing,
      );
      await capture('96-jwd-legacy-text-hidden');
      final syncing = reviewState(
        sequence: 4,
        phase: 'saving',
        connected: true,
        networkAvailable: false,
      );
      syncing.device.receiving = true;
      syncing.device.syncStage = 'receiving';
      syncing.device.receivedBytes = 62;
      syncing.device.expectedBytes = 100;
      model.changed(syncing);
      await tester.pumpAndSettle();
      await capture('102-jwd-home-sync');
      expect(find.byType(RecorderSheet), findsNothing);
      expect(find.text('62%'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      debugDisableShadows = true;
    });
  }
}
