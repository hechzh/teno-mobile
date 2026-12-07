import '../core/model.dart';

/// A typed note uses the ordinary note endpoint, without starting an AI job.
Future<Json> createRecordingTextNote(
  TenoModel model, {
  required String recordingId,
  required String title,
  required String body,
  String? folderId,
}) {
  return model.api('POST', '/api/v1/notes', {
    'recording_id': recordingId,
    'title': title.trim().isEmpty
        ? (model.outputLanguage == 'zh-CN' ? '未命名笔记' : 'Untitled note')
        : title.trim(),
    'body': body,
    if (folderId != null && folderId.isNotEmpty) 'folder_id': folderId,
  });
}

class _NoteQuestion {
  _NoteQuestion(this.prompt, this.rewrite, this.language);
  final String prompt;
  final bool rewrite;
  final String language;
  final String clientId = requestId();
  String jobId = '';
}

/// Owns the conversation for one displayed note revision.
/// A retry resumes its message/job. The public history response rechecks citations.
class RecordingNoteConversation {
  (String, String, int)? _context;
  int _generation = 0;
  String _chatId = '';
  _NoteQuestion? _pending;
  Future<Json>? _running;

  void reset() {
    _generation++;
    _context = null;
    _chatId = '';
    _pending = null;
    _running = null;
  }

  Future<Json> send({
    required TenoModel model,
    required Json note,
    required String prompt,
    required bool rewrite,
    required bool Function() isCurrent,
  }) {
    final owner = model.runtime?.session.scope ?? '';
    final id = text(note['id']);
    final revision = (note['selected_revision'] ?? note['revision']) as int?;
    if (!isCurrent() ||
        owner.isEmpty ||
        id.isEmpty ||
        revision == null ||
        prompt.trim().isEmpty ||
        prompt.runes.length > (rewrite ? 9760 : 10000)) {
      throw StateError('The note or question is unavailable.');
    }
    final context = (owner, id, revision);
    if (_context != context) {
      reset();
      _context = context;
    }
    final prior = _pending;
    final same =
        prior != null &&
        prior.prompt == prompt &&
        prior.rewrite == rewrite &&
        prior.language == model.outputLanguage;
    if (_running case final active?) {
      if (same) return active;
      throw StateError('A question is still in progress.');
    }
    final question = same
        ? prior
        : _NoteQuestion(prompt, rewrite, model.outputLanguage);
    _pending = question;
    final generation = _generation;
    void check() {
      if (_generation != generation ||
          !isCurrent() ||
          model.runtime?.session.scope != owner) {
        throw StateError('The selected note changed.');
      }
    }

    final future = _answer(model, id, revision, question, check)
        .then((value) {
          if (_generation == generation) _pending = null;
          return value;
        })
        .whenComplete(() {
          if (_generation == generation) _running = null;
        });
    _running = future;
    return future;
  }

  Future<Json> _answer(
    TenoModel model,
    String id,
    int revision,
    _NoteQuestion question,
    void Function() check,
  ) async {
    check();
    if (_chatId.isEmpty) {
      final chat = await model.api('POST', '/api/v1/personal/chats', {
        'title': question.prompt.runes.take(80).map(String.fromCharCode).join(),
        'contexts': [
          {
            'type': 'note',
            'id': id,
            'revision': revision,
            'include_source': true,
          },
        ],
        'scope': {'mode': 'current'},
      });
      check();
      _chatId = text(chat['id']);
      if (_chatId.isEmpty) throw StateError('Conversation is unavailable.');
    }
    final messages = '/api/v1/personal/chats/$_chatId/messages';
    if (question.jobId.isEmpty) {
      final instructions = question.language == 'zh-CN'
          ? '按以下要求重写当前笔记的摘要。直接给出完整的新摘要，依据所选笔记与原文中的事实。'
          : 'Rewrite the summary of the selected note using the request below. Return the complete revised summary, grounded in the note and its source.';
      final submitted = await model.api('POST', messages, {
        'question': question.rewrite
            ? '$instructions\n\n${question.prompt}'
            : question.prompt,
        'client_id': question.clientId,
        'output_language': question.language,
      });
      check();
      question.jobId = text(submitted['id']);
      if (question.jobId.isEmpty) throw StateError('Answer is unavailable.');
    }
    late Json job;
    while (true) {
      check();
      job = await model.api('GET', '/api/v1/jobs/${question.jobId}');
      check();
      final status = job['status'];
      if (status == 'completed') break;
      if (const {'failed', 'cancelled', 'canceled'}.contains(status)) {
        _pending = null;
        final error = text(object(job['error'])['message']);
        throw StateError(
          error.isEmpty ? 'Could not answer this question.' : error,
        );
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    final expected = text(object(job['result'])['resource_id']);
    final history = await model.api('GET', messages);
    check();
    final row = rows(history['items'])
        .where(
          (m) => expected.isNotEmpty
              ? m['id'] == expected
              : object(m['data'])['source_job_id'] == question.jobId,
        )
        .firstOrNull;
    if (row == null) throw StateError('Answer is unavailable.');
    final answer = object(row['data']);
    final body = text(answer['answer']).trim();
    if (body.isEmpty) throw StateError('Answer is unavailable.');
    if (!question.rewrite) return answer;

    // An insufficient-evidence reply is useful to read, but cannot become
    // the new contents of a note. Keep its original version in that case.
    if (answer['sources_unavailable'] == true ||
        rows(answer['citations']).isEmpty) {
      return answer;
    }
    final endpoint = '/api/v1/notes/$id';
    final latest = await model.api('GET', endpoint);
    check();
    final version = latest['revision'];
    if (version != revision) {
      // Recover a successful write whose reply was interrupted.
      if (version == revision + 1 &&
          text(object(latest['data'])['body']) == body) {
        return {...answer, 'saved_note': latest};
      }
      throw StateError('REVISION_CONFLICT: Reload this note before saving.');
    }
    final updated = await model.api('PATCH', endpoint, {
      'revision': revision,
      'body': body,
      'body_scope': 'complete',
    });
    check();
    return {...answer, 'saved_note': updated};
  }
}
