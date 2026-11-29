part of 'personal_recording.dart';

// Shared personal Notes presentation. Native and Web use the same version-safe
// content rendering; browser caches remain an optional runtime capability.
class _WebRecordingPageState extends _PersonalRecordingPageState {
  final _noteScroll = ScrollController(),
      _transcriptScroll = ScrollController();
  final _topicKeys = <int, GlobalKey>{};
  bool _transcriptTab = false, _playPending = false;
  int _loadStamp = 0;
  String _selectedNote = '', _primaryId = '';
  final _question = TextEditingController();
  bool _noteActionPending = false, _noteMenuOpen = false;
  Json _sourceTranscript = {};
  String _cacheStatus = '', _visibleVariant = '', _accountScope = '';

  @override
  bool get audio => _transcriptTab;
  Color get _paper => Theme.of(context).colorScheme.surface;
  Color get _ink => Theme.of(context).colorScheme.onSurface;
  Color get _muted => Theme.of(context).colorScheme.onSurfaceVariant;
  Color get _green => Theme.of(context).colorScheme.primary;
  Color get _sage => Theme.of(context).colorScheme.surfaceContainerLow;
  Color get _line => Theme.of(context).colorScheme.outlineVariant;
  Json get _note => notes.isEmpty ? {} : notes[noteIndex];
  List<Json> _chapters(Json note) => rows(
    object(note['data'])['chapters'],
  ).where((v) => text(v['title']).trim().isNotEmpty).toList();
  int get _duration => (record['duration_ms'] as num? ?? 0).toInt();
  ThemeData get _theme => Theme.of(context).copyWith(
    scaffoldBackgroundColor: _paper,
    colorScheme: Theme.of(context).colorScheme.copyWith(
      surface: _paper,
      onSurface: _ink,
      primary: _green,
      onSurfaceVariant: _muted,
      outlineVariant: _line,
      surfaceContainerLowest: _paper,
      surfaceContainerLow: _sage,
      surfaceContainerHighest: _sage,
    ),
    textTheme: Theme.of(
      context,
    ).textTheme.apply(bodyColor: _ink, displayColor: _ink),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: _green,
        minimumSize: const Size(36, 40),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontFamilyFallback: tenoFontFallbacks,
          fontSize: 13,
        ),
      ),
    ),
  );

  @override
  void initState() {
    _transcriptTab = widget.transcriptOnly || widget.seekMs != null;
    _accountScope = widget.model.runtime?.session.scope ?? '';
    super.initState();
  }

  @override
  void playbackChanged() {
    if (!mounted) return;
    if (_accountScope != (widget.model.runtime?.session.scope ?? '')) {
      ++_loadStamp;
      timer?.cancel();
      setState(() {
        record = {};
        transcript = {};
        metadata = {};
        processing = {};
        notes = [];
        peaks = [];
        _sourceTranscript = {};
        loading = false;
        _cacheStatus = '';
        error = 'Account changed. Open this recording again.';
      });
      return;
    }
    super.playbackChanged();
  }

  void _applyContent(Json value, String requestedVariant) {
    record = object(value['record']);
    transcript = object(value['transcript']);
    notes = rows(value['notes']);
    _primaryId = text(value['primary_note_id']);
    if (_primaryId.isEmpty) {
      final marked = notes
          .where((note) => note['is_primary'] == true)
          .firstOrNull;
      _primaryId = text((marked ?? notes.firstOrNull)?['id']);
    }
    final primaryIndex = notes.indexWhere((note) => note['id'] == _primaryId);
    if (primaryIndex > 0) notes.insert(0, notes.removeAt(primaryIndex));
    metadata = object(value['metadata']);
    processing = object(value['processing']);
    _visibleVariant = requestedVariant;
    loading = false;
    error = '';
    final selected = notes.indexWhere((n) => n['id'] == _selectedNote);
    noteIndex = selected < 0 ? 0 : selected;
    _selectedNote = text(_note['id']);
    if (requestedVariant == 'edited') _sourceTranscript = transcript;
  }

  Future<Json> _readCache(String requestedVariant) async {
    if (!widget.model.webExperience) return {};
    try {
      return await widget.model.command('recording_cache', {
        'action': 'read',
        'id': widget.id,
        'variant': requestedVariant,
      });
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveCache(
    int stamp,
    String requestedVariant,
    Future<Json> cached,
  ) async {
    try {
      final cache = await cached;
      if (!mounted || stamp != _loadStamp || text(cache['token']).isEmpty)
        return;
      await widget.model.command('recording_cache', {
        'action': 'write',
        'id': widget.id,
        'variant': requestedVariant,
        'token': cache['token'],
        'value': {
          'record': record,
          'transcript': transcript,
          'notes': notes,
          'primary_note_id': _primaryId,
          'metadata': metadata,
          'processing': processing,
          'peaks': peaks,
        },
      });
    } catch (_) {
      /* Reading cloud data must not depend on browser storage. */
    }
  }

  @override
  Future<void> load() async {
    timer?.cancel();
    final stamp = ++_loadStamp, requestedVariant = variant;
    var networkDone = false;
    final cached = _readCache(requestedVariant);
    if (_visibleVariant != requestedVariant) transcript = {};
    // Start storage and network together. Slow/blocked IndexedDB cannot delay
    // the server, and a late cache read cannot overwrite a fresh response.
    unawaited(
      cached.then((cache) {
        final value = object(cache['value']);
        if (!mounted ||
            stamp != _loadStamp ||
            networkDone ||
            _accountScope != widget.model.runtime?.session.scope ||
            object(value['record'])['id'] != widget.id ||
            record.isNotEmpty && _visibleVariant == requestedVariant)
          return;
        setState(() {
          _applyContent(value, requestedVariant);
          peaks = (value['peaks'] as List? ?? [])
              .whereType<num>()
              .map((v) => v.toDouble())
              .toList();
          _cacheStatus = 'Saved copy · Checking for updates…';
        });
      }),
    );
    try {
      // A completed job must be observed before reading the title and notes
      // it saved, so the last poll cannot leave an older version on screen.
      final progress = await widget.model.api(
        'GET',
        '/api/v1/personal/recordings/${widget.id}/processing',
      );
      if (!mounted || stamp != _loadStamp) return;
      final values = await Future.wait([
        widget.model.api('GET', path),
        widget.model.api(
          'GET',
          '/api/v1/personal/recordings/${widget.id}/transcript?variant=$requestedVariant',
        ),
        widget.model.api('GET', '$path/notes'),
        widget.model.api('GET', '$path/metadata'),
      ]);
      networkDone = true;
      if (!mounted || stamp != _loadStamp) return;
      setState(() {
        if (record['revision'] != values[0]['revision'] ||
            record['duration_ms'] != values[0]['duration_ms'])
          peaks = [];
        _applyContent({
          'record': values[0],
          'transcript': values[1],
          'notes': values[2]['items'],
          'primary_note_id': values[2]['primary_note_id'],
          'metadata': values[3],
          'processing': progress,
        }, requestedVariant);
        _cacheStatus = '';
      });
      unawaited(_saveCache(stamp, requestedVariant, cached));
      unawaited(
        _loadRelated(
          stamp,
        ).then((_) => _saveCache(stamp, requestedVariant, cached)),
      );
      if (processing['status'] == 'processing')
        timer = Timer(const Duration(seconds: 6), load);
      if (audio) playbackChanged();
    } catch (e) {
      if (!e.toString().contains('RECORDING_UNAVAILABLE')) {
        // A failed offline fetch can finish before IndexedDB opens.
        await cached.timeout(
          const Duration(milliseconds: 500),
          onTimeout: () => <String, dynamic>{},
        );
      }
      networkDone = true;
      if (mounted && stamp == _loadStamp)
        setState(() {
          if (e.toString().contains('RECORDING_UNAVAILABLE')) {
            record = {};
            transcript = {};
            notes = [];
            metadata = {};
            processing = {};
            peaks = [];
            _sourceTranscript = {};
            _cacheStatus = '';
            error = 'This recording is no longer available.';
          } else {
            processing = {...processing, 'stale': true};
            _cacheStatus = record.isEmpty
                ? ''
                : 'Saved copy · Could not check for updates';
            error = TenoModel.friendly(e);
          }
          loading = false;
        });
    }
  }

  Future<void> _loadRelated(int stamp) async {
    if (peaks.isNotEmpty || _duration <= 0) return;
    try {
      final waveform = await widget.model.api('GET', '$path/waveform');
      if (!mounted || stamp != _loadStamp || !_sameAccount) return;
      setState(() {
        peaks = (waveform['peaks'] as List? ?? [])
            .whereType<num>()
            .map((value) => value.toDouble())
            .toList();
      });
    } catch (_) {
      // Source playback remains available if the waveform could not load.
    }
  }

  void _tab(bool transcript) {
    if (_transcriptTab == transcript) return;
    setState(() {
      _transcriptTab = transcript;
      currentSegment = -1;
    });
    if (transcript)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) playbackChanged();
      });
  }

  Future<T?> _panel<T>(String title, Widget Function(BuildContext) content) =>
      showCoreSheet<T>(
        context,
        Theme(
          data: _theme,
          child: Builder(
            builder: (sheet) => CoreFrame(
              title: title,
              sheet: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: content(sheet),
              ),
            ),
          ),
        ),
        height: MediaQuery.sizeOf(context).height * .78,
        edgeToEdge: true,
      );

  void _selectNote(int index) {
    setState(() {
      noteIndex = index;
      _selectedNote = text(notes[index]['id']);
      _topicKeys.clear();
    });
  }

  bool get _sameAccount =>
      mounted && _accountScope == widget.model.runtime?.session.scope;

  Future<void> _noteAction(String action, Json note) async {
    if (_noteActionPending || !_sameAccount) return;
    final id = text(note['id']);
    setState(() => _noteActionPending = true);
    try {
      await perform(context, () async {
        if (action == 'template') {
          final template = await push<String>(
            context,
            PersonalTemplatePicker(
              widget.model,
              initial: _templateId(note),
              actionLabel: 'Apply template',
            ),
          );
          if (!_sameAccount ||
              template == null ||
              template == _templateId(note))
            return;
          final data = object(note['data']);
          final language = text(data['output_language']);
          final job = await widget.model.api(
            'POST',
            '/api/v1/notes/$id/regenerate',
            {
              'client_id': requestId(),
              'base_revision': note['revision'],
              'template_id': template,
              'template_origin': 'selection',
              ...widget.model.generationLanguage(),
              if (['zh-CN', 'en-US'].contains(language)) ...{
                'output_language': language,
                'output_language_origin':
                    data['output_language_origin'] == 'override'
                    ? 'override'
                    : 'interface',
              },
            },
          );
          if (mounted && _sameAccount)
            await push(context, PersonalJobPage(widget.model, job));
        } else {
          if (id == _primaryId) return;
          final yes = await confirm(
            context,
            'Delete this note?',
            'Move this note to Trash? You can restore it later.',
          );
          if (!_sameAccount || !yes) return;
          await widget.model.api('POST', '/api/v1/library/batch', {
            'action': 'trash',
            'items': [
              {'type': 'note', 'id': id},
            ],
          });
          if (!mounted || !_sameAccount) return;
          setState(() {
            notes = notes.where((n) => n['id'] != id).toList();
            noteIndex = notes.isEmpty
                ? 0
                : noteIndex.clamp(0, notes.length - 1);
            _selectedNote = text(_note['id']);
            _topicKeys.clear();
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const UiText('Moved to trash'),
              action: SnackBarAction(
                label: ui(context, 'Undo'),
                onPressed: () {
                  if (!_sameAccount) return;
                  perform(context, () async {
                    await widget.model.api('POST', '/api/v1/library/batch', {
                      'action': 'restore',
                      'items': [
                        {'type': 'note', 'id': id},
                      ],
                    });
                    if (_sameAccount) {
                      _selectedNote = id;
                      await load();
                    }
                  });
                },
              ),
            ),
          );
        }
        if (_sameAccount) await load();
      });
    } finally {
      if (mounted) setState(() => _noteActionPending = false);
    }
  }

  String? _templateId(Json note) {
    final data = object(note['data']);
    final id = text(
      note['template_id'] ??
          object(data['template_snapshot'])['id'] ??
          data['template_id'],
    );
    return id.isEmpty ? null : id;
  }

  String _templateName(Json note) {
    final data = object(note['data']);
    final snapshot = object(data['template_snapshot']);
    final name = Localizations.localeOf(context).languageCode == 'zh'
        ? text(
            snapshot['title_zh'] ?? snapshot['title'] ?? data['template_title'],
          )
        : text(snapshot['title'] ?? data['template_title']);
    if (name.isNotEmpty) return name;
    final id = _templateId(note);
    return id != null && id.startsWith('teno:')
        ? templateLabel(context, id)
        : ui(context, 'Note');
  }

  Widget _noteTab(int index) {
    final note = notes[index], selected = index == noteIndex;
    final label = _templateName(note);
    final primary = note['id'] == _primaryId;
    final caption = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 170),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? _ink : _muted,
        ),
      ),
    );
    if (primary) {
      return Semantics(
        selected: selected,
        child: TextButton(
          key: ValueKey('note-tab-' + text(note['id'])),
          onPressed: _noteActionPending
              ? null
              : () {
                  _selectNote(index);
                  unawaited(_noteAction('template', note));
                },
          style: TextButton.styleFrom(backgroundColor: selected ? _sage : null),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              caption,
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down, size: 17),
            ],
          ),
        ),
      );
    }
    if (!selected) {
      return TextButton(
        key: ValueKey('note-tab-${note['id']}'),
        onPressed: () => _selectNote(index),
        child: caption,
      );
    }
    return Semantics(
      selected: true,
      child: PopupMenuButton<String>(
        key: ValueKey('note-tab-${note['id']}'),
        enabled: !_noteActionPending,
        tooltip: ui(context, 'Note options'),
        position: PopupMenuPosition.under,
        color: _paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onOpened: () => setState(() => _noteMenuOpen = true),
        onCanceled: () {
          if (mounted) setState(() => _noteMenuOpen = false);
        },
        onSelected: (action) {
          setState(() => _noteMenuOpen = false);
          _noteAction(action, note);
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'template',
            child: Row(
              children: [
                const Icon(Icons.extension_outlined, size: 19),
                const SizedBox(width: 12),
                const UiText('Change template'),
              ],
            ),
          ),
          const PopupMenuDivider(height: 1),
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: _theme.colorScheme.error,
                ),
                const SizedBox(width: 12),
                UiText(
                  'Delete note',
                  style: TextStyle(color: _theme.colorScheme.error),
                ),
              ],
            ),
          ),
        ],
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _sage,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              caption,
              const SizedBox(width: 3),
              Icon(
                _noteMenuOpen ? Icons.expand_less : Icons.expand_more,
                size: 17,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _noteTabs() => Row(
    children: [
      Flexible(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [for (var i = 0; i < notes.length; i++) _noteTab(i)],
          ),
        ),
      ),
      IconButton(
        tooltip: ui(context, 'New note'),
        onPressed: _noteActionPending ? null : generate,
        icon: const Icon(Icons.add, size: 21),
      ),
    ],
  );

  Widget _topicDirectory(
    List<Json> chapters, {
    required ValueChanged<int> onSelected,
    VoidCallback? onClose,
  }) => Column(
    children: [
      ListTile(
        contentPadding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
        title: Semantics(
          header: true,
          child: const UiText(
            'Topics',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
        trailing: onClose == null
            ? null
            : IconButton(
                tooltip: ui(context, 'Close'),
                onPressed: onClose,
                icon: const Icon(Icons.close),
              ),
      ),
      Expanded(
        child: ListView.builder(
          key: ValueKey('topic-directory-${_note['id']}'),
          primary: false,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          itemCount: chapters.length,
          itemBuilder: (_, index) => ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            title: Text(
              text(chapters[index]['title']),
              style: const TextStyle(fontSize: 14, height: 1.45),
            ),
            onTap: () => onSelected(index),
          ),
        ),
      ),
    ],
  );

  Widget _topicDrawer(List<Json> chapters) => Drawer(
    backgroundColor: _paper,
    semanticLabel: ui(context, 'Topics'),
    child: SafeArea(
      child: Builder(
        builder: (context) {
          final close = Scaffold.of(context).closeEndDrawer;
          return _topicDirectory(
            chapters,
            onClose: close,
            onSelected: (index) {
              close();
              _jumpToTopic(index);
            },
          );
        },
      ),
    ),
  );

  Future<void> _jumpToTopic(int index) async {
    final anchor = _topicKeys[index]?.currentContext;
    if (anchor == null || !anchor.mounted) return;
    await Scrollable.ensureVisible(
      anchor,
      alignment: .04,
      duration: const Duration(milliseconds: 250),
    );
  }

  Future<void> _editNote() => perform(context, () async {
    final latest = await widget.model.api(
      'GET',
      '/api/v1/notes/${_note['id']}',
    );
    if (!mounted) return;
    await push(context, PersonalNoteEditor(widget.model, note: latest));
    await load();
  });

  Future<void> _versions() => perform(context, () async {
    final versions = await widget.model.list(
      '/api/v1/notes/${_note['id']}/versions',
    );
    if (!mounted) return;
    final selected = await _panel<Json>(
      'Version history',
      (sheet) => ListView(
        shrinkWrap: true,
        children: [
          for (final value in versions)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                context.strings.versionLabel(
                  text(value['selected_revision'] ?? value['revision']),
                ),
              ),
              subtitle: Text(dateLabel(value['updated_at'])),
              trailing:
                  (value['selected_revision'] ?? value['revision']) ==
                      _note['revision']
                  ? const UiText('Current', style: TextStyle(fontSize: 11))
                  : null,
              onTap: () => Navigator.pop(sheet, value),
            ),
          if (versions.isEmpty)
            const EmptyState(
              'No saved versions',
              'The current note is available on this page.',
            ),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    await _panel<void>(
      context.strings.versionLabel(
        text(selected['selected_revision'] ?? selected['revision']),
      ),
      (_) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text(selected['title']),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              context.strings.savedVersionDate(
                coreDate(selected['updated_at'], context: context),
              ),
              style: TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: 20),
            ..._document(selected, anchors: false),
          ],
        ),
      ),
    );
  });

  Future<void> _share() => _shareCenter(includeLink: true);
  Future<void> _copyExport() => _shareCenter(includeLink: false);

  Future<void> _shareCenter({required bool includeLink}) async {
    final links = includeLink
        ? widget.model
              .list('/api/v1/shares')
              .then<List<Json>?>((items) => items, onError: (Object _) => null)
        : null;
    final noteIds = notes.map((note) => note['id']).toSet();
    final choice = await _panel<String>(
      includeLink ? 'Share' : 'Copy / Export',
      (sheet) => ListView(
        shrinkWrap: true,
        children: [
          if (links != null) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.link),
              title: const UiText('Share link'),
              subtitle: FutureBuilder<List<Json>?>(
                future: links,
                builder: (_, snapshot) {
                  final items = snapshot.data;
                  if (items == null || !_sameAccount) {
                    return const SizedBox.shrink();
                  }
                  final shared = items.any((link) {
                    final expires = DateTime.tryParse(text(link['expires_at']));
                    return link['revoked'] != true &&
                        expires != null &&
                        expires.isAfter(DateTime.now()) &&
                        (link['source_type'] == 'recording' &&
                                link['source_id'] == widget.id ||
                            link['source_type'] == 'note' &&
                                noteIds.contains(link['source_id']));
                  });
                  return UiText(shared ? 'Shared' : 'Private');
                },
              ),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => Navigator.pop(sheet, 'link'),
            ),
            const Divider(),
          ],
          heading('Copy to clipboard'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.copy_outlined),
            title: const UiText('Copy transcript'),
            trailing: const Icon(Icons.chevron_right, size: 18),
            onTap: () => Navigator.pop(sheet, 'copy-transcript'),
          ),
          if (notes.isNotEmpty)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.copy_outlined),
              title: const UiText('Copy note'),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => Navigator.pop(sheet, 'copy'),
            ),
          heading('Export files'),
          for (final entry in [
            ('audio', 'Export audio', Icons.graphic_eq),
            ('transcript', 'Export transcript', Icons.article_outlined),
            if (notes.isNotEmpty)
              ('note', 'Export note', Icons.description_outlined),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(entry.$3),
              title: UiText(entry.$2),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => Navigator.pop(sheet, entry.$1),
            ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => Navigator.pop(sheet),
            child: const UiText('Cancel'),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'link') {
      await personalShare(context, widget.model, {
        ...record,
        'type': 'recording',
        'id': widget.id,
        'note_revision': _note['selected_revision'] ?? _note['revision'],
      }, noteId: notes.isEmpty ? null : text(_note['id']));
      return;
    }
    if (choice == 'copy' || choice == 'copy-transcript') {
      await perform(context, () async {
        final value = choice == 'copy'
            ? editableNoteText(object(_note['data']))
            : rows(transcript['segments'])
                  .map(
                    (s) =>
                        '${coreTimestamp(s['start_ms'])} ${text(s['speaker_name'] ?? s['speaker'])}\n${text(s['text'])}',
                  )
                  .join('\n\n');
        await Clipboard.setData(ClipboardData(text: value));
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: UiText(
                choice == 'copy' ? 'Note copied' : 'Transcript copied',
              ),
            ),
          );
      });
      return;
    }
    await showCoreSheet<void>(
      context,
      PersonalExportPage(
        widget.model,
        {
          ...record,
          'id': widget.id,
          'type': 'recording',
          'note_revision': _note['selected_revision'] ?? _note['revision'],
        },
        noteId: choice == 'note' ? text(_note['id']) : null,
        initialContent: choice,
        sheet: true,
      ),
      height: 560,
    );
  }

  @override
  Future<void> generate() async {
    if (_noteActionPending || !_sameAccount) return;
    setState(() => _noteActionPending = true);
    try {
      String? language;
      final template = await push<String>(
        context,
        PersonalTemplatePicker(
          widget.model,
          initial: widget.model.defaultNoteTemplate,
          actionLabel: 'Generate note',
          allowTranscript: notes.isEmpty,
          onOutputLanguage: (value) => language = value,
        ),
      );
      if (!mounted || !_sameAccount || template == null) return;
      if (template == '__transcript__') {
        _tab(true);
        return;
      }
      await perform(context, () async {
        final job = await widget.model.api('POST', '$path/notes', {
          'client_id': requestId(),
          'template_id': template,
          'template_origin': 'selection',
          ...widget.model.generationLanguage(language),
        });
        if (!mounted || !_sameAccount) return;
        await push(context, PersonalJobPage(widget.model, job));
        if (!_sameAccount) return;
        final finished = await widget.model.api(
          'GET',
          '/api/v1/jobs/' + text(job['id']),
        );
        if (!_sameAccount) return;
        final added = text(object(finished['result'])['note_id']);
        if (added.isNotEmpty) _selectedNote = added;
        await load();
      });
    } finally {
      if (mounted) setState(() => _noteActionPending = false);
    }
  }

  @override
  Future<void> menu(String action) async {
    if (action == 'export') {
      await _copyExport();
      return;
    }
    if (action == 'edit-note') {
      await _editNote();
      return;
    }
    if (action == 'versions') {
      if (notes.isNotEmpty) await _versions();
      return;
    }
    if (action == 'copy' && !audio) {
      await perform(
        context,
        () => Clipboard.setData(
          ClipboardData(text: copyNoteText(object(_note['data']))),
        ),
      );
      return;
    }
    await super.menu(action);
    if (action == 'move' && mounted) await load();
  }

  Future<void> _source(Json source) async {
    if (source['type'] == 'recording' && source['recording_id'] == widget.id) {
      _tab(true);
      final start = source['start_ms'];
      if (start is num)
        await perform(
          context,
          () => widget.model.host.playback(
            PlaybackAction.play,
            widget.id,
            false,
            start.toInt(),
            1,
          ),
        );
    } else {
      await openPersonalItem(context, widget.model, {
        'type': source['type'],
        'id': source['file_id'] ?? source['note_id'] ?? source['recording_id'],
        'title': source['title'],
      }, source);
    }
  }

  List<Widget> _document(Json note, {required bool anchors}) {
    final data = object(note['data']), body = text(data['body']).trim();
    final summary = text(data['summary']).trim();
    final sources = rows(data['sources']), chapters = _chapters(note);
    final narrative =
        data['schema_version'] == 'personal-notes-v2' &&
        chapters.isNotEmpty &&
        chapters.every((chapter) => text(chapter['body']).trim().isNotEmpty);
    final usedSources = chapters.map((c) => c['source_id']).toSet();
    void showSource(Json source) {
      if (!anchors) Navigator.pop(context);
      unawaited(_source(source));
    }

    Widget paragraph(String value) => SelectableText(
      value,
      style: TextStyle(fontSize: 15.5, height: 1.85, color: _ink),
    );
    final result = <Widget>[
      if (noteGenerationLabel(data).isNotEmpty)
        Text(
          noteGenerationLabel(data),
          style: TextStyle(fontSize: 12, color: _muted),
        ),
      if ((data['generation_warnings'] as List? ?? []).isNotEmpty)
        const UiText(
          'Some content needs verification. Open the note for details.',
        ),
      if (note['stale'] == true)
        const ErrorNotice(
          'The transcript has changed. This note retains its earlier version.',
        ),
      if (summary.isNotEmpty && !body.contains(summary))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: paragraph(summary),
        ),
      if (!narrative && body.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: paragraph(body),
        ),
    ];
    for (var i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];
      final source = sources
          .where((s) => s['source_id'] == chapter['source_id'])
          .firstOrNull;
      final sameRevision =
          note['stale'] != true &&
          note['source_revision'] != null &&
          note['source_revision'] == _sourceTranscript['revision'];
      final excerpt =
          source == null ||
              source['type'] != 'recording' ||
              source['recording_id'] != widget.id ||
              !sameRevision
          ? ''
          : text(
              rows(_sourceTranscript['segments'])
                  .where((s) => s['id'] == source['source_id'])
                  .firstOrNull?['text'],
            );
      result.add(
        Container(
          key: anchors ? _topicKeys.putIfAbsent(i, () => GlobalKey()) : null,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: _line)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                text(chapter['title']),
                style: const TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w600,
                  height: 1.6,
                ),
              ),
              if (narrative) ...[
                const SizedBox(height: 12),
                paragraph(text(chapter['body'])),
              ],
              if (!narrative && excerpt.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.only(left: 14),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: _green.withValues(alpha: .35),
                        width: 2,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      UiText(
                        'Transcript excerpt',
                        style: TextStyle(color: _muted, fontSize: 11),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        excerpt,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.85,
                          color: _muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (source != null)
                TextButton.icon(
                  onPressed: () => showSource(source),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.north_east, size: 12),
                  label: const UiText('View source'),
                ),
            ],
          ),
        ),
      );
    }
    for (final section in [
      ('key_points', 'Key points'),
      ('action_items', 'Next steps'),
    ]) {
      final values = data[section.$1] as List? ?? [];
      if (values.isEmpty) continue;
      result.add(
        Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 12),
          child: Text(
            ui(context, section.$2),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      );
      for (final value in values) {
        final content = value is Map
            ? text(value['title'] ?? value['text'])
            : text(value);
        result.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UiText(
                  '•  ',
                  style: TextStyle(fontSize: 15.5, height: 1.85, color: _green),
                ),
                Expanded(child: paragraph(content)),
              ],
            ),
          ),
        );
      }
    }
    final remaining = sources.where(
      (s) => !usedSources.contains(s['source_id']),
    );
    if (remaining.isNotEmpty) {
      result.add(heading('Sources'));
      for (final source in remaining)
        result.add(
          TextButton.icon(
            onPressed: () => showSource(source),
            icon: const Icon(Icons.link, size: 16),
            label: Text(
              source['page'] != null
                  ? context.strings.pageNumber(text(source['page']))
                  : source['start_ms'] is num
                  ? context.strings.sourceTimestamp(
                      duration(source['start_ms']),
                    )
                  : text(source['title']),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
    }
    return result;
  }

  Future<void> _editLocation() async {
    final result = await inputDialog(
      context,
      'Meeting location',
      initial: text(metadata['location']),
    );
    if (result == null || !_sameAccount || !mounted) return;
    await perform(context, () async {
      final updated = await widget.model.api('PATCH', '$path/metadata', {
        'location': result.isEmpty ? null : result,
      });
      if (_sameAccount) setState(() => metadata = updated);
    });
  }

  Widget _header() {
    final recorded = DateTime.tryParse(text(record['recorded_at'])) != null;
    final when = coreDate(
      recorded ? record['recorded_at'] : record['created_at'],
      time: true,
      context: context,
    );
    final location = text(metadata['location']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text(record['title']),
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 9),
          if (notes.isNotEmpty && !audio)
            _noteTabs()
          else if (!audio && rows(transcript['segments']).isNotEmpty)
            TextButton.icon(
              onPressed: _noteActionPending ? null : generate,
              icon: const Icon(Icons.auto_awesome_outlined, size: 18),
              label: const UiText('Generate'),
            ),
          Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                label: ui(context, recorded ? 'Recording time' : 'Upload time'),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.schedule_outlined, size: 15, color: _muted),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        recorded
                            ? when
                            : ui(context, 'Upload time') + ' · ' + when,
                        style: TextStyle(fontSize: 12, color: _muted),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.location_on_outlined, size: 16),
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 170),
                  child: Text(
                    location.isEmpty ? ui(context, 'Add location') : location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                onPressed: _editLocation,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _notesView() => SingleChildScrollView(
    key: const ValueKey('web-notes-scroll'),
    controller: _noteScroll,
    padding: const EdgeInsets.fromLTRB(21, 22, 21, 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._notices(),
        if (record.isNotEmpty) _header(),
        if (notes.isNotEmpty)
          ..._document(_note, anchors: true)
        else if (!loading)
          EmptyState(
            processing['status'] == 'failed'
                ? 'Summary unavailable'
                : record['status'] == 'transcribed' &&
                      rows(transcript['segments']).isEmpty
                ? 'No speech recognized'
                : processing['stage_status'] == 'idle'
                ? 'Note generation not started'
                : 'Preparing your summary',
            'Your audio remains available.',
          ),
      ],
    ),
  );

  List<Widget> _notices() => [
    if (loading) const LinearProgressIndicator(minHeight: 2),
    if (_cacheStatus.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: UiText(
          _cacheStatus,
          style: TextStyle(fontSize: 12, color: _muted),
        ),
      ),
    if (error.isNotEmpty) ErrorNotice(error, retry: load),
    if (processing['stage_status'] != 'complete' ||
        processing['waiting_reason'] == 'no_speech' ||
        (processing['warnings'] as List? ?? []).isNotEmpty)
      ProcessingProgress(
        processing,
        browser: widget.model.webExperience,
        retry: object(processing['retry']).isEmpty
            ? null
            : () async {
                await widget.model.api(
                  'POST',
                  '/api/v1/jobs/${object(processing['retry'])['job_id']}/retry',
                );
                await load();
              },
      ),
  ];

  Widget _transcriptView() => ListView(
    key: const ValueKey('web-transcript-scroll'),
    controller: _transcriptScroll,
    padding: const EdgeInsets.fromLTRB(21, 22, 21, 28),
    children: [
      ..._notices(),
      if (record.isNotEmpty) _header(),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          PopupMenuButton<String>(
            tooltip: ui(context, 'Transcript version'),
            initialValue: variant,
            onSelected: (v) {
              setState(() => variant = v);
              unawaited(load());
            },
            itemBuilder: (_) => [
              for (final item in [
                ('original', 'Original text'),
                ('edited', 'Edited text'),
                ('cleaned', 'Cleaned-up text'),
              ])
                PopupMenuItem(value: item.$1, child: UiText(item.$2)),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  UiText(
                    {
                      'original': 'Original text',
                      'edited': 'Edited text',
                      'cleaned': 'Cleaned-up text',
                    }[variant]!,
                    style: const TextStyle(fontSize: 13),
                  ),
                  const Icon(Icons.keyboard_arrow_down, size: 17),
                ],
              ),
            ),
          ),
          TextButton.icon(
            onPressed: speakers,
            icon: const Icon(Icons.people_outline, size: 16),
            label: const UiText('Speakers'),
          ),
        ],
      ),
      Divider(color: _line, height: 12),
      if (variant == 'cleaned' && transcript['available'] == false) ...[
        const UiText('Cleaned-up text is not available yet.'),
        TextButton(
          onPressed: () => perform(context, () async {
            final job = await widget.model.api(
              'POST',
              '/api/v1/personal/recordings/${widget.id}/cleanup',
            );
            if (mounted)
              await push(context, PersonalJobPage(widget.model, job));
            await load();
          }),
          child: const UiText('Generate cleaned-up text'),
        ),
      ] else ...[
        for (var i = 0; i < rows(transcript['segments']).length; i++)
          segment(rows(transcript['segments'])[i], i),
        if (rows(transcript['segments']).isEmpty && !loading)
          EmptyState(
            record['status'] == 'transcribed'
                ? 'No speech recognized'
                : 'Preparing your transcript',
            'Your audio remains available.',
          ),
      ],
      if (rows(metadata['photos']).isNotEmpty) ...[
        heading('Photos'),
        for (final photo in rows(metadata['photos']))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.image_outlined),
            title: Text(text(photo['title'])),
            subtitle: Text(duration(photo['at_ms'])),
            onTap: () => push(
              context,
              PersonalFilePage(widget.model, text(photo['id'])),
            ),
          ),
      ],
    ],
  );

  Future<void> _togglePlay() async {
    if (_playPending) return;
    setState(() => _playPending = true);
    try {
      await perform(context, () async {
        final p = widget.model.runtime!.playback,
            current = p.mediaId == widget.id;
        final position = current && p.positionMs < _duration ? p.positionMs : 0;
        await widget.model.host.playback(
          current && p.playing ? PlaybackAction.pause : PlaybackAction.play,
          widget.id,
          false,
          position,
          current ? p.speed : 1,
        );
      });
    } finally {
      if (mounted) setState(() => _playPending = false);
    }
  }

  Future<void> _player() => _panel<void>(
    'Audio',
    (_) => SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text(record['title']),
            style: TextStyle(fontSize: 13, color: _muted),
          ),
          PersonalAudioPlayer(
            widget.model,
            widget.id,
            peaks: peaks,
            durationMs: _duration,
          ),
        ],
      ),
    ),
  );

  Widget _dock() => AnimatedBuilder(
    animation: widget.model,
    builder: (context, _) {
      final p = widget.model.runtime!.playback,
          current = p.mediaId == widget.id;
      final position = current ? p.positionMs.clamp(0, _duration) : 0;
      return Container(
        decoration: BoxDecoration(
          color: _paper,
          border: Border(top: BorderSide(color: _line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(21, 10, 21, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (current && p.error.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      p.error,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                Row(
                  children: [
                    IconButton.filled(
                      tooltip: ui(
                        context,
                        current && p.playing
                            ? 'Pause recording'
                            : 'Play recording',
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: _green,
                        foregroundColor: _paper,
                        fixedSize: const Size(44, 44),
                      ),
                      onPressed: _duration <= 0 || _playPending
                          ? null
                          : _togglePlay,
                      icon: _playPending
                          ? SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _paper,
                              ),
                            )
                          : Icon(
                              current && p.playing
                                  ? Icons.pause
                                  : Icons.play_arrow,
                              size: 21,
                            ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: ui(context, 'Open audio player'),
                        child: InkWell(
                          onTap: _player,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  height: 16,
                                  width: double.infinity,
                                  child: CustomPaint(
                                    painter: _Wave(
                                      peaks,
                                      _duration == 0 ? 0 : position / _duration,
                                      _green,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '${duration(position)} / ${duration(_duration)}',
                                  style: TextStyle(fontSize: 10, color: _muted),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Future<void> _askAboutNote() async {
    final question = _question.text.trim();
    if (question.isEmpty || notes.isEmpty || !_sameAccount) return;
    final note = _note;
    FocusScope.of(context).unfocus();
    _question.clear();
    await push(
      context,
      PersonalChatPage(
        widget.model,
        initialQuestion: question,
        initial: [
          {
            'type': 'note',
            'id': note['id'],
            'revision': note['selected_revision'] ?? note['revision'],
            'include_source': true,
          },
        ],
      ),
    );
  }

  Widget _noteQuestion() {
    if (notes.isEmpty) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 5, 16, 12),
      child: TextField(
        controller: _question,
        textInputAction: TextInputAction.send,
        onSubmitted: (_) => _askAboutNote(),
        decoration: InputDecoration(
          prefixIcon: Icon(
            Icons.auto_awesome_outlined,
            size: 17,
            color: _green,
          ),
          hintText: ui(context, 'Ask about this note'),
          suffixIcon: IconButton(
            tooltip: ui(context, 'Send'),
            icon: const Icon(Icons.arrow_upward),
            onPressed: _askAboutNote,
          ),
        ),
      ),
    );
  }

  Widget _tabs() => Row(
    children: [
      for (final tab in [(true, 'Source'), (false, 'Notes')])
        Expanded(
          child: Semantics(
            selected: audio == tab.$1,
            button: true,
            child: InkWell(
              onTap: () => _tab(tab.$1),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UiText(
                      tab.$2,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: audio == tab.$1 ? _ink : _muted,
                        fontWeight: audio == tab.$1
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 32,
                      height: 2,
                      color: audio == tab.$1 ? _green : Colors.transparent,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.of(context);
    final width = viewport.size.width - viewport.padding.horizontal;
    final chapters = audio ? const <Json>[] : _chapters(_note);
    final showSidebar = chapters.isNotEmpty && width >= 880;
    final showTopicButton = chapters.isNotEmpty && !showSidebar;
    const sidebarWidth = 248.0;

    return Theme(
      data: _theme,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(color: _noteMenuOpen ? Colors.black26 : null),
        child: Scaffold(
          backgroundColor: _paper,
          endDrawer: showTopicButton ? _topicDrawer(chapters) : null,
          endDrawerEnableOpenDragGesture: false,
          appBar: AppBar(
            backgroundColor: _paper,
            foregroundColor: _ink,
            surfaceTintColor: Colors.transparent,
            toolbarHeight: MediaQuery.textScalerOf(context).scale(1) > 1.2
                ? 72
                : 60,
            leadingWidth: 48,
            titleSpacing: 0,
            leading: IconButton(
              tooltip: ui(context, 'Back to library'),
              icon: const Icon(Icons.chevron_left, size: 25),
              onPressed: () => Navigator.maybePop(context),
            ),
            title: SizedBox(width: 280, child: _tabs()),
            centerTitle: true,
            actions: [
              if (showTopicButton)
                Builder(
                  builder: (context) => IconButton(
                    tooltip: ui(context, 'Topics'),
                    icon: const Icon(Icons.format_list_bulleted, size: 21),
                    onPressed: Scaffold.of(context).openEndDrawer,
                  ),
                ),
              IconButton(
                tooltip: ui(context, 'Share recording'),
                icon: const Icon(Icons.ios_share_outlined, size: 21),
                onPressed: loading ? null : _share,
              ),
              PopupMenuButton<String>(
                tooltip: ui(context, 'Recording options'),
                icon: const Icon(Icons.more_horiz, size: 23),
                onSelected: menu,
                itemBuilder: (_) => [
                  for (final item in [
                    ('rename', 'Rename'),
                    ('move', 'Move to folder'),
                    ('generate', 'New note'),
                    if (notes.isNotEmpty) ...[
                      ('versions', 'Version history'),
                      ('edit-note', 'Edit note'),
                    ],
                    ('speakers', 'Name speakers'),
                    ('transcribe', 'Transcribe again'),
                    ('replace', 'Find & replace'),
                    ('trim', 'Trim audio'),
                    if (audio)
                      (
                        'follow',
                        follow ? 'Stop following audio' : 'Follow audio',
                      ),
                    ('copy', 'Copy to clipboard'),
                    ('export', 'Export as'),
                    ('trash', 'Move to trash'),
                  ])
                    PopupMenuItem(value: item.$1, child: UiText(item.$2)),
                ],
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            top: false,
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      (width >= 1100 ? 980 : 760) +
                      (showSidebar ? sidebarWidth : 0),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: audio ? _transcriptView() : _notesView(),
                          ),
                          if (audio) _dock() else _noteQuestion(),
                        ],
                      ),
                    ),
                    if (showSidebar)
                      SizedBox(
                        width: sidebarWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border(left: BorderSide(color: _line)),
                          ),
                          child: _topicDirectory(
                            chapters,
                            onSelected: _jumpToTopic,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _loadStamp++;
    _question.dispose();
    _noteScroll.dispose();
    _transcriptScroll.dispose();
    super.dispose();
  }
}
