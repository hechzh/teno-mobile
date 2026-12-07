import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core/model.dart';
import '../lib/l10n/generated/app_localizations.dart';
import '../lib/platform/runtime.g.dart';
import '../lib/features/personal_recording.dart';
import '../lib/features/personal_notes.dart';
import '../lib/ui/personal_widgets.dart';
import 'personal_test.dart' show CoreHost, note;
import 'fixtures.dart';

class NotesHost extends CoreHost {
  bool sharesUnavailable = false;
  final playbackCalls = <(PlaybackAction, String, int)>[];
  @override
  Future<String> request(String method, String path, String? body) {
    if (sharesUnavailable && path == '/api/v1/shares') {
      return Future.error(StateError('Unavailable'));
    }
    if (method == 'GET' && path == '/api/v1/personal/chats/chat-1/messages') {
      return Future.value(
        jsonEncode({
          'items': [
            {
              'id': 'message-1',
              'data': {
                'answer': 'Clarify the first recording and import experience.',
                'source_job_id': 'job-1',
              },
            },
          ],
        }),
      );
    }
    return super.request(method, path, body);
  }

  @override
  Future<void> playback(
    PlaybackAction action,
    String mediaId,
    bool local,
    int positionMs,
    double speed,
  ) async {
    playbackCalls.add((action, mediaId, positionMs));
  }
}

Json copyNote() => jsonDecode(jsonEncode(note)) as Json;

Future<void> recordingOption(WidgetTester tester, String label) async {
  if (label == 'Edit note') {
    final edit = find.widgetWithText(TextButton, 'Edit');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    return;
  }
  final trigger = label == 'Version history' || label == 'Topics'
      ? find.byKey(const ValueKey('recording-reader-options'))
      : find.byTooltip('Recording options');
  await tester.ensureVisible(trigger);
  await tester.tap(trigger);
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

// Synthetic narrative contract; never use a production transcript as a fixture.
Json narrativeNote() {
  final value = copyNote();
  final data = object(value['data']);
  data['schema_version'] = 'personal-notes-v2';
  data['summary'] = 'The team discussed an import trial; funding remains open.';
  data['chapters'] = [
    {
      'title': 'Import trial',
      'source_id': 'segment-1',
      'body': '[Proposed] Test the import flow before making a commitment.',
      'paragraphs': [
        {
          'text': 'Test the import flow before making a commitment.',
          'kind': 'proposal',
          'evidence': [
            {'source_id': 'segment-1', 'quote': 'Private source snapshot'},
          ],
        },
      ],
    },
    {
      'title': 'Funding questions',
      'source_id': 'segment-1',
      'body': '[Open question] No funding amount was agreed.',
    },
  ];
  data['body'] =
      '1. Import trial\n\n[Proposed] Test the import flow before making a commitment.'
      '\n\n2. Funding questions\n\n[Open question] No funding amount was agreed.';
  data['key_points'] = ['[Open question] Confirm the test budget.'];
  data['action_items'] = [
    {
      'title': '[Proposed] Draft a test plan.',
      'status': 'proposed',
      'assignee': null,
      'due_at': null,
    },
  ];
  value['data'] = data;
  return value;
}

Future<TenoModel> openNotes(
  WidgetTester tester,
  NotesHost host, {
  bool web = true,
  bool dark = false,
  double scale = 1,
  Locale? locale,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  host.state = reviewState();
  final model = TenoModel(host: host, webExperience: web)..changed(host.state);
  model.personalCore = true;
  addTearDown(model.dispose);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: personalTheme(dark, webExperience: web),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: PersonalRecordingPage(model, 'record-1'),
    ),
  );
  await tester.pumpAndSettle();
  return model;
}

void main() {
  testWidgets(
    'narrative topics navigate to full prose without duplicate text',
    (tester) async {
      final host = NotesHost(), generated = narrativeNote();
      final data = object(generated['data']);
      host.overrides['/api/v1/recordings/record-1/notes'] = {
        'items': [generated],
      };
      await openNotes(tester, host, web: false);
      expect(find.text(data['summary']), findsOneWidget);
      expect(find.text(data['body']), findsNothing);
      expect(
        find.text(
          '[Proposed] Test the import flow before making a commitment.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('[Open question] No funding amount was agreed.'),
        findsOneWidget,
      );
      expect(find.text('Transcript excerpt'), findsNothing);
      expect(find.text('Private source snapshot'), findsNothing);
      await tester.tap(find.text('To-dos'));
      await tester.pumpAndSettle();
      expect(find.text('[Proposed] Draft a test plan.'), findsOneWidget);
      await tester.tap(find.text('Note summary'));
      await tester.pumpAndSettle();
      expect(find.text('Topics'), findsNothing);
      await recordingOption(tester, 'Topics');
      final drawer = tester.getRect(find.byType(Drawer));
      expect(drawer.left, greaterThan(0));
      expect(drawer.right, closeTo(390, .01));
      await tester.tap(find.widgetWithText(ListTile, 'Funding questions'));
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsNothing);
      expect(find.text('Funding questions').hitTestable(), findsOneWidget);
      final source = find.text('View source').last;
      await tester.ensureVisible(source);
      await tester.tap(source);
      await tester.pumpAndSettle();
      expect(host.playbackCalls.single, (PlaybackAction.play, 'record-1', 0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('wide notes keep the topics visible while the body jumps', (
    tester,
  ) async {
    final host = NotesHost(), generated = narrativeNote();
    final data = object(generated['data']);
    final chapters = rows(data['chapters']);
    chapters.first['body'] = List.filled(
      40,
      'Test the import flow before making a commitment.',
    ).join(' ');
    data['chapters'] = chapters;
    generated['data'] = data;
    host.overrides['/api/v1/recordings/record-1/notes'] = {
      'items': [generated],
    };
    await openNotes(tester, host);
    tester.view.physicalSize = const Size(1280, 720);
    await tester.pumpAndSettle();

    final noteBody = find.byKey(const PageStorageKey('web-notes-scroll'));
    final heading = find.text('Topics');
    final chapter = find.descendant(
      of: noteBody,
      matching: find.text('Funding questions'),
    );
    final initialHeading = tester.getTopLeft(heading);
    expect(initialHeading.dx, greaterThan(tester.getTopRight(noteBody).dx));
    expect(find.byTooltip('Topics'), findsNothing);
    expect(chapter.hitTestable(), findsNothing);

    await tester.tap(find.widgetWithText(ListTile, 'Funding questions'));
    await tester.pumpAndSettle();
    expect(chapter.hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(heading), initialHeading);
    expect(find.byType(Drawer), findsNothing);

    await tester.tap(find.text('Source'));
    await tester.pumpAndSettle();
    expect(heading, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'narrative copy and editor keep the displayed summary, chapters and key points',
    (tester) async {
      final host = NotesHost(), generated = narrativeNote();
      final data = object(generated['data']);
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData')
            copied = call.arguments['text'];
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      host.overrides['/api/v1/recordings/record-1/notes'] = {
        'items': [generated],
      };
      host.overrides['/api/v1/notes/note-1'] = generated;
      await openNotes(tester, host);
      await recordingOption(tester, 'Export as');
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Share link'), findsOneWidget);
      expect(find.text('Export note · TXT'), findsOneWidget);
      await tester.tap(find.text('Copy note summary'));
      await tester.pumpAndSettle();
      expect(copied, startsWith(data['summary']));
      for (final chapter in rows(data['chapters'])) {
        expect(copied, contains('${chapter['title']}\n${chapter['body']}'));
      }
      expect(copied, contains('[Open question] Confirm the test budget.'));
      expect(copied, isNot(contains('Draft a test plan.')));
      expect(copied, isNot(contains('Private source snapshot')));
      await recordingOption(tester, 'Edit note');
      final fields = tester.widgetList<TextField>(find.byType(TextField));
      expect(fields.last.controller!.text, copied);
      expect(host.requests.where((r) => r.startsWith('PATCH ')), isEmpty);
      host.overrides.remove('/api/v1/notes/note-1');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = host.bodies['PATCH /api/v1/notes/note-1'];
      expect(saved?['body_scope'], 'complete');
      expect(saved?['body'], copied);
    },
  );

  testWidgets(
    'saved narrative version retains its overview and source-era prose',
    (tester) async {
      final host = NotesHost(), older = narrativeNote();
      older['source_revision'] = 0;
      older['stale'] = true;
      older['selected_revision'] = 1;
      older['revision'] = 2;
      host.overrides['/api/v1/notes/note-1/versions'] = {
        'items': [older],
      };
      await openNotes(tester, host);
      await recordingOption(tester, 'Version history');
      await tester.tap(find.widgetWithText(ListTile, 'Version 1'));
      await tester.pumpAndSettle();
      expect(find.text(object(older['data'])['summary']), findsOneWidget);
      expect(
        find.text('[Open question] No funding amount was agreed.'),
        findsOneWidget,
      );
      expect(find.text('Private source snapshot'), findsNothing);
      expect(
        find.textContaining('retains its earlier version'),
        findsOneWidget,
      );
      final panel = find.byType(BottomSheet).last;
      expect(
        find.descendant(of: panel, matching: find.text('Transcript excerpt')),
        findsNothing,
      );
      expect(host.requests.where((r) => !r.startsWith('GET ')), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('incomplete narrative structure keeps the saved full body', (
    tester,
  ) async {
    final host = NotesHost(), incomplete = narrativeNote();
    final data = object(incomplete['data']);
    final chapters = rows(data['chapters']);
    chapters.last.remove('body');
    data['chapters'] = chapters;
    incomplete['data'] = data;
    host.overrides['/api/v1/recordings/record-1/notes'] = {
      'items': [incomplete],
    };
    await openNotes(tester, host);
    expect(find.text(data['body']), findsOneWidget);
    expect(find.text(data['summary']), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('legacy manual editing keeps its existing body-only behavior', () {
    expect(
      editableNoteText({
        'body': 'Saved wording',
        'summary': 'Old overview',
        'key_points': ['Old point'],
      }),
      'Saved wording',
    );
  });

  for (final dark in [false, true]) {
    testWidgets('narrative notes fit 360dp at large font, dark=$dark', (
      tester,
    ) async {
      final host = NotesHost();
      host.overrides['/api/v1/recordings/record-1/notes'] = {
        'items': [narrativeNote()],
      };
      await openNotes(tester, host, dark: dark, scale: 1.5);
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await recordingOption(tester, 'Topics');
      await tester.tap(find.widgetWithText(ListTile, 'Funding questions'));
      await tester.pumpAndSettle();
      expect(find.text('Funding questions').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Web reading page preserves all generated content and real topics',
    (tester) async {
      final host = NotesHost();
      await openNotes(tester, host);
      expect(find.text('Overview'), findsNothing);
      expect(find.text(object(note['data'])['summary']), findsOneWidget);
      expect(
        find.text('Keep the recorder as the primary capture source.'),
        findsOneWidget,
      );
      expect(
        find.text('Make imports and automatic processing easy to find.'),
        findsOneWidget,
      );
      await tester.tap(find.text('To-dos'));
      await tester.pumpAndSettle();
      expect(find.text('Review the onboarding copy.'), findsOneWidget);
      await tester.tap(find.text('Note summary'));
      await tester.pumpAndSettle();
      expect(find.text('Transcript excerpt'), findsOneWidget);
      await recordingOption(tester, 'Topics');
      await tester.tap(find.widgetWithText(ListTile, 'Launch timeline'));
      await tester.pumpAndSettle();
      expect(find.text('Launch timeline').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Play recording'), findsNothing);
      expect(host.requests.where((r) => !r.startsWith('GET ')), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'native shares complete Notes presentation without browser-only controls',
    (tester) async {
      await openNotes(tester, NotesHost(), web: false);
      expect(find.text('Overview'), findsNothing);
      expect(find.text('Source'), findsOneWidget);
      expect(find.byTooltip('Play recording'), findsNothing);
      await tester.tap(find.text('Source'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Play recording'), findsOneWidget);
    },
  );

  for (final stale in [true, false]) {
    testWidgets('old note never quotes a newer transcript (stale=$stale)', (
      tester,
    ) async {
      final host = NotesHost(), older = copyNote();
      older['source_revision'] = 0;
      older['stale'] = stale;
      host.overrides['/api/v1/recordings/record-1/notes'] = {
        'items': [older],
      };
      await openNotes(tester, host);
      expect(find.text('Transcript excerpt'), findsNothing);
      expect(
        find.textContaining('retains its earlier version'),
        stale ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets(
    'manual body is not duplicated as an invented overview or topics',
    (tester) async {
      final host = NotesHost(), manual = copyNote();
      manual['data'] = {
        'body': 'Saved manual note.',
        'summary': 'Saved manual note.',
      };
      host.overrides['/api/v1/recordings/record-1/notes'] = {
        'items': [manual],
      };
      await openNotes(tester, host);
      expect(find.text('Saved manual note.'), findsOneWidget);
      expect(find.text('Overview'), findsNothing);
      expect(find.text('Topics'), findsNothing);
      expect(find.byTooltip('Topics'), findsNothing);
    },
  );

  for (final state in ['active', 'expired', 'revoked', 'unavailable']) {
    testWidgets('privacy label follows actual $state share state', (
      tester,
    ) async {
      final host = NotesHost()..sharesUnavailable = state == 'unavailable';
      host.overrides['/api/v1/shares'] = {
        'items': [
          {
            'source_type': 'note',
            'source_id': 'note-1',
            'revoked': state == 'revoked',
            'expires_at': DateTime.now()
                .add(Duration(days: state == 'expired' ? -1 : 1))
                .toUtc()
                .toIso8601String(),
          },
        ],
      };
      await openNotes(tester, host);
      await tester.tap(find.byTooltip('Share recording'));
      await tester.pumpAndSettle();
      expect(
        find.text('Shared'),
        state == 'active' ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Private'),
        ['expired', 'revoked'].contains(state) ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('time falls back to upload time and location is a partial edit', (
    tester,
  ) async {
    final host = NotesHost();
    await openNotes(tester, host);
    expect(find.textContaining('Upload time'), findsOneWidget);
    await tester.tap(find.text('Add location'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)),
      'North meeting room',
    );
    await tester.tap(find.descendant(of: dialog, matching: find.text('Save')));
    await tester.pumpAndSettle();
    expect(host.bodies['PATCH /api/v1/recordings/record-1/metadata'], {
      'location': 'North meeting room',
    });
  });

  testWidgets('note selection edits latest selected note, not previous note', (
    tester,
  ) async {
    final host = NotesHost();
    final selected = {
      ...copyNote(),
      'id': 'note-2',
      'title': 'Action items',
      'revision': 3,
    };
    host.overrides['/api/v1/notes/note-2'] = selected;
    await openNotes(tester, host);
    await tester.tap(find.byKey(const ValueKey('note-tab-note-2')));
    await tester.pumpAndSettle();
    await recordingOption(tester, 'Edit note');
    expect(host.requests, contains('GET /api/v1/notes/note-2'));
    final editor = tester.widget<PersonalNoteEditor>(
      find.byType(PersonalNoteEditor),
    );
    expect(editor.note?['id'], 'note-2');
    expect(editor.note?['revision'], 3);
  });

  testWidgets('viewing saved versions does not change current note revision', (
    tester,
  ) async {
    final host = NotesHost();
    host.overrides['/api/v1/notes/note-1/versions'] = {
      'items': [
        {
          ...copyNote(),
          'revision': 4,
          'selected_revision': 2,
          'data': {'body': 'Earlier saved wording.'},
        },
      ],
    };
    await openNotes(tester, host);
    await recordingOption(tester, 'Version history');
    await tester.tap(find.text('Version 2'));
    await tester.pumpAndSettle();
    expect(find.text('Earlier saved wording.'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Earlier saved wording.'), findsNothing);
    expect(find.text(object(note['data'])['summary']), findsOneWidget);
    expect(host.requests.where((r) => !r.startsWith('GET ')), isEmpty);
  });

  testWidgets(
    'source opens transcript and playback progress updates the fixed dock',
    (tester) async {
      final host = NotesHost();
      final model = await openNotes(tester, host);
      await tester.ensureVisible(find.text('View source'));
      await tester.tap(find.text('View source'));
      await tester.pumpAndSettle();
      expect(host.playbackCalls.single, (PlaybackAction.play, 'record-1', 0));
      expect(find.text('Overview'), findsNothing);
      host.state.playback = PlaybackState(
        ready: true,
        playing: true,
        positionMs: 12000,
        durationMs: 1458000,
        speed: 1,
        mediaId: 'record-1',
        error: '',
      );
      model.changed(host.state);
      await tester.pumpAndSettle();
      expect(find.text('00:12'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      await tester.tap(find.byTooltip('Pause recording'));
      await tester.pumpAndSettle();
      expect(host.playbackCalls.last, (
        PlaybackAction.pause,
        'record-1',
        12000,
      ));
      await tester.tap(find.text('Notes'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'What was decided?');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(host.bodies['POST /api/v1/personal/chats']?['contexts'], [
        {'type': 'note', 'id': 'note-1', 'revision': 1, 'include_source': true},
      ]);
      final question =
          host.bodies['POST /api/v1/personal/chats/chat-1/messages'];
      expect(question?['question'], 'What was decided?');
      expect(
        find.text('Clarify the first recording and import experience.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('recording-question')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final setup in [(false, 1.0), (true, 1.0), (false, 1.5), (true, 1.5)]) {
    testWidgets('360dp reading and panels have no overflow: $setup', (
      tester,
    ) async {
      await openNotes(tester, NotesHost(), dark: setup.$1, scale: setup.$2);
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await recordingOption(tester, 'Topics');
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Source'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
