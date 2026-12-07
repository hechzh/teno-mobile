part of 'personal_recording.dart';

/// Renders the matching text without modifying the selected transcript.
TextSpan _highlightTranscript(
  BuildContext context,
  String value,
  RegExp query,
) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final highlight = dark ? const Color(0xff615728) : const Color(0xffeadf9d);
  final children = <InlineSpan>[];
  var end = 0;
  for (final match in query.allMatches(value)) {
    children.add(TextSpan(text: value.substring(end, match.start)));
    children.add(
      TextSpan(
        text: value.substring(match.start, match.end),
        style: TextStyle(
          backgroundColor: highlight,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
    end = match.end;
  }
  children.add(TextSpan(text: value.substring(end)));
  return TextSpan(children: children);
}

class _RecordingTemplateForm extends StatefulWidget {
  const _RecordingTemplateForm(this.model, this.isCurrent);
  final TenoModel model;
  final bool Function() isCurrent;
  @override
  State<_RecordingTemplateForm> createState() => _RecordingTemplateFormState();
}

class _RecordingTemplateFormState extends State<_RecordingTemplateForm> {
  String name = '', prompt = '';
  bool busy = false;

  Future<void> save() => perform(context, () async {
    if (busy || !widget.isCurrent()) return;
    setState(() => busy = true);
    try {
      final created = await widget.model.api('POST', '/api/v1/templates', {
        'title': name.trim(),
        'prompt': prompt.trim(),
        'category': 'General',
      });
      if (mounted && widget.isCurrent()) Navigator.pop(context, created);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 12),
      const UiText('Template name'),
      const SizedBox(height: 8),
      TextField(
        decoration: const InputDecoration(hint: UiText('Meeting recap')),
        onChanged: (v) => setState(() => name = v),
      ),
      const SizedBox(height: 20),
      const UiText('Summary instructions'),
      const SizedBox(height: 8),
      SizedBox(
        height: 180,
        child: TextField(
          expands: true,
          maxLines: null,
          textAlignVertical: TextAlignVertical.top,
          decoration: const InputDecoration(
            hint: UiText('How should this summary be organized?'),
          ),
          onChanged: (v) => setState(() => prompt = v),
        ),
      ),
      const SizedBox(height: 28),
      FilledButton(
        onPressed: busy || name.trim().isEmpty || prompt.trim().isEmpty
            ? null
            : save,
        child: UiText(busy ? 'Saving…' : 'Save'),
      ),
      const RecordingSheetHint(
        'Saved templates are available for other recordings.',
      ),
    ],
  );
}

class _NoteChecklist extends StatefulWidget {
  const _NoteChecklist(this.model, this.note, {required super.key});
  final TenoModel model;
  final Json note;
  @override
  State<_NoteChecklist> createState() => _NoteChecklistState();
}

class _NoteChecklistState extends State<_NoteChecklist> {
  late final String scope = widget.model.runtime!.session.scope;
  late int revision =
      (widget.note['selected_revision'] ?? widget.note['revision'] ?? 1) as int;
  late List<String> items = _tasks(widget.note);
  List<String> _tasks(Json note) =>
      (object(note['data'])['action_items'] as List? ?? [])
          .map(
            (v) =>
                (v is Map
                        ? text(v['title'] ?? v['text'] ?? v['task'])
                        : text(v))
                    .trim(),
          )
          .where((value) => value.isNotEmpty)
          .toList();
  Set<int> checked = {};
  bool busy = true;
  String error = '';
  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  // Plain edits replace generated sections on the server. Checkmarks belong to
  // the generation which produced each task, including after a second edit.
  bool _plainEdit(Json note) {
    final data = object(note['data']);
    return !data.containsKey('schema_version') &&
        !data.containsKey('generation_method') &&
        !data.containsKey('chapters') &&
        data['body'] is String &&
        data['body'] == data['summary'] &&
        data['action_items'] is List &&
        (data['action_items'] as List).isEmpty;
  }

  Future<void> _load() async {
    if (items.isEmpty && revision > 1 && _plainEdit(widget.note)) {
      try {
        final history = await widget.model.list(
          '/api/v1/notes/${widget.note['id']}/versions',
        );
        if (!mounted || widget.model.runtime?.session.scope != scope) return;
        final versions = {
          for (final n in history) n['selected_revision'] ?? n['revision']: n,
        };
        for (var i = revision - 1; i >= 1; i--) {
          final previous = versions[i];
          if (previous == null ||
              previous['id'] != widget.note['id'] ||
              previous['recording_id'] != widget.note['recording_id'] ||
              previous['source_revision'] != widget.note['source_revision'])
            break;
          if (_plainEdit(previous)) continue;
          items = _tasks(previous);
          revision = i;
          break;
        }
      } catch (e) {
        if (mounted)
          setState(() {
            error = TenoModel.friendly(e);
            busy = false;
          });
        return;
      }
    }
    if (items.isEmpty) {
      if (mounted)
        setState(() {
          busy = false;
          error = '';
        });
    } else {
      await sync();
    }
  }

  Future<void> sync({int? index, bool? selected}) async {
    if (widget.model.runtime?.session.scope != scope) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final result = await widget.model.command('note_checklist', {
        'scope': scope,
        'note_id': widget.note['id'],
        'count': items.length,
        'revision': revision,
        if (index != null) 'index': index,
        if (selected != null) 'checked': selected,
      });
      if (!mounted || widget.model.runtime?.session.scope != scope) return;
      setState(
        () => checked = (result['checked'] as List? ?? [])
            .whereType<int>()
            .toSet(),
      );
    } catch (e) {
      if (mounted) setState(() => error = TenoModel.friendly(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty && error.isNotEmpty)
      return ErrorNotice(error, retry: _load);
    if (items.isEmpty && busy)
      return const LinearProgressIndicator(minHeight: 2);
    if (items.isEmpty)
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: UiText('No to-dos in this note.'),
      );
    final hintStyle = TextStyle(
      fontSize: 12,
      height: 1.7,
      letterSpacing: 0,
      color: subtle(context),
    );
    return CheckboxTheme(
      data: CheckboxTheme.of(
        context,
      ).copyWith(visualDensity: const VisualDensity(horizontal: -3.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UiText('Completion is saved on this device.', style: hintStyle),
          const SizedBox(height: 12),
          if (error.isNotEmpty) ErrorNotice(error, retry: sync),
          for (var i = 0; i < items.length; i++) ...[
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              minLeadingWidth: 26,
              horizontalTitleGap: 11,
              minTileHeight: 57,
              checkboxShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(2),
              ),
              side: WidgetStateBorderSide.resolveWith(
                (states) => BorderSide(
                  width: 1,
                  color: states.contains(WidgetState.selected)
                      ? Theme.of(context).colorScheme.primary
                      : subtle(context),
                ),
              ),
              controlAffinity: ListTileControlAffinity.leading,
              value: checked.contains(i),
              title: Text(
                items[i],
                style: TextStyle(
                  fontSize: 15,
                  height: 1.55,
                  letterSpacing: 0,
                  color: checked.contains(i) ? subtle(context) : null,
                  decoration: checked.contains(i)
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              onChanged: busy || error.isNotEmpty
                  ? null
                  : (value) => sync(index: i, selected: value == true),
            ),
            const Divider(height: 1),
          ],
          const SizedBox(height: 12),
          Text(
            context.strings.noteTodoCount(
              checked.where((i) => i >= 0 && i < items.length).length,
              items.length,
            ),
            style: hintStyle,
          ),
        ],
      ),
    );
  }
}

class _RecordingAttachments extends StatefulWidget {
  const _RecordingAttachments(
    this.model,
    this.record,
    this.metadata,
    this.reload,
    this.addAttachment, {
    super.key,
  });
  final TenoModel model;
  final Json record, metadata;
  final Future<void> Function() reload;
  final VoidCallback addAttachment;
  @override
  State<_RecordingAttachments> createState() => _RecordingAttachmentsState();
}

class _RecordingAttachmentsState extends State<_RecordingAttachments> {
  late final String scope = widget.model.runtime!.session.scope;
  late final String id = text(widget.record['id']);
  late Future<List<Json>> legacy = widget.model.list(
    '/api/v1/recordings/$id/attachments',
  );
  late Future<Json>? meeting = _meeting();
  Future<Json>? _meeting() => text(widget.metadata['event_id']).isEmpty
      ? null
      : widget.model.api(
          'GET',
          '/api/v1/events/${widget.metadata['event_id']}',
        );
  @override
  void didUpdateWidget(_RecordingAttachments old) {
    super.didUpdateWidget(old);
    if (old.metadata['event_id'] != widget.metadata['event_id'])
      meeting = _meeting();
  }

  Future<void> linkMeeting() => perform(context, () async {
    final events = <Json>[];
    for (var offset = 0; ; offset += 200) {
      final page = await widget.model.list(
        '/api/v1/events?limit=200&offset=$offset',
      );
      if (!mounted || widget.model.runtime?.session.scope != scope) return;
      events.addAll(page);
      if (page.length < 200) break;
    }
    final current = text(widget.metadata['event_id']);
    if (!mounted) return;
    final titles = <String, int>{};
    String name(Json event) =>
        text(object(event['data'])['title'] ?? event['title']);
    for (final event in events) {
      titles.update(name(event), (count) => count + 1, ifAbsent: () => 1);
    }
    final id = await showRecordingSheet<String>(
      context,
      title: 'Select meeting source',
      layout: RecordingSheetLayout.form,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const RecordingSheetHint('Choose the meeting for this note'),
          for (final event in [
            <String, dynamic>{'id': ''},
            ...events,
          ]) ...[
            Builder(
              builder: (context) {
                final date = coreDate(
                  object(event['data'])['starts_at'],
                  time: true,
                  context: sheet,
                );
                final title = event['id'] == ''
                    ? ui(sheet, 'No linked meeting')
                    : name(event);
                final label = (titles[title] ?? 0) > 1 && date.isNotEmpty
                    ? '$title · $date'
                    : title;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  minLeadingWidth: 16,
                  horizontalTitleGap: 12,
                  minTileHeight: 55,
                  leading: const PrototypeIcon('calendar', size: 16),
                  title: Tooltip(
                    message: event['id'] != '' ? date : '',
                    child: Text(
                      label,
                      style: const TextStyle(fontSize: 15, height: 1.55),
                    ),
                  ),
                  selected: event['id'] == current,
                  selectedColor: Theme.of(sheet).colorScheme.onSurface,
                  onTap: () => Navigator.pop(sheet, text(event['id'])),
                );
              },
            ),
            const Divider(height: 1),
          ],
        ],
      ),
    );
    if (id == null ||
        id == current ||
        !mounted ||
        widget.model.runtime?.session.scope != scope)
      return;
    await widget.model.api(
      'PATCH',
      '/api/v1/recordings/${widget.record['id']}/metadata',
      {'event_id': id.isEmpty ? null : id},
    );
    if (mounted && widget.model.runtime?.session.scope == scope)
      await widget.reload();
  });
  Widget _attachmentRow(
    String icon,
    String title,
    Widget detail,
    String action,
    VoidCallback open,
  ) => InkWell(
    onTap: open,
    child: Container(
      constraints: const BoxConstraints(minHeight: 77),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          PrototypeIcon(icon, size: 16),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                UiText(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.55,
                    letterSpacing: 0,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    letterSpacing: 0,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  child: detail,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: open,
            child: UiText(
              action,
              style: const TextStyle(fontSize: 14, height: 1.55),
            ),
          ),
        ],
      ),
    ),
  );

  bool get _current => mounted && widget.model.runtime?.session.scope == scope;

  Widget _removeButton(
    Json file, {
    bool local = false,
    bool legacyFile = false,
  }) => IconButton(
    tooltip: ui(context, 'Remove attachment'),
    icon: const PrototypeIcon('x', size: 17),
    onPressed: () => perform(context, () async {
      final accepted = await confirm(
        context,
        local
            ? 'Delete local copy?'
            : legacyFile
            ? 'Remove attachment'
            : 'Move this file to Trash?',
        local
            ? 'This file has not been uploaded. Its local copy will be permanently deleted.'
            : legacyFile
            ? 'Remove this attachment from the recording?'
            : text(file['title']),
      );
      if (!accepted || !_current) return;
      if (local) {
        await widget.model.host.deleteLocal(text(file['id']));
        if (!_current) return;
        final state = await widget.model.host.snapshot();
        if (_current) widget.model.changed(state);
      } else if (legacyFile) {
        await widget.model.api(
          'DELETE',
          '/api/v1/recordings/$id/attachments/${file['id']}',
        );
        if (_current)
          setState(
            () => legacy = widget.model.list(
              '/api/v1/recordings/$id/attachments',
            ),
          );
      } else {
        await widget.model.api('POST', '/api/v1/library/batch', {
          'action': 'trash',
          'items': [
            {'type': 'file', 'id': file['id']},
          ],
        });
      }
      if (_current) await widget.reload();
    }),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.model,
    builder: (context, _) {
      if (widget.model.runtime?.session.scope != scope)
        return const SizedBox.shrink();
      final saved = rows(widget.metadata['photos']);
      final drafts = jsonRows(widget.model.runtime!.draftsJson)
          .where(
            (v) => v['recording_id_parent'] == id && text(v['file_id']).isEmpty,
          )
          .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _attachmentRow(
            'calendar-plus',
            'Meeting source',
            meeting == null
                ? const UiText('Choose the meeting for this note')
                : FutureBuilder<Json>(
                    future: meeting,
                    builder: (context, snapshot) => snapshot.hasError
                        ? ErrorNotice(TenoModel.friendly(snapshot.error!))
                        : Text(text(object(snapshot.data?['data'])['title'])),
                  ),
            'Select',
            linkMeeting,
          ),
          const Divider(height: 1),
          _attachmentRow(
            'paperclip',
            'Files',
            const UiText('Add a file or photo'),
            'Add',
            widget.addAttachment,
          ),
          const Divider(height: 1),
          for (final file in saved)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const PrototypeIcon('file-text', size: 19),
              title: Text(text(file['title'])),
              subtitle: file['size'] is num
                  ? Text('${((file['size'] as num) / 1024).ceil()} KB')
                  : null,
              trailing: _removeButton(file),
              onTap: () => push(
                context,
                PersonalFilePage(widget.model, text(file['id'])),
              ),
            ),
          for (final file in drafts)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const PrototypeIcon('file-text', size: 19),
              title: Text(text(file['title'])),
              trailing:
                  file['status'] == 'local' && text(file['file_id']).isEmpty
                  ? _removeButton(file, local: true)
                  : null,
              subtitle: UiText(
                file['status'] == 'local' && widget.model.webExperience
                    ? 'Saved in this browser'
                    : recordingStatus(file['status']),
              ),
              onTap: () async {
                await push(
                  context,
                  PersonalLocalPage(widget.model, text(file['id'])),
                );
                if (mounted && widget.model.runtime?.session.scope == scope)
                  await widget.reload();
              },
            ),
          FutureBuilder<List<Json>>(
            future: legacy,
            builder: (ctx, snapshot) {
              if (snapshot.hasError)
                return ErrorNotice(
                  TenoModel.friendly(snapshot.error!),
                  retry: () async {
                    setState(
                      () => legacy = widget.model.list(
                        '/api/v1/recordings/$id/attachments',
                      ),
                    );
                  },
                );
              if (!snapshot.hasData)
                return const LinearProgressIndicator(minHeight: 2);
              final attached = snapshot.data!;
              return Column(
                children: [
                  for (final item in attached)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      leading: const PrototypeIcon('file-text', size: 19),
                      title: Text(text(object(item['data'])['title'])),
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: _removeButton(item, legacyFile: true),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SelectableText(
                            text(object(item['data'])['content']),
                          ),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      );
    },
  );
}
