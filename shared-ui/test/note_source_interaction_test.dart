import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core/model.dart';
import '../lib/platform/runtime.g.dart';
import '../lib/features/personal_recording.dart';
import '../lib/l10n/generated/app_localizations.dart';
import '../lib/ui/personal_widgets.dart';
import 'fixtures.dart';
import 'web_recording_test.dart' show NotesHost, openNotes, copyNote;

class _SourceHost extends NotesHost {
  bool cleaned = true;
  final checks = <int>{};
  @override
  Future<String> platformCommand(String command, String? body) async {
    if (command != 'note_checklist')
      return super.platformCommand(command, body);
    final args = object(jsonDecode(body!));
    if (args['index'] is int) {
      if (args['checked'] == true) {
        checks.add(args['index']);
      } else {
        checks.remove(args['index']);
      }
    }
    return jsonEncode({'checked': checks.toList()});
  }

  @override
  Future<String> request(String method, String path, String? body) async {
    final u = Uri.parse(path);
    if (!u.path.endsWith('/transcript'))
      return super.request(method, path, body);
    final variant = u.queryParameters['variant'];
    final clean = variant == 'cleaned' && cleaned;
    return jsonEncode({
      'recording_id': 'record-1',
      'variant': variant,
      'revision': 2,
      'available': variant != 'cleaned' || cleaned,
      'segments': [
        {
          'id': 's1',
          'speaker': 'A',
          'speaker_name': 'Alex',
          'start_ms': 0,
          'end_ms': 12000,
          'text': clean ? 'Pack samples.' : 'Um, pack samples, samples.',
        },
        {
          'id': 's2',
          'speaker': 'B',
          'speaker_name': 'Robin',
          'start_ms': 12000,
          'end_ms': 32000,
          'text': clean ? 'Label the box.' : 'Just label the box.',
        },
      ],
    });
  }
}

class _NoteFlowHost extends _SourceHost {
  final active = <Json>[copyNote()];
  final versions = <Json>[copyNote()];
  final tagIds = <String>[], tagRows = <Json>[];
  final savedChecks = <(String, int), Set<int>>{};
  final imports = <Json>[];
  Json preferences = {};
  @override
  Future<String> platformCommand(String command, String? body) async {
    final args = object(jsonDecode(body ?? '{}'));
    if (command == 'source_preferences') {
      preferences = {...preferences, ...object(args['changes'])};
      return jsonEncode(preferences);
    }
    if (command == 'import') {
      imports.add(args);
      return '{"items":[{"id":"chosen-file"}]}';
    }
    if (command == 'note_checklist') {
      final selected = savedChecks.putIfAbsent((
        text(args['note_id']),
        args['revision'] as int,
      ), () => <int>{});
      if (args['index'] case final int i) {
        args['checked'] == true ? selected.add(i) : selected.remove(i);
      }
      return jsonEncode({'checked': selected.toList()});
    }
    return super.platformCommand(command, body);
  }

  @override
  Future<String> request(String method, String path, String? body) async {
    final route = Uri.parse(path).path;
    final args = object(jsonDecode(body ?? '{}'));
    if (method != 'GET') bodies['$method $route'] = args;
    if (route == '/api/v1/recordings/record-1/notes')
      return jsonEncode({'items': active, 'primary_note_id': 'note-1'});
    if (route == '/api/v1/recordings/record-1') {
      if (method == 'PATCH') {
        tagIds.clear();
        tagIds.addAll((args['tags'] as List).cast<String>());
      }
      return jsonEncode({
        ...reviewRecordings.first,
        'tags': tagIds,
        'folder_id': 'folder-1',
      });
    }
    if (route == '/api/v1/tags') {
      if (method == 'POST') {
        final t = {'id': 'tag-${tagRows.length + 1}', 'data': args};
        tagRows.add(t);
        return jsonEncode(t);
      }
      return jsonEncode({'items': tagRows});
    }
    if (route == '/api/v1/notes' && method == 'POST') {
      final n = {
        'id': 'typed-note',
        'revision': 1,
        'recording_id': args['recording_id'],
        'folder_id': args['folder_id'],
        'title': args['title'],
        'data': {'summary': args['body'], 'body': args['body']},
      };
      active.add(n);
      return jsonEncode(n);
    }
    if (route == '/api/v1/notes/note-1/versions')
      return jsonEncode({'items': versions});
    if (route == '/api/v1/notes/note-1') {
      if (method == 'PATCH') {
        expect(args['revision'], active.first['revision']);
        final n = {
          ...active.first,
          'revision': (active.first['revision'] as int) + 1,
          'data': {
            'body': args['body'],
            'summary': args['body'],
            'key_points': [],
            'action_items': [],
          },
        };
        versions.add(n);
        active[0] = n;
      }
      return jsonEncode(active.first);
    }
    if (route == '/api/v1/personal/chats/chat-1/messages' && method == 'GET') {
      return jsonEncode({
        'items': [
          {
            'id': 'message-1',
            'data': {
              'answer': 'The team will review onboarding.',
              'source_job_id': 'job-1',
              'citations': [
                {
                  'type': 'recording',
                  'recording_id': 'record-1',
                  'revision': 1,
                  'title': 'Launch review',
                  'start_ms': 0,
                },
              ],
            },
          },
        ],
      });
    }
    return super.request(method, path, body);
  }
}

void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.pump();
    await tester.ensureVisible(finder.first);
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  Future<void> version(WidgetTester tester, String label) async {
    await tap(tester, find.byTooltip('Transcript version'));
    await tap(tester, find.text(label).last);
  }

  testWidgets(
    'recording actions create a blank note in place, keep the selected recording and use its folder',
    (tester) async {
      final host = _NoteFlowHost();
      await openNotes(tester, host);
      await tap(tester, find.byTooltip('Recording options'));
      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.text('Recording actions')),
        findsOneWidget,
      );
      await tap(tester, find.text('New note'));
      final body = find.byKey(const ValueKey('recording-note-body'));
      expect(tester.widget<TextField>(body).controller!.text, isEmpty);
      await tester.enterText(body, 'Workshop follow-up\nKeep the checklist.');
      await tap(tester, find.text('Save'));
      expect(
        host.bodies['POST /api/v1/notes'],
        containsPair('recording_id', 'record-1'),
      );
      expect(
        host.bodies['POST /api/v1/notes'],
        containsPair('folder_id', 'folder-1'),
      );
      expect(
        host.bodies['POST /api/v1/notes'],
        containsPair('title', 'Workshop follow-up'),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('note-tab-typed-note')),
          matching: find.text('Workshop follow-up'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Workshop follow-up\nKeep the checklist.'),
        findsOneWidget,
      );
      expect(host.active.first['revision'], 1);
      expect(host.active.length, 2);
    },
  );

  testWidgets(
    'toolbar tags resolve names and composer plus opens the real file picker before switching sections',
    (tester) async {
      final host = _NoteFlowHost();
      await openNotes(tester, host);
      await tap(tester, find.byKey(const ValueKey('recording-tags')));
      final sheet = find.byType(BottomSheet);
      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(TextFormField)),
        'Field review',
      );
      await tap(tester, find.widgetWithText(TextButton, 'Add'));
      await tap(tester, find.text('Done'));
      expect(host.tagIds, ['tag-1']);
      expect(find.text('Field review'), findsOneWidget);
      await tap(tester, find.byTooltip('Add attachment'));
      expect(host.imports, isEmpty);
      await tap(tester, find.text('Choose file'));
      expect(host.imports.single, containsPair('recording_id', 'record-1'));
      expect(host.imports.single, containsPair('scope', 'review-account'));
      expect(find.text('Meeting source'), findsOneWidget);
      expect(find.byKey(const ValueKey('recording-question')), findsNothing);
    },
  );

  testWidgets('short tags share a line with section controls', (tester) async {
    final host = _NoteFlowHost()
      ..tagIds.add('tag-1')
      ..tagRows.add({
        'id': 'tag-1',
        'data': {'title': '产品'},
      });
    await openNotes(tester, host, locale: const Locale('zh'));
    final tag = tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.child is Text &&
            (widget.child as Text).data == '产品',
      ),
    );
    final summary = tester.getRect(find.text('总结'));
    expect(summary.left, greaterThan(tag.right));
    expect(summary.center.dy, inInclusiveRange(tag.top, tag.bottom));
  });

  testWidgets(
    'long recording tags wrap before the section controls with large text',
    (tester) async {
      const label = 'Field recording preparation and sample verification';
      final host = _NoteFlowHost()
        ..tagIds.add('tag-1')
        ..tagRows.add({
          'id': 'tag-1',
          'data': {'title': label},
        });
      await openNotes(tester, host, scale: 1.5);
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      final tag = tester.getRect(find.text(label));
      final summary = tester.getRect(find.text('Note summary'));
      expect(tag.right, lessThanOrEqualTo(340));
      expect(summary.top, greaterThan(tag.bottom));
      await tap(tester, find.text('To-dos'));
      expect(find.byType(CheckboxListTile), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'rewrite stays in the note and retains checkmarks from its last generation across plain edits',
    (tester) async {
      final host = _NoteFlowHost();
      await openNotes(tester, host);
      await tap(tester, find.text('To-dos'));
      await tap(tester, find.byType(CheckboxListTile));
      expect(host.savedChecks[('note-1', 1)], {0});
      await tap(tester, find.text('Note summary'));
      await tap(tester, find.byKey(const ValueKey('recording-rewrite')));
      await tester.enterText(
        find.byKey(const ValueKey('recording-question')),
        'Give me one sentence.',
      );
      await tap(tester, find.byTooltip('Send'));
      expect(host.bodies['POST /api/v1/personal/chats']?['contexts'], [
        {'type': 'note', 'id': 'note-1', 'revision': 1, 'include_source': true},
      ]);
      expect(
        host.bodies['PATCH /api/v1/notes/note-1'],
        containsPair('revision', 1),
      );
      expect(host.active.first['revision'], 2);
      expect(find.text('Give me one sentence.'), findsOneWidget);
      expect(find.text('The team will review onboarding.'), findsNWidgets(2));
      expect(find.textContaining('Launch review'), findsOneWidget);
      await tap(tester, find.text('Collapse answer'));
      expect(find.text('Give me one sentence.'), findsNothing);
      await tap(tester, find.text('To-dos'));
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );
      expect(host.savedChecks.containsKey(('note-1', 2)), isFalse);
    },
  );

  testWidgets(
    'naming a segment returns to the same transcript without selecting that speaker',
    (tester) async {
      final host = _NoteFlowHost();
      await openNotes(tester, host);
      await tap(tester, find.text('Source'));
      await tap(tester, find.byKey(const ValueKey('source-person-s2')));
      await tester.enterText(
        find.byKey(const ValueKey('source-speaker-name')),
        'R. Smith',
      );
      await tap(tester, find.text('Save'));
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('R. Smith'), findsOneWidget);
      expect(find.text('Alex'), findsOneWidget);
      expect(object(host.preferences['aliases'])['B'], 'R. Smith');
    },
  );

  testWidgets(
    'search and speaker selection follow the displayed transcript while the paused cursor stays fixed',
    (tester) async {
      final host = _SourceHost();
      await openNotes(tester, host);
      await tap(tester, find.text('Source'));
      expect(find.text('Original text'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('source-time-s2')));
      await tap(tester, find.text('Speakers'));
      await tap(tester, find.text('Alex').last);
      final input = find.byKey(const ValueKey('transcript-search'));
      await tester.enterText(input, 'UM');
      await tester.pumpAndSettle();
      final inputContext = tester.element(
        find.descendant(of: input, matching: find.byType(EditableText)),
      );
      expect(
        InputDecorator.containerOf(inputContext)!.size.height,
        inInclusiveRange(43.0, 48.0),
      );
      expect(find.text('1 matching segment'), findsOneWidget);
      expect(
        find.textContaining('pack samples', findRichText: true),
        findsOneWidget,
      );
      await version(tester, 'Cleaned-up text');
      expect(find.text('No matching segments.'), findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 12000);
      await tap(tester, find.byTooltip('Clear search'));
      expect(find.text('Pack samples.'), findsOneWidget);
      expect(find.text('Label the box.'), findsNothing);
      await version(tester, 'Original text');
      expect(find.text('Um, pack samples, samples.'), findsOneWidget);
      expect(host.playbackCalls, [(PlaybackAction.seek, 'record-1', 12000)]);
      host.cleaned = false;
      await version(tester, 'Cleaned-up text');
      expect(
        find.text('Cleaned-up text is not available yet.'),
        findsOneWidget,
      );
      expect(find.text('Um, pack samples, samples.'), findsNothing);
      await tap(tester, find.byTooltip('Share recording'));
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'Copy transcript'))
            .enabled,
        isFalse,
      );
    },
  );
  testWidgets(
    'a note checklist saves only the checkmark and restores it when reopened',
    (tester) async {
      final host = _SourceHost();
      await openNotes(tester, host);
      await tap(tester, find.text('To-dos'));
      await tap(tester, find.byType(CheckboxListTile));
      expect(host.checks, {0});
      await tap(tester, find.text('Note summary'));
      await tap(tester, find.text('To-dos'));
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );
      await tap(tester, find.byType(CheckboxListTile));
      expect(host.checks, isEmpty);
      expect(host.requests.where((p) => p.startsWith('POST ')), isEmpty);
    },
  );

  for (final mode in ['light', 'dark', 'large']) {
    testWidgets(
      'note and source layout through shared Flutter navigation $mode',
      (tester) async {
        final wide = mode != 'large', boundary = GlobalKey();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(wide ? 390 : 360, 844);
        addTearDown(tester.view.reset);
        final host = _SourceHost()..state = reviewState();
        final model = TenoModel(host: host, webExperience: true)
          ..changed(host.state)
          ..personalCore = true;
        addTearDown(model.dispose);
        for (final entry in {
          'Inter': 'assets/fonts/InterVariable.ttf',
          'NotoSansSC': 'assets/fonts/NotoSansSC-Regular.ttf',
          'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
        }.entries) {
          await (FontLoader(
            entry.key,
          )..addFont(rootBundle.load(entry.value))).load();
        }
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: personalTheme(mode == 'dark', webExperience: true),
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (ctx, child) => MediaQuery(
                data: MediaQuery.of(
                  ctx,
                ).copyWith(textScaler: TextScaler.linear(wide ? 1 : 1.5)),
                child: child!,
              ),
              home: PersonalRecordingPage(model, 'record-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> capture(String name) async {
          expect(tester.takeException(), isNull);
          final dir = Platform.environment['TENO_NOTE_SOURCE_SCREENSHOTS'];
          if (dir == null) return;
          await tester.runAsync(() async {
            final render =
                boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await render.toImage(pixelRatio: 1.5);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await Directory(dir).create(recursive: true);
            await File(
              '$dir/$name-$mode.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        await capture('note');
        await tap(tester, find.text('来源'));
        expect(find.text('原稿'), findsOneWidget);
        await capture('source');
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
