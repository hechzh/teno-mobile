import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core/model.dart';
import '../lib/core/note_text.dart';
import '../lib/features/note_inline_operations.dart';
import 'fixtures.dart';

class _Host extends FixtureHost {
  int revision = 2;
  bool cited = true, loseWrite = false;
  String body = 'Original summary';
  final posts = <(String, Json)>[];
  Completer<void>? waitForJob;

  Json note() => {
    'id': 'n',
    'revision': revision,
    'data': {'body': body},
  };

  @override
  Future<String> request(String method, String path, String? jsonBody) async {
    final value = object(jsonBody == null ? null : jsonDecode(jsonBody));
    if (method != 'GET') posts.add((path, value));
    if (path == '/api/v1/notes') return jsonEncode({'id': 'typed', ...value});
    if (path == '/api/v1/personal/chats') return '{"id":"chat"}';
    if (path == '/api/v1/personal/chats/chat/messages' && method == 'POST')
      return '{"id":"job"}';
    if (path == '/api/v1/jobs/job') {
      await waitForJob?.future;
      return '{"status":"completed","result":{"resource_id":"answer"}}';
    }
    if (path == '/api/v1/personal/chats/chat/messages')
      return jsonEncode({
        'items': [
          {
            'id': 'previous',
            'data': {'answer': 'Wrong response'},
          },
          {
            'id': 'answer',
            'data': {
              'answer': 'Revised summary',
              'citations': cited
                  ? [
                      {'source_id': 's'},
                    ]
                  : [],
            },
          },
        ],
      });
    if (path == '/api/v1/notes/n') {
      if (method == 'PATCH') {
        expect(value, {
          'revision': revision,
          'body': 'Revised summary',
          'body_scope': 'complete',
        });
        revision++;
        body = text(value['body']);
        if (loseWrite) {
          loseWrite = false;
          throw StateError('Reply interrupted');
        }
      }
      return jsonEncode(note());
    }
    throw StateError('Unexpected request: $method $path');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Host host;
  late TenoModel model;
  late RecordingNoteConversation conversation;
  const selected = {'id': 'n', 'revision': 2};
  Future<Json> send({bool rewrite = false}) => conversation.send(
    model: model,
    note: selected,
    prompt: 'List the decisions.',
    rewrite: rewrite,
    isCurrent: () => true,
  );
  setUp(() {
    host = _Host();
    model = TenoModel(host: host, webExperience: true)..runtime = host.state;
    conversation = RecordingNoteConversation();
  });
  tearDown(() => model.dispose());

  test(
    'copying or editing a summary preserves every displayed chapter separately from the checklist',
    () {
      final note = <String, dynamic>{
        'schema_version': 'personal-notes-v2',
        'output_language': 'zh-CN',
        'summary': '导语',
        'chapters': [
          {'title': '第一章', 'body': '段落甲'},
          {'title': '第二章', 'body': '段落乙'},
        ],
        'action_items': [
          {'title': '待办甲'},
        ],
      };
      const summary = '导语\n\n第一章\n段落甲\n\n第二章\n段落乙';
      expect(recordingSummaryText(note, keyPointsHeading: '要点'), summary);
      expect(editableNoteText(note), '$summary\n\n行动项\n• 待办甲');
      expect(
        recordingSummaryText({
          ...note,
          'body': summary,
        }, keyPointsHeading: '要点'),
        summary,
      );
    },
  );

  test('manual writing posts only note fields', () async {
    final note = await createRecordingTextNote(
      model,
      recordingId: 'r',
      title: '  Title  ',
      body: 'Text',
      folderId: 'f',
    );
    expect(note['id'], 'typed');
    expect(host.posts.single.$1, '/api/v1/notes');
    expect(host.posts.single.$2, {
      'recording_id': 'r',
      'title': 'Title',
      'body': 'Text',
      'folder_id': 'f',
    });
  });
  test(
    'a plain question displays the matching cited reply without editing',
    () async {
      expect((await send())['answer'], 'Revised summary');
      expect(host.revision, 2);
      expect(host.posts.first.$2['contexts'], [
        {'type': 'note', 'id': 'n', 'revision': 2, 'include_source': true},
      ]);
      expect(host.posts.last.$2['question'], 'List the decisions.');
    },
  );
  test(
    'rewrite applies exactly once after an interrupted save reply',
    () async {
      host.loseWrite = true;
      await expectLater(send(rewrite: true), throwsStateError);
      final result = await send(rewrite: true);
      expect(object(result['saved_note'])['revision'], 3);
      expect(host.posts.where((p) => p.$1.endsWith('/messages')), hasLength(1));
      expect(host.posts.where((p) => p.$1 == '/api/v1/notes/n'), hasLength(1));
      expect(
        host.posts.firstWhere((p) => p.$1.endsWith('/messages')).$2['question'],
        endsWith('List the decisions.'),
      );
    },
  );
  test(
    'absent evidence or a newer revision preserves the saved note',
    () async {
      host.cited = false;
      expect((await send(rewrite: true)).containsKey('saved_note'), isFalse);
      host.cited = true;
      host.revision = 4;
      await expectLater(send(rewrite: true), throwsStateError);
      expect(host.body, 'Original summary');
    },
  );
  test(
    'disposal or a changed note while a question runs prevents a write',
    () async {
      host.waitForJob = Completer<void>();
      final first = send(rewrite: true);
      expect(identical(first, send(rewrite: true)), isTrue);
      await Future<void>.delayed(Duration.zero);
      conversation.reset();
      final stopped = expectLater(first, throwsStateError);
      host.waitForJob!.complete();
      await stopped;
      expect(host.revision, 2);
    },
  );
}
