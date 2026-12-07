import '../core/note_text.dart';
export '../core/note_text.dart';
import '../l10n/ui_strings.dart';
import 'package:flutter/material.dart';
import '../core/model.dart';
import '../ui/widgets.dart';
import '../ui/personal_widgets.dart';
import '../ui/prototype_icon.dart';
import 'personal_actions.dart';
import 'routes/personal_ask.dart';
import 'generation_options.dart';
import 'template_examples.dart';
import 'recording_sheet.dart';
import 'note_inline_operations.dart';
import 'routes/personal_mcp.dart';

class PersonalNotePage extends StatefulWidget {
  const PersonalNotePage(
    this.model,
    this.id, {
    super.key,
    this.initialRevision,
  });
  final TenoModel model;
  final String id;
  final int? initialRevision;
  @override
  State<PersonalNotePage> createState() => _PersonalNotePageState();
}

class _PersonalNotePageState extends State<PersonalNotePage> {
  late int? revision = widget.initialRevision;
  int? displayedRevision;
  @override
  Widget build(BuildContext context) => CoreFrame(
    title: 'Note',
    actions: [
      CoreAction(
        Icons.ios_share_outlined,
        'Share',
        () => personalShare(context, widget.model, {
          'id': widget.id,
          'type': 'note',
          if (displayedRevision != null) 'note_revision': displayedRevision,
        }),
      ),
      PopupMenuButton<String>(
        tooltip: ui(context, 'Note options'),
        icon: const Icon(Icons.more_horiz),
        onSelected: (value) => perform(context, () async {
          if (value == 'mcp') {
            await push(
              context,
              McpCreatePage(
                widget.model,
                initial: [
                  {
                    'type': 'note',
                    'id': widget.id,
                    if (revision != null) 'revision': revision,
                  },
                ],
              ),
            );
            return;
          }
          final note = await widget.model.api(
            'GET',
            '/api/v1/notes/${widget.id}${value == 'export' && displayedRevision != null ? '?revision=$displayedRevision' : ''}',
          );
          if (!context.mounted) return;
          if (value == 'edit') {
            await push(context, PersonalNoteEditor(widget.model, note: note));
            if (mounted) setState(() => revision = null);
          } else if (value == 'export')
            await personalExport(context, widget.model, {
              'id': widget.id,
              'type': 'note',
              ...note,
              'note_revision':
                  revision ?? note['selected_revision'] ?? note['revision'],
            });
          else if (value == 'versions') {
            final values = await widget.model.list(
              '/api/v1/notes/${widget.id}/versions',
            );
            if (!context.mounted) return;
            final chosen = await showModalBottomSheet<int>(
              context: context,
              builder: (sheet) => SafeArea(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final v in values)
                      ListTile(
                        title: Text(
                          'Version ${v['selected_revision'] ?? v['revision']}',
                        ),
                        subtitle: Text(dateLabel(v['updated_at'])),
                        onTap: () => Navigator.pop(
                          sheet,
                          (v['selected_revision'] ?? v['revision']) as int,
                        ),
                      ),
                  ],
                ),
              ),
            );
            if (chosen != null && mounted) setState(() => revision = chosen);
          } else if (value == 'regenerate' || value == 'another') {
            final options = await chooseGenerationOptions(
              context,
              widget.model,
            );
            if (options == null || !context.mounted) return;
            final rec = text(note['recording_id']);
            List<Json> sources = [];
            if (value == 'another' && rec.isEmpty) {
              for (final source in rows(object(note['data'])['sources'])) {
                final type = text(source['type']);
                final id = text(
                  source['file_id'] ??
                      source['note_id'] ??
                      source['recording_id'],
                );
                if (id.isNotEmpty &&
                    !sources.any((s) => s['id'] == id && s['type'] == type))
                  sources.add({'type': type, 'id': id});
              }
              if (sources.isEmpty) {
                sources =
                    await push<List<Json>>(
                      context,
                      PersonalContextPicker(widget.model, const []),
                    ) ??
                    [];
                if (sources.isEmpty || !context.mounted) return;
              }
            }
            final job = await widget.model.api(
              'POST',
              value == 'regenerate'
                  ? '/api/v1/notes/${widget.id}/regenerate'
                  : rec.isEmpty
                  ? '/api/v1/notes/generate'
                  : '/api/v1/recordings/$rec/notes',
              {
                'client_id': requestId(),
                if (value == 'regenerate')
                  'template_origin': options['template_id'] == '@default'
                      ? 'account'
                      : 'selection',
                if (value == 'regenerate') 'base_revision': note['revision'],
                if (value == 'another' && rec.isEmpty) 'contexts': sources,
                ...options,
              },
            );
            if (context.mounted)
              await push(context, PersonalJobPage(widget.model, job));
            if (mounted) setState(() => revision = null);
          }
        }),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: UiText('Edit')),
          PopupMenuItem(value: 'versions', child: UiText('Version history')),
          PopupMenuItem(
            value: 'another',
            child: UiText('Generate with another template'),
          ),
          PopupMenuItem(value: 'regenerate', child: UiText('Regenerate')),
          PopupMenuItem(value: 'export', child: UiText('Export as')),
          PopupMenuItem(value: 'mcp', child: UiText('Connect Codex')),
        ],
      ),
    ],
    child: CoreLoad(
      key: ValueKey('${widget.id}:$revision'),
      load: () => widget.model.api(
        'GET',
        '/api/v1/notes/${widget.id}${revision == null ? '' : '?revision=$revision'}',
      ),
      builder: (context, note, reload) {
        displayedRevision =
            (note['selected_revision'] ?? note['revision']) as int?;
        return ListView(
          padding: const EdgeInsets.all(21),
          children: [
            Text(
              text(note['title']),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Text(
              dateLabel(note['created_at']),
              style: TextStyle(fontSize: 12, color: subtle(context)),
            ),
            if (note['stale'] == true)
              const ErrorNotice(
                'The source transcript has changed. This note retains its earlier version.',
              ),
            NoteContent(note, widget.model),
            TextButton.icon(
              onPressed: () => push(
                context,
                PersonalChatPage(
                  widget.model,
                  initial: [
                    {
                      'type': 'note',
                      'id': widget.id,
                      'revision': note['selected_revision'] ?? note['revision'],
                      'include_source': true,
                    },
                  ],
                ),
              ),
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const UiText('Ask this note'),
            ),
          ],
        );
      },
    ),
  );
}

class NoteContent extends StatelessWidget {
  const NoteContent(this.note, this.model, {super.key});
  final Json note;
  final TenoModel model;
  @override
  Widget build(BuildContext context) {
    final data = object(note['data']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 20),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                text(data['template_title']).isEmpty
                    ? 'NOTES'
                    : text(data['template_title']).toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.4,
                  color: subtle(context),
                ),
              ),
              if (noteGenerationLabel(data).isNotEmpty)
                Text(noteGenerationLabel(data)),
              const SizedBox(height: 12),
              Text(
                text(note['title']),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final value in (data['key_points'] as List? ?? []).take(
                    3,
                  ))
                    Container(
                      width: 130,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        text(value),
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        if ((data['generation_warnings'] as List? ?? []).isNotEmpty)
          const UiText(
            'Some content needs verification. Open the note for details.',
          ),
        if (data['schema_version'] == 'personal-notes-v2' &&
            text(data['summary']).isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: SelectableText(text(data['summary'])),
          ),
        SelectableText(
          text(data['body']).isNotEmpty
              ? text(data['body'])
              : text(data['summary']),
          style: const TextStyle(fontSize: 15, height: 1.75),
        ),
        if ((data['key_points'] as List? ?? []).isNotEmpty) ...[
          heading('Key points'),
          for (final point in data['key_points'])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('•  ${text(point)}'),
            ),
        ],
        if ((data['action_items'] as List? ?? []).isNotEmpty) ...[
          heading('Next steps'),
          for (final value in data['action_items'])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '•  ${value is Map ? text(value['title'] ?? value['text']) : text(value)}',
              ),
            ),
        ],
        if (rows(data['sources']).isNotEmpty) ...[
          heading('Sources'),
          for (final source in rows(data['sources']))
            TextButton.icon(
              onPressed: () => openPersonalItem(context, model, {
                'id':
                    source['recording_id'] ??
                    source['file_id'] ??
                    source['note_id'],
                'type': source['type'],
                'title': source['title'],
              }, source),
              icon: const Icon(Icons.link, size: 17),
              label: Text(
                source['page'] != null
                    ? context.strings.pageNumber(text(source['page']))
                    : '${text(source['title'])} · ${duration(source['start_ms'])}',
              ),
            ),
        ],
      ],
    );
  }
}

class PersonalNoteEditor extends StatefulWidget {
  const PersonalNoteEditor(
    this.model, {
    super.key,
    this.note,
    this.folderId,
    this.initialBody,
    this.recordingId,
    this.isCurrent,
    this.sheet = false,
  });
  final bool sheet;
  final TenoModel model;
  final Json? note;
  final String? folderId, initialBody, recordingId;
  final bool Function()? isCurrent;
  @override
  State<PersonalNoteEditor> createState() => _PersonalNoteEditorState();
}

class _PersonalNoteEditorState extends State<PersonalNoteEditor> {
  late final title = TextEditingController(text: text(widget.note?['title']));
  late final body = TextEditingController(
    text: widget.initialBody ?? editableNoteText(object(widget.note?['data'])),
  );
  bool busy = false;
  late final String? owner = widget.model.runtime?.session.scope;

  bool get current =>
      mounted &&
      widget.model.runtime?.session.scope == owner &&
      (widget.isCurrent?.call() ?? true);

  Future<void> save() => perform(context, () async {
    if (busy || !current) return;
    setState(() => busy = true);
    try {
      final value = body.text;
      final note = widget.note;
      final recordingId = widget.recordingId;
      final Json saved;
      if (recordingId != null && note == null) {
        final firstLine = value.trim().split(RegExp(r'[\r\n]')).first.trim();
        saved = await createRecordingTextNote(
          widget.model,
          recordingId: recordingId,
          title: String.fromCharCodes(firstLine.runes.take(120)),
          body: value,
          folderId: widget.folderId,
        );
      } else {
        saved = await widget.model.api(
          note == null ? 'POST' : 'PATCH',
          '/api/v1/notes${note == null ? '' : '/${note['id']}'}',
          {
            'title': title.text.trim().isEmpty
                ? ui(context, 'Untitled note')
                : title.text.trim(),
            'body': value,
            if (object(note?['data'])['schema_version'] == 'personal-notes-v2')
              'body_scope': 'complete',
            if (widget.folderId != null) 'folder_id': widget.folderId,
            if (note != null) 'revision': note['revision'],
          },
        );
      }
      if (mounted && current) Navigator.pop(context, saved);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  });

  @override
  Widget build(BuildContext context) {
    if (widget.recordingId != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          const UiText('Note body', style: TextStyle(fontSize: 14)),
          const SizedBox(height: 8),
          SizedBox(
            height: 180,
            child: TextField(
              controller: body,
              key: const ValueKey('recording-note-body'),
              expands: true,
              maxLines: null,
              textAlignVertical: TextAlignVertical.top,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hint: UiText('Write your note…'),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              RecordingSheetSecondary(
                'Cancel',
                onPressed: busy ? null : () => Navigator.pop(context),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: busy || body.text.trim().isEmpty ? null : save,
                  child: UiText(busy ? 'Saving…' : 'Save'),
                ),
              ),
            ],
          ),
        ],
      );
    }
    return CoreFrame(
      sheet: widget.sheet,
      title: widget.note == null ? 'New note' : 'Edit note',
      bottom: FilledButton(
        onPressed: busy ? null : save,
        child: UiText(busy ? 'Saving…' : 'Save'),
      ),
      child: ListView(
        padding: const EdgeInsets.all(21),
        children: [
          TextField(
            controller: title,
            decoration: const InputDecoration(hint: UiText('Title')),
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: body,
            minLines: widget.sheet ? 5 : 15,
            maxLines: null,
            decoration: const InputDecoration(hint: UiText('Write your note…')),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }
}

String templateDisplayText(BuildContext context, Json item, String field) {
  final original = text(item[field]);
  // Custom names/instructions are user content, even when they match a UI label.
  if (item['recommended'] != true) return original;
  if (Localizations.localeOf(context).languageCode == 'zh') {
    final translated = text(item['${field}_zh']);
    if (translated.isNotEmpty) return translated;
  }
  return ui(context, original);
}

String templateCategory(BuildContext context, String value) {
  if (Localizations.localeOf(context).languageCode != 'zh') return value;
  return const {
        'General': '通用',
        'Meeting': '会议',
        'Interview': '访谈',
        'Learning': '学习',
        'Inspiration': '灵感',
      }[value] ??
      value;
}

class PersonalTemplatePicker extends StatefulWidget {
  const PersonalTemplatePicker(
    this.model, {
    super.key,
    this.allowTranscript = false,
    this.initial,
    this.actionLabel = 'Use this template',
    this.onOutputLanguage,
    this.onStyleSelected,
  });
  final TenoModel model;
  final bool allowTranscript;
  final String? initial;
  final String actionLabel;
  final ValueChanged<String?>? onOutputLanguage;
  final void Function(String id, String name)? onStyleSelected;
  @override
  State<PersonalTemplatePicker> createState() => _PersonalTemplatePickerState();
}

class _PersonalTemplatePickerState extends State<PersonalTemplatePicker> {
  List<Json> templates = [];
  String error = '', query = '';
  bool loading = true, searching = false;
  String? selected, outputLanguage;
  final _styleSearch = TextEditingController();
  bool get recordingStyle => widget.onStyleSelected != null;
  late final String? owner = widget.model.runtime?.session.scope;

  @override
  void initState() {
    super.initState();
    selected = widget.initial;
    load();
  }

  @override
  void dispose() {
    _styleSearch.dispose();
    super.dispose();
  }

  List<String> get recentIds =>
      (widget.model.personalSettings['recent_templates'] as List? ?? [])
          .map(text)
          .toList();

  Future<void> load() async {
    try {
      final data = await widget.model.list('/api/v1/personal/templates');
      if (!mounted || widget.model.runtime?.session.scope != owner) return;
      setState(() {
        templates = data;
        error = '';
        if (recordingStyle) {
          final exists = data.any((item) => item['id'] == selected);
          if (!exists) selected = '@default';
          return;
        }
        if (selected == null || selected == '@default') {
          selected = widget.model.defaultNoteTemplate;
        }
        final available = data.map((item) => text(item['id'])).toSet();
        if (!available.contains(selected)) {
          selected = available.contains(widget.model.defaultNoteTemplate)
              ? widget.model.defaultNoteTemplate
              : recentIds.where(available.contains).firstOrNull;
        }
      });
    } catch (e) {
      if (mounted) setState(() => error = TenoModel.friendly(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  bool matches(Json item) {
    final value = query.toLowerCase();
    if (value.isEmpty) return true;
    return [
      templateDisplayText(context, item, 'title'),
      templateDisplayText(context, item, 'description'),
      templateCategory(context, text(item['category'])),
    ].join(' ').toLowerCase().contains(value);
  }

  List<Json> get favorites => [
    for (final item in templates)
      if (item['favorite'] == true && matches(item)) item,
  ];

  List<Json> get recent => [
    for (final id in recentIds)
      for (final item in templates)
        if (text(item['id']) == id && matches(item)) item,
  ];

  List<Json> get all => [
    for (final item in templates)
      if (matches(item)) item,
  ];

  Future<void> apply() async {
    final id = selected;
    if (id == null ||
        id.isEmpty ||
        widget.model.runtime?.session.scope != owner)
      return;
    if (recordingStyle) {
      Navigator.pop(context, id);
      return;
    }
    final next = [
      id,
      ...recentIds.where((value) => value != id),
    ].take(20).toList();
    await widget.model.updatePersonal({'recent_templates': next});
    if (mounted) Navigator.pop(context, id);
  }

  Widget pill(String text, {bool accent = false}) => Container(
    margin: const EdgeInsets.only(right: 6),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: accent
          ? Theme.of(context).colorScheme.secondaryContainer
          : Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11,
        color: accent
            ? Theme.of(context).colorScheme.onSecondaryContainer
            : subtle(context),
      ),
    ),
  );

  Widget card(Json item, {bool lastUsed = false}) {
    final id = text(item['id']);
    final chosen = selected == id;
    final author = item['recommended'] == true
        ? 'Teno'
        : (text(item['author']).isEmpty
              ? ui(context, 'Custom template')
              : text(item['author']));
    return InkWell(
      onTap: () => setState(() => selected = id),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: chosen
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.outlineVariant,
            width: chosen ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              switch (text(item['category'])) {
                'Meeting' => Icons.people_outline,
                'Interview' => Icons.question_answer_outlined,
                'Learning' => Icons.school_outlined,
                'Inspiration' => Icons.lightbulb_outline,
                _ => Icons.article_outlined,
              },
              size: 24,
              color: Theme.of(context).colorScheme.primary,
            ),
            const Spacer(),
            Text(
              templateDisplayText(context, item, 'title'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              templateDisplayText(context, item, 'description'),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.3,
                color: subtle(context),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                pill(author),
                if (lastUsed) pill(ui(context, 'Last used'), accent: true),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget shelf(String title, List<Json> items, {bool lastUsed = false}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
            child: heading(title),
          ),
          SizedBox(
            height: 196 * MediaQuery.textScalerOf(context).scale(1),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var index = 0; index < items.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: SizedBox(
                      width: 232,
                      child: card(
                        items[index],
                        lastUsed: lastUsed && index == 0,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );

  Widget vertical(String title, List<Json> items) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
        child: heading(title),
      ),
      for (final item in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SizedBox(
            height: 168 * MediaQuery.textScalerOf(context).scale(1),
            child: card(item),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (recordingStyle) return _recordingStyles();
    final styleSheet = widget.actionLabel == 'Apply template';
    final filtered = query.isNotEmpty;
    final recentItems = recent;
    final favoriteItems = favorites;
    return CoreFrame(
      sheet: styleSheet,
      title: styleSheet ? 'Choose summary style' : 'Select a template',
      actions: [
        if (!styleSheet)
          CoreAction(
            Icons.search,
            'Search',
            () => setState(() {
              searching = !searching;
              if (!searching) query = '';
            }),
          ),
      ],
      bottom: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: FilledButton(
            onPressed: loading || error.isNotEmpty || selected == null
                ? null
                : apply,
            child: UiText(widget.actionLabel),
          ),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(coreInset, 0, coreInset, 16),
        children: [
          if (loading) const LinearProgressIndicator(minHeight: 2),
          if (error.isNotEmpty) ErrorNotice(error, retry: load),
          if (widget.onOutputLanguage != null)
            GenerationLanguageChoice(
              widget.model,
              value: outputLanguage,
              onChanged: (value) {
                setState(() => outputLanguage = value);
                widget.onOutputLanguage!(value);
              },
            ),
          if (searching || styleSheet)
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: TextField(
                autofocus: true,
                onChanged: (value) => setState(() => query = value),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 20),
                  hint: UiText('Search templates'),
                ),
              ),
            ),
          if (widget.allowTranscript)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.article_outlined),
              title: const UiText('Transcript'),
              subtitle: const UiText(
                'Open the existing transcript without generating a new note.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, '__transcript__'),
            ),
          if (!loading && styleSheet) ...[
            for (final item in all)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  item['id'] == selected
                      ? Icons.check_circle_outline
                      : Icons.radio_button_unchecked,
                  size: 19,
                ),
                title: Text(templateDisplayText(context, item, 'title')),
                onTap: () => setState(() => selected = text(item['id'])),
              ),
            const Divider(height: 1),
          ] else if (!loading && filtered)
            vertical('All templates', all)
          else if (!loading) ...[
            if (recentItems.isNotEmpty)
              shelf('Recently used', recentItems, lastUsed: true),
            if (favoriteItems.isNotEmpty) shelf('Favorites', favoriteItems),
            vertical('All templates', all),
          ],
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.edit_note_outlined),
            title: const UiText('My templates'),
            trailing: const Icon(Icons.chevron_right, size: 18),
            onTap: () async {
              await push(
                context,
                CoreFrame(
                  title: 'My templates',
                  child: PersonalTemplates(
                    widget.model,
                    collection: 'My templates',
                  ),
                ),
              );
              if (mounted) await load();
            },
          ),
          if (!loading && all.isEmpty && error.isEmpty)
            const EmptyState(
              'No templates here',
              'Save a favorite, create a template or choose another category.',
            ),
        ],
      ),
    );
  }

  Widget _recordingStyles() {
    final options = <(String, String)>[
      ('@default', ui(context, 'Auto')),
      for (final id in ['teno:brief', 'teno:meeting'])
        if (templates.any((item) => item['id'] == id))
          (
            id,
            ui(
              context,
              id == 'teno:brief' ? 'Concise points' : 'Meeting notes',
            ),
          ),
      for (final item in templates)
        if (!['teno:brief', 'teno:meeting'].contains(item['id']) &&
            (query.isNotEmpty ||
                item['id'] == selected ||
                item['recommended'] != true))
          (text(item['id']), templateDisplayText(context, item, 'title')),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const RecordingSheetHint('Choose how to organize this summary.'),
        const SizedBox(height: 8),
        TextField(
          controller: _styleSearch,
          decoration: InputDecoration(
            hint: const UiText('Search styles'),
            suffixIcon: _styleSearch.text.isEmpty
                ? null
                : IconButton(
                    tooltip: ui(context, 'Clear search'),
                    icon: const PrototypeIcon('x', size: 16),
                    onPressed: () => setState(() {
                      _styleSearch.clear();
                      query = '';
                    }),
                  ),
          ),
          onChanged: (value) =>
              setState(() => query = value.trim().toLowerCase()),
        ),
        const SizedBox(height: 8),
        if (loading) const LinearProgressIndicator(minHeight: 2),
        if (error.isNotEmpty) ErrorNotice(error, retry: load),
        for (final (id, name) in options)
          if (name.toLowerCase().contains(query)) ...[
            ListTile(
              dense: true,
              minTileHeight: 55,
              minLeadingWidth: 16,
              horizontalTitleGap: 12,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: PrototypeIcon(
                selected == id ? 'circle-check' : 'circle',
                size: 18,
              ),
              title: Text(name, style: const TextStyle(fontSize: 15)),
              onTap: () {
                setState(() => selected = id);
                widget.onStyleSelected!(id, name);
              },
            ),
            const Divider(height: 1),
          ],
        const SizedBox(height: 22),
        const UiText(
          'Custom templates',
          style: TextStyle(
            fontSize: 16,
            height: 1.55,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            icon: const PrototypeIcon('plus', size: 16),
            label: const UiText('Create template'),
            onPressed: () => Navigator.pop(context, '__create_template__'),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const ValueKey('regenerate-recording-note'),
          onPressed: loading || error.isNotEmpty ? null : apply,
          child: const UiText('Regenerate summary'),
        ),
        const SizedBox(height: 8),
        UiText(
          'Your previous version stays in Version history.',
          style: TextStyle(
            fontSize: 11,
            height: 1.65,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class PersonalTemplates extends StatefulWidget {
  const PersonalTemplates(
    this.model, {
    super.key,
    this.picker = false,
    this.collection,
    this.initialCategory,
    this.searching = false,
    this.allowTranscript = false,
  });
  final TenoModel model;
  final bool picker, searching, allowTranscript;
  final String? collection, initialCategory;
  @override
  State<PersonalTemplates> createState() => _PersonalTemplatesState();
}

class _PersonalTemplatesState extends State<PersonalTemplates> {
  List<Json> templates = [];
  String error = '', query = '';
  late String category = widget.initialCategory ?? 'All';
  String tab = 'Favorites';
  bool loading = true;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final data = await widget.model.list('/api/v1/personal/templates');
      if (mounted) setState(() => templates = data);
    } catch (e) {
      if (mounted) setState(() => error = TenoModel.friendly(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> use(Json item) async {
    final id = text(item['id']);
    final recent =
        (widget.model.personalSettings['recent_templates'] as List? ?? [])
            .map(text)
            .where((v) => v != id)
            .toList();
    await widget.model.updatePersonal({
      'recent_templates': [id, ...recent].take(20).toList(),
    });
    if (!mounted) return;
    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading(
                templateDisplayText(sheet, item, 'title'),
                localize: false,
              ),
              Text(
                item['recommended'] == true
                    ? templateDisplayText(sheet, item, 'description')
                    : text(item['prompt']),
              ),
              if (item['recommended'] == true &&
                  rows(item['sections']).isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final section in rows(item['sections']))
                      Chip(
                        label: Text(
                          templateDisplayText(sheet, {
                            ...section,
                            'recommended': true,
                          }, 'title'),
                        ),
                      ),
                  ],
                ),
              ],
              TemplateExample(id),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(sheet, true),
                child: const UiText('Use this template'),
              ),
            ],
          ),
        ),
      ),
    );
    if (apply != true || !mounted) return;
    if (widget.picker) {
      Navigator.pop(context, id);
      return;
    }
    final sources = await push<List<Json>>(
      context,
      PersonalContextPicker(widget.model, const []),
    );
    if (sources == null || sources.isEmpty || !mounted) return;
    final options = await chooseGenerationOptions(
      context,
      widget.model,
      template: id,
    );
    if (options == null || !mounted) return;
    final job = await widget.model.api('POST', '/api/v1/notes/generate', {
      'client_id': requestId(),
      'contexts': sources,
      ...options,
    });
    if (mounted) await push(context, PersonalJobPage(widget.model, job));
  }

  Future<void> editTemplate(Json item, String action) =>
      perform(context, () async {
        if (action == 'delete') {
          if (await confirm(
            context,
            'Delete template?',
            'Existing notes keep their generated content.',
          )) {
            await widget.model.api('DELETE', '/api/v1/templates/${item['id']}');
            await load();
          }
          return;
        }
        final title = await inputDialog(
          context,
          'Template name',
          initial: text(item['title']),
        );
        if (title == null || !mounted) return;
        final prompt = await inputDialog(
          context,
          'Summary instructions',
          initial: text(item['prompt']),
          multiline: true,
        );
        if (prompt == null) return;
        await widget.model.api('PATCH', '/api/v1/templates/${item['id']}', {
          'title': title,
          'prompt': prompt,
        });
        await load();
      });

  Future<void> createTemplate() => perform(context, () async {
    final name = await inputDialog(context, 'Template name');
    if (name == null || !mounted) return;
    final prompt = await inputDialog(
      context,
      'Summary instructions',
      multiline: true,
    );
    if (prompt == null) return;
    await widget.model.api('POST', '/api/v1/templates', {
      'title': name,
      'prompt': prompt,
      'category': 'General',
    });
    await load();
  });

  Future<void> openCollection(
    String name, {
    String? category,
    bool search = false,
  }) async {
    final result = await push<String>(
      context,
      CoreFrame(
        title: name,
        child: PersonalTemplates(
          widget.model,
          picker: widget.picker,
          collection: name,
          initialCategory: category,
          searching: search,
        ),
      ),
    );
    if (!mounted) return;
    if (widget.picker && result != null) {
      Navigator.pop(context, result);
      return;
    }
    await load();
  }

  Widget card(Json item, {bool compact = false}) => Container(
    width: compact ? 196 : null,
    margin: EdgeInsets.only(right: compact ? 16 : 0, bottom: compact ? 0 : 14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      border: Border.all(
        color: Theme.of(context).colorScheme.outlineVariant,
        width: .7,
      ),
      borderRadius: BorderRadius.circular(12),
    ),
    child: InkWell(
      onTap: () => perform(context, () => use(item)),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.article_outlined,
                  size: 25,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const Spacer(),
                IconButton(
                  tooltip: ui(context, 'Favorite template'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  onPressed: () => perform(context, () async {
                    final favorite =
                        (widget.model.personalSettings['favorite_templates']
                                    as List? ??
                                [])
                            .map(text)
                            .toSet();
                    favorite.contains(item['id'])
                        ? favorite.remove(item['id'])
                        : favorite.add(text(item['id']));
                    await widget.model.updatePersonal({
                      'favorite_templates': favorite.toList(),
                    });
                    await load();
                  }),
                  icon: Icon(
                    item['favorite'] == true ? Icons.star : Icons.star_outline,
                    size: 19,
                  ),
                ),
                if (item['recommended'] != true && !compact)
                  PopupMenuButton<String>(
                    tooltip: ui(context, 'Template options'),
                    onSelected: (v) => editTemplate(item, v),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: UiText('Edit')),
                      PopupMenuItem(value: 'delete', child: UiText('Delete')),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              templateDisplayText(context, item, 'title'),
              maxLines: compact ? 2 : null,
              overflow: compact ? TextOverflow.ellipsis : null,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w500,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              templateDisplayText(context, item, 'description'),
              maxLines: compact ? 3 : null,
              overflow: compact ? TextOverflow.ellipsis : null,
              style: TextStyle(
                fontSize: 13,
                height: 1.3,
                color: subtle(context),
              ),
            ),
            if (compact) const Spacer() else const SizedBox(height: 25),
            Text(
              text(item['author']).isEmpty ? 'Teno' : text(item['author']),
              style: TextStyle(fontSize: 11, color: subtle(context)),
            ),
          ],
        ),
      ),
    ),
  );

  Widget shelf(List<Json> values) => SizedBox(
    height: 244 * MediaQuery.textScalerOf(context).scale(1),
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [for (final item in values) card(item, compact: true)],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final recentIds =
        (widget.model.personalSettings['recent_templates'] as List? ?? [])
            .map(text)
            .toSet();
    final categories = templates
        .map((t) => text(t['category']))
        .where((v) => v.isNotEmpty)
        .toSet()
        .toList();
    final mine = templates
        .where(
          (t) =>
              t['favorite'] == true ||
              t['recommended'] != true ||
              recentIds.contains(t['id']),
        )
        .toList();
    final values = templates
        .where(
          (t) =>
              (widget.collection != 'My templates' ||
                  (tab == 'Favorites'
                      ? t['favorite'] == true
                      : tab == 'Recently used'
                      ? recentIds.contains(t['id'])
                      : t['recommended'] != true)) &&
              (category == 'All' || t['category'] == category) &&
              ([
                text(t['title']),
                text(t['description']),
                templateDisplayText(context, t, 'title'),
                templateDisplayText(context, t, 'description'),
              ].join(' ')).toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    final root = widget.collection == null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(coreInset, 8, coreInset, 24),
      children: [
        if (loading) const LinearProgressIndicator(minHeight: 2),
        if (error.isNotEmpty) ErrorNotice(error, retry: load),
        if (root && widget.picker) ...[
          if (widget.allowTranscript)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              leading: const Icon(Icons.article_outlined),
              title: const UiText('Transcript'),
              subtitle: const UiText(
                'Open the existing transcript without generating a new note.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, '__transcript__'),
            ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            leading: const Icon(Icons.notes_outlined),
            title: const UiText('General notes'),
            subtitle: const UiText('Overview, key points and next steps'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, ''),
          ),
          const Divider(height: 24),
        ],
        if (root) ...[
          if (!widget.picker)
            Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(22),
              ),
              child: const UiText(
                'Templates',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          const SizedBox(height: 14),
          InkWell(
            onTap: () => openCollection('My templates'),
            child: Row(
              children: [
                heading('My templates'),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, size: 20, color: subtle(context)),
              ],
            ),
          ),
          if (mine.isNotEmpty)
            shelf(mine)
          else
            SizedBox(
              height: 160 * MediaQuery.textScalerOf(context).scale(1),
              child: Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const UiText(
                      'Your templates',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    UiText(
                      'Save favorites or create your own.',
                      style: TextStyle(color: subtle(context)),
                    ),
                    TextButton.icon(
                      onPressed: createTemplate,
                      icon: const Icon(Icons.add, size: 18),
                      label: const UiText('Create template'),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: heading('Category')),
              TextButton.icon(
                onPressed: () =>
                    openCollection('Search templates', search: true),
                icon: const Icon(Icons.search, size: 21),
                label: const UiText('Search'),
              ),
            ],
          ),
          LayoutBuilder(
            builder: (context, c) => Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final value in categories)
                  SizedBox(
                    width: (c.maxWidth - 16) / 2,
                    child: InkWell(
                      onTap: () => openCollection(value, category: value),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(switch (value) {
                              'Meeting' => Icons.people_outline,
                              'Interview' => Icons.question_answer_outlined,
                              'Learning' => Icons.school_outlined,
                              _ => Icons.category_outlined,
                            }, size: 22),
                            const SizedBox(height: 10),
                            Text(
                              templateCategory(context, value),
                              style: const TextStyle(fontSize: 16),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (final value in categories) ...[
            const SizedBox(height: 16),
            InkWell(
              onTap: () => openCollection(value, category: value),
              child: Row(
                children: [
                  heading(templateCategory(context, value)),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, size: 20, color: subtle(context)),
                ],
              ),
            ),
            shelf(templates.where((t) => t['category'] == value).toList()),
          ],
        ] else ...[
          if (widget.collection == 'My templates') ...[
            Row(
              children: [
                const Spacer(),
                TextButton.icon(
                  onPressed: createTemplate,
                  icon: const Icon(Icons.add, size: 18),
                  label: const UiText('Create template'),
                ),
              ],
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final value in [
                    'Favorites',
                    'Recently used',
                    'Created by me',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8, bottom: 16),
                      child: ChoiceChip(
                        label: UiText(value),
                        selected: tab == value,
                        onSelected: (_) => setState(() => tab = value),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (widget.searching)
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => query = v),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search, size: 20),
                  hint: UiText('Search templates'),
                ),
              ),
            ),
          for (final item in values) card(item),
          if (!loading && values.isEmpty)
            const EmptyState(
              'No templates here',
              'Save a favorite, create a template or choose another category.',
            ),
        ],
      ],
    );
  }
}
