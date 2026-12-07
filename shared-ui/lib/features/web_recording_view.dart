part of 'personal_recording.dart';

// Shared personal Notes presentation. Native and Web use the same version-safe
// content rendering; browser caches remain an optional runtime capability.
class _WebRecordingPageState extends _PersonalRecordingPageState
    with WidgetsBindingObserver, RouteAware {
  final _noteScroll = ScrollController(),
      _transcriptScroll = ScrollController();
  final _topicKeys = <int, GlobalKey>{};
  final _scaffold = GlobalKey<ScaffoldState>();
  bool _transcriptTab = false, _playPending = false;
  int _loadStamp = 0;
  String _selectedNote = '', _primaryId = '';
  final _question = TextEditingController(), _search = TextEditingController();
  final _transcriptSearchFocus = FocusNode();
  final _inline = RecordingNoteConversation();
  final _answerKey = GlobalKey();
  Json _answer = {};
  String _asked = '', _askError = '';
  bool _sending = false;
  int _askSequence = 0;
  final _tagNames = <String, String>{};
  List<String>? _tagPreview;
  final _styles = <(String, Object?), (String, String)>{};
  String _speaker = '', _section = 'summary';
  String _preferredVariant = 'original';
  final Map<String, String> _aliases = {};
  bool _sourceOpened = false, _rewrite = false;
  PageRoute<dynamic>? _observedRoute;
  bool _sourceOptionsChanged = false;
  int _cue = 0;
  int? _dragPosition;
  double _swipeDistance = 0;
  double _speed = 1;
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
  (String, Object?) _identity(Json note) =>
      (text(note['id']), note['selected_revision'] ?? note['revision']);

  void _resetQuestion() {
    _askSequence++;
    _inline.reset();
    _question.clear();
    _asked = '';
    _answer = {};
    _askError = '';
    _sending = false;
    _rewrite = false;
  }

  List<Json> _chapters(Json note) => rows(
    object(note['data'])['chapters'],
  ).where((v) => text(v['title']).trim().isNotEmpty).toList();
  int get _duration => (record['duration_ms'] as num? ?? 0).toInt();
  ThemeData get _theme => Theme.of(context).copyWith(
    visualDensity: VisualDensity.standard,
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
    _selectedNote = widget.initialNoteId ?? '';
    _transcriptTab = widget.transcriptOnly || widget.seekMs != null;
    _accountScope = widget.model.runtime?.session.scope ?? '';
    if (_transcriptTab) {
      variant = 'original';
      _sourceOpened = true;
    }
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_restoreSourceOptions());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic> && route != _observedRoute) {
      personalRouteObserver.unsubscribe(this);
      _observedRoute = route;
      personalRouteObserver.subscribe(this, route);
    }
  }

  Future<Json> _sourceOptions([Json? changes]) =>
      widget.model.command('source_preferences', {
        'scope': _accountScope,
        'recording_id': widget.id,
        if (changes != null) 'changes': changes,
      });

  Future<void> _restoreSourceOptions() async {
    try {
      final value = object(await _sourceOptions());
      if (!_sameAccount || _sourceOptionsChanged) return;
      setState(() {
        _speaker = text(value['speaker']);
        follow = value['follow'] != false;
        _cue = widget.seekMs ?? (value['position_ms'] as num? ?? 0).toInt();
        final rate = value['speed'];
        if (rate is num && [.75, 1.0, 1.25, 1.5, 1.75, 2.0].contains(rate))
          _speed = rate.toDouble();
        _search.text = text(value['query']);
        if (['original', 'cleaned', 'edited'].contains(value['variant'])) {
          _preferredVariant = text(value['variant']);
        }
        _aliases.addAll(
          object(value['aliases']).map((k, v) => MapEntry(k, text(v))),
        );
      });
      if (_sourceOpened &&
          widget.seekMs == null &&
          variant != _preferredVariant) {
        variant = _preferredVariant;
        await load();
      }
    } catch (_) {
      /* Hosts without local storage still support this session. */
    }
  }

  Future<void> _saveSourceOptions(Json changes) async {
    _sourceOptionsChanged = true;
    await _sourceOptions(changes);
  }

  void _pauseSource() {
    final playback = widget.model.runtime?.playback;
    if (_sourceOpened && _sameAccount) {
      unawaited(
        _sourceOptions({
          'position_ms': playback?.mediaId == widget.id && playback!.ready
              ? playback.positionMs
              : _cue,
          'query': _search.text,
          'speed': _speed,
          'variant': _preferredVariant,
        }).then<void>((_) {}, onError: (Object _) {}),
      );
    }
    if ((playback?.mediaId == widget.id && playback!.playing) || _playPending) {
      unawaited(
        widget.model.host
            .playback(PlaybackAction.pause, widget.id, false, 0, 1)
            .catchError((_) {}),
      );
    }
  }

  @override
  void didPushNext() => _pauseSource();
  @override
  void didPop() => _pauseSource();
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused)
      _pauseSource();
  }

  @override
  void playbackChanged() {
    if (!mounted) return;
    if (_accountScope != (widget.model.runtime?.session.scope ?? '')) {
      ++_loadStamp;
      timer?.cancel();
      setState(() {
        _resetQuestion();
        _tagNames.clear();
        _tagPreview = null;
        _styles.clear();
        _aliases.clear();
        _search.clear();
        _speaker = '';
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
    if (!audio || widget.model.runtime == null) return;
    final p = widget.model.runtime!.playback;
    if (p.mediaId == widget.id && p.ready) _cue = p.positionMs;
    _activateSegment(_cue, scroll: p.mediaId == widget.id && p.playing);
  }

  void _activateSegment(int position, {required bool scroll}) {
    final segments = rows(transcript['segments']);
    final next = segments.lastIndexWhere(
      (s) => (s['start_ms'] as num? ?? 0) <= position,
    );
    if (next == currentSegment) return;
    setState(() => currentSegment = next);
    if (!scroll || !follow || next < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !audio || ModalRoute.of(context)?.isCurrent != true)
        return;
      final anchor = segmentKeys[text(segments[next]['id'])]?.currentContext;
      if (anchor != null)
        unawaited(
          Scrollable.ensureVisible(
            anchor,
            alignment: .04,
            duration: const Duration(milliseconds: 200),
          ),
        );
    });
  }

  void _applyContent(Json value, String requestedVariant) {
    final previous = _identity(_note);
    record = object(value['record']);
    final incoming = object(value['transcript']);
    transcript = requestedVariant == 'cleaned' && incoming['available'] == false
        ? {...incoming, 'segments': const []}
        : incoming;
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
    if (previous.$1.isNotEmpty && previous != _identity(_note)) {
      _resetQuestion();
      _topicKeys.clear();
    }
    _tagNames.addAll(
      object(value['tag_names']).map((k, v) => MapEntry(k, text(v))),
    );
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
          'tag_names': _tagNames,
        },
      });
    } catch (_) {
      /* Reading cloud data must not depend on browser storage. */
    }
  }

  @override
  Future<void> load() async {
    if (!_sameAccount) return;
    timer?.cancel();
    final stamp = ++_loadStamp, requestedVariant = variant;
    var networkDone = false;
    final cached = _readCache(requestedVariant);
    if (_visibleVariant != requestedVariant) {
      transcript = {};
      loading = true;
    }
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
            (_selectedNote.isNotEmpty &&
                !rows(value['notes']).any((n) => n['id'] == _selectedNote)) ||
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
      if (record.isEmpty &&
          widget.initialNoteId != null &&
          !rows(
            values[2]['items'],
          ).any((n) => n['id'] == widget.initialNoteId)) {
        throw StateError('This note is no longer available.');
      }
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
      if (_recordTagIds.any((id) => !_tagNames.containsKey(id))) {
        unawaited(_loadTagNames(stamp));
      }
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
    if (!transcript) _pauseSource();
    setState(() {
      _transcriptTab = transcript;
      currentSegment = -1;
      if (transcript && !_sourceOpened) {
        _sourceOpened = true;
        if (_cacheStatus.isEmpty && error.isEmpty && !loading) {
          variant = _preferredVariant;
          unawaited(load());
        }
      }
    });
    if (transcript)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) playbackChanged();
      });
  }

  Future<T?> _panel<T>(
    String title,
    Widget Function(BuildContext) content, {
    double? height,
  }) => showCoreSheet<T>(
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
    height: height ?? MediaQuery.sizeOf(context).height * .78,
    edgeToEdge: true,
  );

  void _selectNote(int index) {
    if (index == noteIndex) return;
    setState(() {
      _resetQuestion();
      noteIndex = index;
      _selectedNote = text(notes[index]['id']);
      _topicKeys.clear();
      _section = 'summary';
    });
  }

  bool get _sameAccount =>
      mounted &&
      widget.model.signedIn &&
      _accountScope == widget.model.runtime?.session.scope;

  Future<String?> _chooseStyle(Json note) async {
    final version = _identity(note);
    bool current() => _sameAccount && _identity(_note) == version;
    while (current()) {
      if (!mounted) return null;
      final choice = await showRecordingSheet<String>(
        context,
        title: 'Choose summary style',
        layout: RecordingSheetLayout.form,
        builder: (_) => PersonalTemplatePicker(
          widget.model,
          initial:
              _styles[version]?.$1 ??
              (object(note['data'])['template_origin'] == 'account'
                  ? '@default'
                  : _templateId(note) ?? '@default'),
          onStyleSelected: (id, name) {
            if (current()) setState(() => _styles[version] = (id, name));
          },
        ),
      );
      if (!mounted || !current() || choice != '__create_template__')
        return choice;
      final created = await showRecordingSheet<Json>(
        context,
        title: 'Create template',
        layout: RecordingSheetLayout.form,
        builder: (_) => _RecordingTemplateForm(widget.model, current),
      );
      if (!current() || created == null) return null;
      setState(
        () => _styles[version] = (
          text(created['id']),
          text(object(created['data'])['title']),
        ),
      );
    }
    return null;
  }

  Future<void> _noteAction(String action, Json note) async {
    if (_noteActionPending || !_sameAccount) return;
    final id = text(note['id']);
    setState(() => _noteActionPending = true);
    try {
      await perform(context, () async {
        if (action == 'template') {
          final template = await _chooseStyle(note);
          if (!_sameAccount ||
              _identity(note) != _identity(_note) ||
              template == null)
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
            _resetQuestion();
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
    final title = text(note['title']).trim();
    final label = _templateId(note) == null && title.isNotEmpty
        ? title
        : _templateName(note);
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
        tooltip: ui(context, 'Generate note'),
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

  Future<void> _editNote({bool create = false}) => perform(context, () async {
    if (!_sameAccount || record.isEmpty) return;
    final version = _identity(_note);
    bool current() => _sameAccount && (create || _identity(_note) == version);
    Json? latest;
    if (!create) {
      latest = await widget.model.api('GET', '/api/v1/notes/${version.$1}');
      if (!mounted || !current()) return;
      if (latest['id'] != version.$1 || latest['revision'] == null)
        throw StateError(ui(context, 'Note unavailable'));
    }
    final saved = await showRecordingSheet<Json>(
      context,
      title: create ? 'New note' : 'Edit note',
      layout: RecordingSheetLayout.form,
      builder: (_) => PersonalNoteEditor(
        widget.model,
        note: latest,
        initialBody: latest == null
            ? null
            : recordingSummaryText(
                object(latest['data']),
                keyPointsHeading: ui(context, 'Key points'),
              ),
        recordingId: widget.id,
        folderId: create ? record['folder_id']?.toString() : null,
        isCurrent: current,
        sheet: true,
      ),
    );
    if (!_sameAccount || saved == null) return;
    if (create) {
      _tab(false);
      setState(() {
        _resetQuestion();
        _selectedNote = text(saved['id']);
        _section = 'summary';
      });
    }
    await load();
  });

  Future<void> _versions() => perform(context, () async {
    final selection = _identity(_note);
    bool current() => _sameAccount && _identity(_note) == selection;
    final versions = await widget.model.list(
      '/api/v1/notes/${selection.$1}/versions',
    );
    if (!mounted || !current()) return;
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
    if (!mounted || !current() || selected == null) return;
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

  bool get _canUseTranscript =>
      _visibleVariant == variant && rows(transcript['segments']).isNotEmpty;

  Future<void> _share() async {
    final links = widget.model
        .list('/api/v1/shares')
        .then<List<Json>?>((items) => items, onError: (Object _) => null);
    final noteIds = notes.map((note) => note['id']).toSet();
    final version = _identity(_note);
    final selectedVariant = variant;
    final choice = await showRecordingSheet<String>(
      context,
      title: 'Share',
      layout: RecordingSheetLayout.sharing,
      builder: (sheet) {
        Widget row(
          String value,
          String label,
          String icon, {
          bool enabled = true,
          Widget? subtitle,
        }) => ListTile(
          minTileHeight: subtitle == null ? 50 : 86,
          contentPadding: EdgeInsets.zero,
          minLeadingWidth: 16,
          horizontalTitleGap: 16,
          leading: PrototypeIcon(icon, size: 16),
          title: UiText(label, style: const TextStyle(fontSize: 15)),
          subtitle: subtitle,
          enabled: enabled,
          trailing: const PrototypeIcon('chevron-right', size: 15),
          onTap: enabled ? () => Navigator.pop(sheet, value) : null,
        );
        Widget groupTitle(String label, double top) => Padding(
          padding: EdgeInsets.only(top: top, bottom: 10),
          child: UiText(
            label,
            style: const TextStyle(
              fontSize: 18,
              height: 1.4,
              letterSpacing: 0,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row(
              'link',
              'Share link',
              'link-2',
              subtitle: FutureBuilder<List<Json>?>(
                future: links,
                builder: (_, snapshot) {
                  final items = snapshot.data;
                  if (items == null || !_sameAccount)
                    return const SizedBox.shrink();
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
                  return UiText(
                    shared ? 'Shared' : 'Private',
                    style: const TextStyle(fontSize: 12, height: 1.4),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            groupTitle('Copy to clipboard', 23),
            if (notes.isNotEmpty) row('copy', 'Copy note summary', 'copy'),
            row(
              'copy-transcript',
              'Copy transcript',
              'copy',
              enabled: _canUseTranscript,
            ),
            if (audio)
              row(
                'share-transcript',
                'Share transcript text',
                'share',
                enabled: _canUseTranscript,
              ),
            groupTitle('Export files', 16),
            row('audio', 'Export audio', 'audio-lines'),
            row(
              'transcript',
              'Export transcript',
              'file-text',
              enabled: _canUseTranscript,
            ),
            if (notes.isNotEmpty)
              row('note-txt', 'Export note · TXT', 'file-text'),
            const SizedBox(height: 14),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 41),
                visualDensity: VisualDensity.standard,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => Navigator.pop(sheet),
              child: const UiText('Cancel'),
            ),
          ],
        );
      },
    );
    if (!mounted ||
        !_sameAccount ||
        choice == null ||
        version != _identity(_note) ||
        variant != selectedVariant)
      return;
    if (choice == 'note-txt') {
      final url = Uri(
        path: '/api/v1/personal/exports/recording/${widget.id}',
        queryParameters: {
          'content': 'note',
          'format': 'txt',
          'note_id': text(_note['id']),
          'note_revision': text(version.$2),
          'cover': 'false',
        },
      );
      await perform(context, () async {
        await widget.model.command('export', {
          'path': url.toString(),
          'format': 'txt',
        });
      });
      return;
    }
    if (choice == 'link') {
      await personalShare(context, widget.model, {
        ...record,
        'type': 'recording',
        'id': widget.id,
        if (audio) 'transcript_variant': variant,
        'note_revision': _note['selected_revision'] ?? _note['revision'],
      }, noteId: notes.isEmpty ? null : text(_note['id']));
      return;
    }
    if (choice == 'copy' ||
        choice == 'copy-transcript' ||
        choice == 'share-transcript') {
      await perform(context, () async {
        final value = choice == 'copy'
            ? recordingSummaryText(
                object(_note['data']),
                keyPointsHeading: ui(context, 'Key points'),
              )
            : rows(transcript['segments'])
                  .map(
                    (s) =>
                        '${coreTimestamp(s['start_ms'])} ${text(s['speaker_name'] ?? s['speaker'])}\n${text(s['text'])}',
                  )
                  .join('\n\n');
        if (choice == 'share-transcript') {
          if (_sameAccount && _canUseTranscript)
            await widget.model.host.shareText(value);
          return;
        }
        await _copyRecordingText(value, summary: choice == 'copy');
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
          'transcript_variant': variant,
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
    if (!_sameAccount || record.isEmpty) return;
    if (action == 'create-note') {
      await _editNote(create: true);
      return;
    }
    if (action == 'follow') {
      _toggleFollow();
      return;
    }
    if (action == 'export') {
      await _share();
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
      await _copyRecordingText(
        recordingSummaryText(
          object(_note['data']),
          keyPointsHeading: ui(context, 'Key points'),
        ),
        summary: true,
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
        (data['schema_version'] == 'personal-notes-v2' || body.isEmpty) &&
        chapters.isNotEmpty &&
        chapters.every((chapter) => text(chapter['body']).trim().isNotEmpty);
    final usedSources = chapters.map((c) => c['source_id']).toSet();
    void showSource(Json source) {
      if (!anchors) Navigator.pop(context);
      unawaited(_source(source));
    }

    Widget paragraph(String value) => SelectableText(
      value,
      style: TextStyle(
        fontSize: 16,
        height: 1.8,
        letterSpacing: 0,
        color: _ink,
      ),
    );
    final result = <Widget>[
      if (!anchors && noteGenerationLabel(data).isNotEmpty)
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
          padding: const EdgeInsets.only(bottom: 18),
          child: paragraph(summary),
        ),
      if (!narrative && body.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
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
          padding: const EdgeInsets.only(top: 5.5, bottom: 17.5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                text(chapter['title']),
                style: const TextStyle(
                  fontSize: 17,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w600,
                  height: 1.6,
                ),
              ),
              if (narrative) ...[
                const SizedBox(height: 8),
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
      if (!anchors) ('action_items', 'Next steps'),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text(record['title']),
          style: const TextStyle(
            fontSize: 24,
            letterSpacing: 0,
            fontWeight: FontWeight.w700,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PrototypeIcon('clock-3', size: 14, color: _muted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${ui(context, recorded ? 'Recording time' : 'Upload time')} · $when',
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                ),
              ],
            ),
            TextButton.icon(
              icon: const PrototypeIcon('map-pin', size: 14),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 170),
                child: Text(
                  location.isEmpty ? ui(context, 'Add location') : location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontFamily: 'Inter',
                  fontFamilyFallback: tenoFontFallbacks,
                ),
              ),
              onPressed: _editLocation,
            ),
          ],
        ),
      ],
    );
  }

  Set<String> get _recordTagIds =>
      (record['tags'] as List? ?? []).whereType<String>().toSet();

  Future<List<Json>> _allTags() async {
    final all = <Json>[];
    for (var offset = 0; _sameAccount; offset += 200) {
      final page = await widget.model.list(
        '/api/v1/tags?limit=200&offset=$offset',
      );
      if (!_sameAccount) return [];
      all.addAll(page);
      if (page.length < 200) break;
    }
    return all;
  }

  String _tagTitle(Json tag) =>
      text(object(tag['data'])['title'] ?? tag['title']);

  Future<void> _loadTagNames(int stamp) async {
    try {
      final tags = await _allTags();
      if (_sameAccount && stamp == _loadStamp) {
        setState(
          () => _tagNames.addAll({
            for (final t in tags) text(t['id']): _tagTitle(t),
          }),
        );
      }
    } catch (_) {
      // Offline readers can keep reading. Opening Tags retries with visible errors.
    }
  }

  Future<void> _tags() => perform(context, () async {
    final all = await _allTags();
    if (!mounted || !_sameAccount) return;
    final original = _recordTagIds;
    final selected = {...original}, newNames = <String>{};
    var input = '', cleared = 0;
    final names = {for (final tag in all) text(tag['id']): _tagTitle(tag)};
    setState(() => _tagNames.addAll(names));
    void preview() {
      if (_sameAccount)
        setState(
          () => _tagPreview = [
            for (final id in selected)
              if (names.containsKey(id)) names[id]!,
            ...newNames,
          ],
        );
    }

    try {
      await showRecordingSheet<void>(
        context,
        title: 'Tags',
        layout: RecordingSheetLayout.form,
        builder: (sheet) => StatefulBuilder(
          builder: (ctx, refresh) {
            void add() {
              final name = input.trim();
              if (name.isEmpty) return;
              final existing = names.entries
                  .where((v) => v.value.toLowerCase() == name.toLowerCase())
                  .firstOrNull;
              refresh(() {
                if (existing != null) {
                  selected.add(existing.key);
                } else if (!newNames.any(
                  (n) => n.toLowerCase() == name.toLowerCase(),
                )) {
                  newNames.add(name);
                }
                input = '';
                cleared++;
              });
              preview();
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const RecordingSheetHint(
                  'These tags apply to the recording and its notes.',
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in names.entries)
                      FilterChip(
                        label: Text(tag.value),
                        showCheckmark: false,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 9,
                        ),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                        selected: selected.contains(tag.key),
                        selectedColor: _green,
                        labelStyle: TextStyle(
                          fontSize: 15,
                          height: 1.55,
                          letterSpacing: 0,
                          color: selected.contains(tag.key) ? _paper : _ink,
                        ),
                        shape: const StadiumBorder(),
                        onSelected: (on) {
                          refresh(
                            () => on
                                ? selected.add(tag.key)
                                : selected.remove(tag.key),
                          );
                          preview();
                        },
                      ),
                    for (final name in newNames)
                      FilterChip(
                        label: Text(name),
                        showCheckmark: false,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 9,
                        ),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                        selected: true,
                        selectedColor: _green,
                        labelStyle: TextStyle(
                          fontSize: 15,
                          height: 1.55,
                          letterSpacing: 0,
                          color: _paper,
                        ),
                        shape: const StadiumBorder(),
                        onSelected: (_) {
                          refresh(() => newNames.remove(name));
                          preview();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                const UiText(
                  'New tag',
                  style: TextStyle(fontSize: 14, height: 1.55),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: ValueKey(cleared),
                        onChanged: (v) => input = v,
                        onFieldSubmitted: (_) => add(),
                        decoration: const InputDecoration(
                          hint: UiText('Enter tag name'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    RecordingSheetSecondary('Add', onPressed: add),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    if (input.trim().isNotEmpty) add();
                    Navigator.pop(ctx);
                  },
                  child: const UiText('Done'),
                ),
              ],
            );
          },
        ),
      );
      if (!_sameAccount) return;
      for (final name in newNames) {
        final created = await widget.model.api('POST', '/api/v1/tags', {
          'title': name,
        });
        if (!mounted || !_sameAccount) return;
        final id = text(created['id']);
        if (id.isEmpty) throw StateError(ui(context, 'Could not save tag'));
        selected.add(id);
        _tagNames[id] = name;
      }
      if (selected.containsAll(original) && original.containsAll(selected))
        return;
      final latest = await widget.model.api('GET', path);
      if (!_sameAccount) return;
      final tags = (latest['tags'] as List? ?? []).whereType<String>().toSet()
        ..removeAll(original.difference(selected))
        ..addAll(selected.difference(original));
      await widget.model.api('PATCH', path, {'tags': tags.toList()});
      if (_sameAccount) await load();
    } finally {
      if (mounted) setState(() => _tagPreview = null);
    }
  });

  Widget _noteTool(
    String label,
    String icon,
    VoidCallback? action, {
    String? key,
  }) {
    return TextButton(
      key: key == null ? null : ValueKey(key),
      onPressed: action,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrototypeIcon(icon, size: 14),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const PrototypeIcon('chevron-down', size: 11),
        ],
      ),
    );
  }

  String get _styleName {
    final choice = _styles[_identity(_note)];
    if (choice != null) return choice.$2;
    final id = _templateId(_note);
    if (id == null || object(_note['data'])['template_origin'] == 'account')
      return ui(context, 'Auto');
    if (id == 'teno:brief') return ui(context, 'Concise points');
    return _templateName(_note);
  }

  List<String> get _visibleTags =>
      _tagPreview ??
      [
        for (final id in _recordTagIds)
          if (_tagNames.containsKey(id)) _tagNames[id]!,
      ];

  Widget _noteTools() {
    final count = _tagPreview?.length ?? _recordTagIds.length;
    return Transform.translate(
      offset: const Offset(-5, 0),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          if (notes.isNotEmpty)
            _noteTool(
              '${ui(context, 'Style')}${Localizations.localeOf(context).languageCode == 'zh' ? '：' : ': '}$_styleName',
              'sparkles',
              _noteActionPending ? null : () => _noteAction('template', _note),
              key: 'recording-style',
            ),
          _noteTool(
            '${ui(context, 'Tags')}${count == 0 ? '' : ' · $count'}',
            'tag',
            _tags,
            key: 'recording-tags',
          ),
          _noteTool(
            ui(context, 'Move to'),
            'folder-input',
            () => menu('move'),
            key: 'recording-move',
          ),
        ],
      ),
    );
  }

  static const _sections = [
    ('summary', 'Note summary'),
    ('tasks', 'To-dos'),
    ('attachments', 'Attachments'),
  ];

  Widget _sectionTabs({bool stretch = true}) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: _line)),
    ),
    child: SizedBox(
      width: stretch ? double.infinity : null,
      child: Wrap(
        spacing: 24,
        children: [
          for (final (id, label) in _sections)
            Semantics(
              button: true,
              selected: _section == id,
              child: InkWell(
                onTap: () => setState(() => _section = id),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: _section == id ? _green : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: UiText(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.55,
                      letterSpacing: 0,
                      color: _section == id ? _ink : _muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _sectionNavigation() {
    final tags = _visibleTags;
    if (tags.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 20),
        child: _sectionTabs(),
      );
    }
    // Stretch a single line of tags to the section row; long names and large
    // accessibility text wrap at their natural height.
    return LayoutBuilder(
      builder: (context, bounds) {
        final scaler = MediaQuery.textScalerOf(context);
        double width(String label, double size) {
          final painter = TextPainter(
            text: TextSpan(
              text: label,
              style: DefaultTextStyle.of(
                context,
              ).style.copyWith(fontSize: size, letterSpacing: 0),
            ),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout();
          final measured = painter.width;
          painter.dispose();
          return measured;
        }

        final minimumWidth =
            tags.fold<double>(0, (total, tag) => total + width(tag, 12) + 22) +
            _sections.fold<double>(
              0,
              (total, item) => total + width(ui(context, item.$2), 14),
            ) +
            48;
        final together = minimumWidth <= bounds.maxWidth;
        return Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in tags)
                Container(
                  constraints: BoxConstraints(minHeight: together ? 77 : 0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _sage,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    tag,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.55,
                      letterSpacing: 0,
                      color: _green,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 20),
                child: _sectionTabs(stretch: false),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _notesView() => SingleChildScrollView(
    key: const PageStorageKey('web-notes-scroll'),
    controller: _noteScroll,
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (record.isNotEmpty) _header(),
        ..._notices(),
        if (record.isNotEmpty) ...[
          if (notes.length > 1) _noteTabs(),
          if (notes.isNotEmpty) _readerInfo(),
          _noteTools(),
          _sectionNavigation(),
          if (_section == 'attachments')
            _RecordingAttachments(
              widget.model,
              record,
              metadata,
              load,
              _addAttachment,
              key: ValueKey((_accountScope, widget.id)),
            )
          else if (_section == 'tasks')
            _NoteChecklist(
              widget.model,
              _note,
              key: ValueKey((_accountScope, _note['id'], _identity(_note).$2)),
            )
          else if (notes.isNotEmpty) ...[
            ..._document(_note, anchors: true),
            Wrap(
              spacing: 16,
              children: [
                TextButton.icon(
                  onPressed: () => menu('copy'),
                  icon: const PrototypeIcon('copy', size: 16),
                  label: const UiText('Copy summary'),
                ),
                TextButton.icon(
                  onPressed: _editNote,
                  icon: const PrototypeIcon('pencil', size: 16),
                  label: const UiText('Edit'),
                ),
              ],
            ),
            if (_asked.isNotEmpty) _inlineAnswer(),
          ] else if (!loading) ...[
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
            if (rows(transcript['segments']).isNotEmpty)
              TextButton.icon(
                onPressed: _noteActionPending ? null : generate,
                icon: const PrototypeIcon('sparkles', size: 18),
                label: const UiText('Generate'),
              ),
          ],
        ],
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

  @override
  Future<void> speakers() async {
    final labels = <String, String>{
      for (final row in rows(transcript['segments']))
        if (text(row['speaker']).isNotEmpty)
          text(row['speaker']):
              _aliases[text(row['speaker'])] ??
              text(row['speaker_name'] ?? row['speaker']),
    };
    if (_speaker.isNotEmpty)
      labels.putIfAbsent(_speaker, () => _aliases[_speaker] ?? _speaker);
    final choice = await showRecordingSheet<(bool, String)>(
      context,
      title: 'Speakers',
      layout: RecordingSheetLayout.form,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: UiText(
              'Filter the transcript by speaker.',
              style: TextStyle(fontSize: 12, color: _muted),
            ),
          ),
          for (final key in ['', ...labels.keys]) ...[
            ListTile(
              minTileHeight: key.isEmpty ? 55 : 68,
              minLeadingWidth: 16,
              horizontalTitleGap: 12,
              visualDensity: VisualDensity.standard,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: PrototypeIcon(
                key == _speaker ? 'circle-check' : 'circle',
                size: 16,
                color: _ink,
              ),
              title: Text(
                key.isEmpty ? ui(sheet, 'All speakers') : labels[key]!,
              ),
              onTap: () => Navigator.pop(sheet, (false, key)),
              trailing: key.isEmpty
                  ? null
                  : TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(40, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                      onPressed: () => Navigator.pop(sheet, (true, key)),
                      child: const UiText('Name this speaker'),
                    ),
            ),
            const Divider(height: 1),
          ],
          if (labels.isEmpty)
            const UiText(
              'No speaker labels are available for this transcript.',
            ),
        ],
      ),
    );
    if (choice == null || !mounted || !_sameAccount) return;
    if (choice.$1) {
      await _nameSpeaker(choice.$2, labels[choice.$2]!);
    } else {
      setState(() => _speaker = choice.$2);
      await perform(context, () => _saveSourceOptions({'speaker': choice.$2}));
    }
  }

  Future<void> _nameSpeaker(String key, String initial) async {
    var name = initial, busy = false;
    await showRecordingSheet<void>(
      context,
      title: 'Name speakers',
      layout: RecordingSheetLayout.form,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, refresh) {
          Future<void> save() => perform(ctx, () async {
            final value = name.trim();
            if (busy || !_sameAccount || value.isEmpty) return;
            refresh(() => busy = true);
            try {
              final aliases = {..._aliases, key: value};
              await _saveSourceOptions({'aliases': aliases});
              if (!_sameAccount || !ctx.mounted) return;
              setState(() => _aliases[key] = value);
              Navigator.pop(ctx);
            } finally {
              if (ctx.mounted) refresh(() => busy = false);
            }
          });
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              const UiText(
                'Display name',
                style: TextStyle(fontSize: 14, height: 1.55),
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: initial,
                key: const ValueKey('source-speaker-name'),
                onChanged: (v) => refresh(() => name = v),
                onFieldSubmitted: (_) => save(),
              ),
              const SizedBox(height: 20),
              UiText(
                'This display name is saved on this device.',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: busy || name.trim().isEmpty ? null : save,
                child: const UiText('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _switchVariant(String value) {
    if (value == variant) return;
    setState(() {
      variant = value;
      _preferredVariant = value;
      currentSegment = -1;
    });
    unawaited(perform(context, () => _saveSourceOptions({'variant': value})));
    unawaited(load());
  }

  Widget _transcriptView() {
    final values = [
      for (final row in rows(transcript['segments']))
        {
          ...row,
          if (_aliases.containsKey(text(row['speaker'])))
            'speaker_name': _aliases[text(row['speaker'])],
        },
    ];
    final query = _search.text.trim();
    final matches = query.isEmpty
        ? null
        : RegExp(RegExp.escape(query), caseSensitive: false, unicode: true);
    final visible = [
      for (var i = 0; i < values.length; i++)
        if ((_speaker.isEmpty || text(values[i]['speaker']) == _speaker) &&
            (matches == null || matches.hasMatch(text(values[i]['text']))))
          i,
    ];
    final speakerName =
        _aliases[_speaker] ??
        values
            .where((s) => s['speaker'] == _speaker)
            .firstOrNull?['speaker_name'] ??
        _speaker;
    const variants = {
      'original': ('Original text', 'As transcribed'),
      'cleaned': ('Cleaned-up text', 'Less repetition, same source'),
      'edited': ('Edited text', 'Includes your transcript edits'),
    };
    final display = variants[variant]!;
    final unavailable =
        variant == 'cleaned' && transcript['available'] == false;
    return ListView(
      key: const PageStorageKey('web-transcript-scroll'),
      controller: _transcriptScroll,
      padding: const EdgeInsets.fromLTRB(12, 28, 12, 28),
      children: [
        for (final child in <Widget>[
          if (record.isNotEmpty) _header(),
          ..._notices(),
          if (record.isNotEmpty) ...[
            _readerInfo(),
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: PopupMenuButton<String>(
                      tooltip: ui(context, 'Transcript version'),
                      position: PopupMenuPosition.under,
                      padding: EdgeInsets.zero,
                      menuPadding: const EdgeInsets.all(1),
                      offset: const Offset(0, 1),
                      clipBehavior: Clip.antiAlias,
                      constraints: const BoxConstraints.tightFor(width: 208),
                      color: _paper,
                      onOpened: () => setState(() => _noteMenuOpen = true),
                      onCanceled: () {
                        if (mounted) setState(() => _noteMenuOpen = false);
                      },
                      onSelected: (v) {
                        setState(() => _noteMenuOpen = false);
                        _switchVariant(v);
                      },
                      itemBuilder: (_) => [
                        for (final id in ['original', 'cleaned'])
                          PopupMenuItem(
                            value: id,
                            padding: EdgeInsets.zero,
                            child: Semantics(
                              selected: id == variant,
                              child: Container(
                                width: double.infinity,
                                color: id == variant ? _sage : null,
                                constraints: const BoxConstraints(
                                  minHeight: 66.7,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    UiText(
                                      variants[id]!.$1,
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.55,
                                        letterSpacing: 0,
                                        color: id == variant ? _green : _ink,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    UiText(
                                      variants[id]!.$2,
                                      style: TextStyle(
                                        fontSize: 11,
                                        height: 1.6,
                                        letterSpacing: 0,
                                        color: _muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: UiText(
                                display.$1,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const PrototypeIcon('chevron-down', size: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: speakers,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 44),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const PrototypeIcon('users', size: 16),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _speaker.isEmpty
                                  ? ui(context, 'Speakers')
                                  : text(speakerName),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const PrototypeIcon('chevron-down', size: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            const Divider(height: 1),
            const SizedBox(height: 14),
            DecoratedBox(
              decoration: BoxDecoration(
                color: _sage,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    const PrototypeIcon('search', size: 16),
                    const SizedBox(width: 7),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('transcript-search'),
                        controller: _search,
                        focusNode: _transcriptSearchFocus,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.55,
                          letterSpacing: 0,
                        ),
                        textAlignVertical: TextAlignVertical.center,
                        decoration: InputDecoration(
                          isDense: true,
                          filled: false,
                          constraints: const BoxConstraints(minHeight: 44),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 1,
                            vertical: 12.5,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(3),
                            borderSide: BorderSide(color: _ink, width: 2),
                          ),
                          hintText: ui(
                            context,
                            {
                              'original': 'Search original text',
                              'cleaned': 'Search cleaned-up text',
                              'edited': 'Search edited text',
                            }[variant]!,
                          ),
                        ),
                      ),
                    ),
                    if (_search.text.isNotEmpty) ...[
                      const SizedBox(width: 7),
                      IconButton(
                        tooltip: ui(context, 'Clear search'),
                        icon: const PrototypeIcon('x', size: 16),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(36, 44),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          setState(_search.clear);
                          _transcriptSearchFocus.requestFocus();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (!loading && !unavailable && error.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  matches != null
                      ? context.strings.noteMatchCount(visible.length)
                      : _speaker.isEmpty
                      ? ui(context, 'Tap a timestamp to seek to that segment')
                      : '${ui(context, 'Speaker')} · $speakerName',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.55,
                    letterSpacing: 0,
                    color: _muted,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                '${ui(context, display.$1)} · ${ui(context, switch (variant) {
                  'original' => 'Keeps speech, repetition and original phrasing',
                  'cleaned' => 'Less repetition and clearer paragraphs, with the original timestamps',
                  _ => display.$2,
                })}',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.55,
                  letterSpacing: 0,
                  color: _muted,
                ),
              ),
            ),
          ],
        ])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: child,
          ),
        if (record.isNotEmpty) ...[
          if (unavailable) ...[
            const UiText('Cleaned-up text is not available yet.'),
            TextButton(
              onPressed: () => perform(context, () async {
                final job = await widget.model.api(
                  'POST',
                  '/api/v1/personal/recordings/${widget.id}/cleanup',
                );
                if (!mounted || !_sameAccount) return;
                await push(context, PersonalJobPage(widget.model, job));
                if (_sameAccount) await load();
              }),
              child: const UiText('Generate cleaned-up text'),
            ),
          ] else ...[
            for (final i in visible)
              segment(
                values[i],
                i,
                matches: matches,
                onSeek: _seekTo,
                onName: text(values[i]['speaker']).isEmpty
                    ? null
                    : () => _nameSpeaker(
                        text(values[i]['speaker']),
                        text(values[i]['speaker_name'] ?? values[i]['speaker']),
                      ),
              ),
            if (visible.isEmpty && !loading && error.isEmpty)
              if (values.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 32,
                    ),
                    child: UiText(
                      matches == null
                          ? 'No segments for this speaker.'
                          : 'No matching segments.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.55,
                        color: _muted,
                      ),
                    ),
                  ),
                )
              else
                EmptyState(
                  record['status'] == 'transcribed'
                      ? 'No speech recognized'
                      : 'Preparing your transcript',
                  'Your audio remains available.',
                ),
          ],
        ],
      ],
    );
  }

  Future<void> _copyRecordingText(String value, {required bool summary}) async {
    final selected = _identity(_note);
    final selectedVariant = variant;
    bool current() =>
        mounted &&
        _sameAccount &&
        (summary ? selected == _identity(_note) : selectedVariant == variant);
    Future<bool> write() async {
      try {
        await Clipboard.setData(ClipboardData(text: value));
        return true;
      } catch (_) {
        return false;
      }
    }

    var copied = await write();
    if (!mounted || !current()) return;
    if (!copied) {
      copied =
          await showRecordingSheet<bool>(
            context,
            title: summary ? 'Copy summary' : 'Copy transcript',
            layout: RecordingSheetLayout.form,
            builder: (sheet) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                SizedBox(
                  height: 180,
                  child: Semantics(
                    label: ui(
                      context,
                      summary ? 'Summary to copy' : 'Transcript to copy',
                    ),
                    child: TextFormField(
                      initialValue: value,
                      readOnly: true,
                      expands: true,
                      maxLines: null,
                      textAlignVertical: TextAlignVertical.top,
                      style: const TextStyle(fontSize: 16, height: 1.6),
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.all(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const RecordingSheetHint(
                  'If your browser blocks clipboard access, select the text above to copy it.',
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      if (current() && await write() && sheet.mounted)
                        Navigator.pop(sheet, true);
                    },
                    icon: const PrototypeIcon('copy', size: 16),
                    label: const UiText('Copy'),
                  ),
                ),
              ],
            ),
          ) ??
          false;
    }
    if (mounted && copied && current()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: UiText(summary ? 'Note copied' : 'Transcript copied'),
        ),
      );
    }
  }

  Future<void> _seekTo(int milliseconds) async {
    if (_duration <= 0 || !_sameAccount) return;
    final target = milliseconds.clamp(0, _duration);
    final p = widget.model.runtime!.playback;
    setState(() {
      _cue = target;
      _dragPosition = null;
    });
    _activateSegment(target, scroll: true);
    await perform(
      context,
      () => widget.model.host.playback(
        PlaybackAction.seek,
        widget.id,
        false,
        target,
        p.mediaId == widget.id && p.ready ? p.speed : _speed,
      ),
    );
  }

  Future<void> _togglePlay() async {
    if (_playPending) return;
    setState(() => _playPending = true);
    try {
      await perform(context, () async {
        final p = widget.model.runtime!.playback,
            current = p.mediaId == widget.id;
        final position = current && p.ready
            ? (p.positionMs < _duration ? p.positionMs : 0)
            : _cue;
        await widget.model.host.playback(
          current && p.playing ? PlaybackAction.pause : PlaybackAction.play,
          widget.id,
          false,
          position,
          current && p.ready ? p.speed : _speed,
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

  void _toggleFollow() {
    setState(() => follow = !follow);
    unawaited(perform(context, () => _saveSourceOptions({'follow': follow})));
  }

  String _rateLabel(double rate) =>
      '${rate == rate.roundToDouble() ? rate.toInt() : rate}×';

  Widget _dock() => AnimatedBuilder(
    animation: widget.model,
    builder: (context, _) {
      final p = widget.model.runtime!.playback,
          current = p.mediaId == widget.id && p.ready;
      final position = (_dragPosition ?? (current ? p.positionMs : _cue)).clamp(
        0,
        _duration,
      );
      final rate = current ? p.speed : _speed, playing = current && p.playing;
      final active = _duration > 0 && !_playPending && _sameAccount;
      return Container(
        decoration: BoxDecoration(
          color: _paper,
          border: Border(top: BorderSide(color: _line)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (p.mediaId == widget.id && p.error.isNotEmpty)
                Text(
                  p.error,
                  style: TextStyle(color: _theme.colorScheme.error),
                ),
              UiText(
                playing ? 'Playing' : 'Recording playback',
                style: TextStyle(fontSize: 11, height: 1.5, color: _muted),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 24),
                  child: Row(
                    children: [
                      Text(
                        duration(position),
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.55,
                          letterSpacing: 0,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 6,
                            inactiveTrackColor:
                                _theme.brightness == Brightness.light
                                ? const Color(0xFFDFDEDA)
                                : _line,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7,
                            ),
                          ),
                          child: Slider(
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            semanticFormatterCallback: (v) =>
                                duration(v.round()),
                            value: position.toDouble(),
                            max: _duration > 0 ? _duration.toDouble() : 1,
                            onChanged: active
                                ? (v) =>
                                      setState(() => _dragPosition = v.round())
                                : null,
                            onChangeEnd: active
                                ? (v) => _seekTo(v.round())
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        duration(_duration),
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.55,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  PopupMenuButton<double>(
                    tooltip: ui(context, 'Playback speed'),
                    initialValue: rate,
                    onSelected: (value) async {
                      if (!_sameAccount) return;
                      if (current) {
                        await perform(
                          context,
                          () => widget.model.host.playback(
                            PlaybackAction.speed,
                            widget.id,
                            false,
                            position,
                            value,
                          ),
                        );
                      }
                      if (_sameAccount) setState(() => _speed = value);
                    },
                    itemBuilder: (_) => [
                      for (final v in [.75, 1.0, 1.25, 1.5, 2.0])
                        CheckedPopupMenuItem(
                          value: v,
                          checked: v == rate,
                          child: Text(_rateLabel(v)),
                        ),
                    ],
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: 44,
                        minWidth: 54,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _rateLabel(rate),
                              style: const TextStyle(fontSize: 13),
                            ),
                            const SizedBox(width: 3),
                            const PrototypeIcon('chevron-down', size: 14),
                          ],
                        ),
                      ),
                    ),
                  ),
                  for (final forward in [false, true]) ...[
                    if (forward)
                      IconButton.filled(
                        tooltip: ui(
                          context,
                          playing ? 'Pause recording' : 'Play recording',
                        ),
                        onPressed: active ? _togglePlay : null,
                        style: IconButton.styleFrom(
                          fixedSize: const Size(44, 44),
                        ),
                        icon: PrototypeIcon(
                          playing ? 'pause' : 'play',
                          size: 19,
                        ),
                      ),
                    IconButton(
                      tooltip: ui(
                        context,
                        forward ? 'Forward 15 seconds' : 'Back 15 seconds',
                      ),
                      color: _green,
                      icon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PrototypeIcon(
                            forward ? 'rotate-cw' : 'rotate-ccw',
                            size: 17,
                          ),
                          const SizedBox(width: 2),
                          const Text('15', style: TextStyle(fontSize: 11)),
                        ],
                      ),
                      onPressed: active
                          ? () => _seekTo(_cue + (forward ? 15000 : -15000))
                          : null,
                    ),
                  ],
                  Flexible(
                    child: Semantics(
                      selected: follow,
                      child: Tooltip(
                        message: ui(
                          context,
                          follow ? 'Stop following audio' : 'Follow audio',
                        ),
                        child: TextButton(
                          onPressed: _toggleFollow,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            backgroundColor: follow ? _sage : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const UiText(
                            'Follow',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12),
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
      );
    },
  );

  Future<void> _addAttachment() async {
    if (!_sameAccount || record.isEmpty) return;
    var busy = false;
    var selectedNames = <String>[];
    final added = await showRecordingSheet<bool>(
      context,
      title: 'Add attachment',
      layout: RecordingSheetLayout.form,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, refresh) {
          Future<void> choose() => perform(ctx, () async {
            if (!_sameAccount || busy) return;
            refresh(() => busy = true);
            try {
              final result = await widget.model.command('import', {
                'source': 'attachment',
                'scope': _accountScope,
                'recording_id': widget.id,
                'folder_id': text(record['folder_id']),
                ...widget.model.generationLanguage(),
              });
              if (!_sameAccount || !ctx.mounted) return;
              final files = rows(result['items']);
              if (files.isEmpty) return;
              refresh(
                () => selectedNames = [
                  for (final file in files)
                    if (text(file['title'] ?? file['name']).isNotEmpty)
                      text(file['title'] ?? file['name']),
                ],
              );
              final snapshot = await widget.model.host.snapshot();
              if (!_sameAccount) return;
              widget.model.changed(snapshot);
              if (_sameAccount && ctx.mounted) Navigator.pop(ctx, true);
            } finally {
              if (ctx.mounted) refresh(() => busy = false);
            }
          });
          final scheme = Theme.of(ctx).colorScheme;
          final names = selectedNames.isEmpty
              ? ui(ctx, 'No file selected')
              : selectedNames.join(', ');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const UiText(
                'Choose a file or photo',
                style: TextStyle(fontSize: 15, height: 1.55),
              ),
              const RecordingSheetHint('Selected files appear in Attachments.'),
              const SizedBox(height: 8),
              Semantics(
                button: true,
                enabled: !busy,
                label: ui(ctx, 'Choose file'),
                value: names,
                excludeSemantics: true,
                onTap: busy ? null : choose,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 54),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    backgroundColor: scheme.surfaceContainerLow,
                    foregroundColor: scheme.onSurface,
                    alignment: AlignmentDirectional.centerStart,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: busy ? null : choose,
                  child: Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          border: Border.all(color: scheme.outline),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          child: UiText(
                            'Choose file',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              letterSpacing: 0,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          names,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: const UiText('Done'),
              ),
            ],
          );
        },
      ),
    );
    if (added == true && _sameAccount) {
      setState(() => _section = 'attachments');
      await load();
    }
  }

  void _showAnswer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final anchor = _answerKey.currentContext;
      if (mounted && !audio && anchor != null) {
        unawaited(
          Scrollable.ensureVisible(
            anchor,
            alignment: 1,
            duration: const Duration(milliseconds: 200),
          ),
        );
      }
    });
  }

  Future<void> _askAboutNote() async {
    final draft = _question.text.trim();
    final rewrite = _rewrite;
    if (draft.isEmpty || _sending || notes.isEmpty || !_sameAccount) return;
    final selected = _note, version = _identity(_note);
    final serial = ++_askSequence;
    bool current() =>
        _sameAccount && serial == _askSequence && version == _identity(_note);
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _asked = draft;
      _askError = '';
      _answer = {};
      _question.clear();
    });
    _showAnswer();
    try {
      final result = await _inline.send(
        model: widget.model,
        note: selected,
        prompt: draft,
        rewrite: rewrite,
        isCurrent: current,
      );
      if (!current()) return;
      final updated = object(result['saved_note']);
      setState(() {
        if (updated.isNotEmpty && updated['id'] == selected['id'])
          notes[noteIndex] = updated;
        _answer = result;
        _sending = false;
      });
      if (updated.isNotEmpty) await load();
    } catch (e) {
      if (!current()) return;
      setState(() {
        _sending = false;
        _askError = TenoModel.friendly(e);
        if (_question.text.isEmpty) _question.text = draft;
      });
    }
    if (_sameAccount && serial == _askSequence) _showAnswer();
  }

  Widget _citationLinks(List<Json> citations) => Wrap(
    spacing: 6,
    runSpacing: 4,
    children: [
      for (final c in citations)
        TextButton.icon(
          icon: const PrototypeIcon('link-2', size: 14),
          label: Text(
            [
              if (text(c['title']).isNotEmpty) text(c['title']),
              if (c['page'] != null)
                context.strings.pageNumber(text(c['page']))
              else if (c['start_ms'] != null)
                duration(c['start_ms']),
              if (text(c['title']).isEmpty &&
                  c['page'] == null &&
                  c['start_ms'] == null)
                ui(context, 'View source'),
            ].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          onPressed: () => openPersonalItem(context, widget.model, {
            'type': c['type'] ?? 'recording',
            'id': switch (c['type']) {
              'note' => c['note_id'],
              'file' => c['file_id'],
              _ => c['recording_id'],
            },
          }, c),
        ),
    ],
  );

  Widget _inlineAnswer() {
    final parts = rows(_answer['paragraphs']);
    Widget caption(String label) => Container(
      alignment: AlignmentDirectional.centerStart,
      constraints: const BoxConstraints(minHeight: 23.25),
      child: UiText(
        label,
        style: TextStyle(
          fontSize: 11,
          height: 1.64,
          letterSpacing: 0,
          color: _muted,
        ),
      ),
    );
    const prose = TextStyle(fontSize: 14, height: 1.75, letterSpacing: 0);
    return Container(
      key: _answerKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16, bottom: 52),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _sage,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          caption('Your question'),
          const SizedBox(height: 8),
          SelectableText(_asked, style: prose),
          const SizedBox(height: 16),
          if (_sending)
            const LinearProgressIndicator(minHeight: 2)
          else if (_askError.isNotEmpty)
            ErrorNotice(_askError, retry: _askAboutNote)
          else ...[
            caption(
              _answer['saved_note'] != null ? 'Summary rewritten' : 'Answer',
            ),
            const SizedBox(height: 8),
            if (_answer['sources_unavailable'] == true)
              const UiText('Sources unavailable')
            else if (parts.isEmpty) ...[
              SelectableText(text(_answer['answer']), style: prose),
              _citationLinks(rows(_answer['citations'])),
            ] else
              for (final (index, part) in parts.indexed) ...[
                if (index > 0) const SizedBox(height: 8),
                SelectableText(text(part['text']), style: prose),
                _citationLinks(rows(part['citations'])),
              ],
            const SizedBox(height: 16),
          ],
          if (!_sending)
            TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.standard,
              ),
              onPressed: () => setState(() {
                _asked = '';
                _answer = {};
                _askError = '';
                _inline.reset();
                _askSequence++;
              }),
              icon: const PrototypeIcon('chevron-up', size: 16),
              label: const UiText(
                'Collapse answer',
                style: TextStyle(fontSize: 12, height: 1.55),
              ),
            ),
        ],
      ),
    );
  }

  Widget _noteQuestion() {
    if (notes.isEmpty) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _paper,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x06000000),
              blurRadius: 18,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 42),
              child: TextField(
                key: const ValueKey('recording-question'),
                controller: _question,
                minLines: 1,
                maxLines: 3,
                maxLength: 500,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _askAboutNote(),
                decoration: InputDecoration(
                  hintText: ui(context, 'Give me the highlights…'),
                  counterText: '',
                  filled: false,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            Row(
              children: [
                SizedBox(
                  width: 32,
                  height: 44,
                  child: IconButton(
                    tooltip: ui(context, 'Add attachment'),
                    padding: EdgeInsets.zero,
                    onPressed: _addAttachment,
                    icon: const PrototypeIcon('plus', size: 18),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Semantics(
                      checked: _rewrite,
                      child: TextButton.icon(
                        key: const ValueKey('recording-rewrite'),
                        onPressed: _sending
                            ? null
                            : () => setState(() => _rewrite = !_rewrite),
                        icon: Icon(
                          _rewrite
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          size: 15,
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: _muted,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 44),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        label: const UiText(
                          'Summary rewrite',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: IconButton.filled(
                    tooltip: ui(context, 'Send'),
                    onPressed: _sending || _question.text.trim().isEmpty
                        ? null
                        : _askAboutNote,
                    style: IconButton.styleFrom(
                      fixedSize: const Size(40, 40),
                      disabledBackgroundColor: _green.withValues(alpha: .35),
                      disabledForegroundColor: _paper,
                    ),
                    icon: const PrototypeIcon('arrow-up', size: 18),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _recordingActions() async {
    final items = [
      ('rename', 'Rename', 'pencil'),
      ('move', 'Move to folder', 'folder-input'),
      ('create-note', 'New note', 'file-plus'),
      ('speakers', 'Name speakers', 'users'),
      ('transcribe', 'Transcribe again', 'audio-lines'),
      ('replace', 'Find & replace', 'search'),
      ('trim', 'Trim audio', 'scissors'),
      ('follow', follow ? 'Stop following audio' : 'Follow audio', 'scan-line'),
      ('copy', 'Copy to clipboard', 'copy'),
      ('export', 'Export as', 'share'),
      ('trash', 'Move to trash', 'trash-2'),
    ];
    final choice = await showRecordingSheet<String>(
      context,
      title: 'Recording actions',
      layout: RecordingSheetLayout.actions,
      heightFraction: .85,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (id, label, icon) in items)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              minTileHeight: 48,
              minLeadingWidth: 16,
              horizontalTitleGap: 14,
              dense: true,
              leading: PrototypeIcon(
                icon,
                size: 16,
                color: id == 'trash' ? _theme.colorScheme.error : _ink,
              ),
              title: UiText(
                label,
                style: TextStyle(
                  fontSize: 14,
                  color: id == 'trash' ? _theme.colorScheme.error : null,
                ),
              ),
              onTap: () => Navigator.pop(sheet, id),
            ),
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 48),
              visualDensity: VisualDensity.standard,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => Navigator.pop(sheet),
            child: const UiText('Cancel'),
          ),
        ],
      ),
    );
    if (_sameAccount && choice != null) await menu(choice);
  }

  Future<void> _readerOptions() async {
    final choice = await showRecordingSheet<String>(
      context,
      title: audio ? 'Source' : 'Note options',
      builder: (sheet) => Column(
        children: [
          for (final (id, label, icon) in [
            if (audio) ...[
              ('edited', 'Edited text', 'pencil'),
              ('audio', 'Open audio player', 'audio-lines'),
            ] else ...[
              ('versions', 'Version history', 'clock-3'),
              if (_chapters(_note).isNotEmpty &&
                  _scaffold.currentState?.hasEndDrawer == true)
                ('topics', 'Topics', 'list'),
              ('generate', 'Generate note', 'sparkles'),
              ('export-note', 'Export note', 'file-text'),
            ],
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: PrototypeIcon(icon, size: 18),
              title: UiText(label),
              trailing: const PrototypeIcon('chevron-right', size: 16),
              onTap: () => Navigator.pop(sheet, id),
            ),
        ],
      ),
    );
    if (!mounted || !_sameAccount || choice == null) return;
    if (choice == 'edited') {
      _switchVariant('edited');
      return;
    }
    if (choice == 'topics') {
      _scaffold.currentState?.openEndDrawer();
      return;
    }
    if (choice == 'audio') {
      await _player();
      return;
    }
    if (choice == 'export-note') {
      await showCoreSheet<void>(
        context,
        PersonalExportPage(
          widget.model,
          {
            ...record,
            'id': widget.id,
            'type': 'recording',
            'note_revision': _identity(_note).$2,
          },
          noteId: text(_note['id']),
          initialContent: 'note',
          sheet: true,
        ),
      );
      return;
    }
    await menu(choice);
  }

  Widget _readerInfo() {
    final note = _note;
    final revision = audio ? transcript['revision'] : _identity(note).$2;
    final caption = [
      if (revision != null) context.strings.versionLabel(text(revision)),
      if (!audio && noteGenerationLabel(object(note['data'])).isNotEmpty)
        noteGenerationLabel(object(note['data'])),
    ].join(' · ');
    return Padding(
      padding: EdgeInsets.only(top: 16, bottom: audio ? 9 : 7),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Tooltip(
          message: ui(context, audio ? 'Transcript actions' : 'Note options'),
          child: InkWell(
            key: const ValueKey('recording-reader-options'),
            onTap: _readerOptions,
            child: Text(
              caption.isEmpty
                  ? ui(context, audio ? 'Source' : 'Note')
                  : caption,
              style: TextStyle(fontSize: 11, height: 1.5, color: _muted),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabs() => Row(
    children: [
      for (final tab in [(true, 'Source'), (false, 'Notes')]) ...[
        if (!tab.$1) const SizedBox(width: 12),
        Expanded(
          child: Center(
            child: Semantics(
              selected: audio == tab.$1,
              button: true,
              child: InkWell(
                onTap: () => _tab(tab.$1),
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: 44,
                    minWidth: 44,
                  ),
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        width: 2,
                        color: audio == tab.$1 ? _green : Colors.transparent,
                      ),
                    ),
                  ),
                  child: UiText(
                    tab.$2,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      color: audio == tab.$1 ? _ink : _muted,
                      fontWeight: audio == tab.$1
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.of(context);
    final width = viewport.size.width - viewport.padding.horizontal;
    final chapters = audio || _section != 'summary'
        ? const <Json>[]
        : _chapters(_note);
    final showSidebar = chapters.isNotEmpty && width >= 880;
    final showTopicButton = chapters.isNotEmpty && !showSidebar;
    const sidebarWidth = 248.0;

    return Theme(
      data: _theme,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(color: _noteMenuOpen ? Colors.black26 : null),
        child: Scaffold(
          key: _scaffold,
          backgroundColor: _paper,
          endDrawer: showTopicButton ? _topicDrawer(chapters) : null,
          endDrawerEnableOpenDragGesture: false,
          appBar: AppBar(
            backgroundColor: _paper,
            foregroundColor: _ink,
            surfaceTintColor: Colors.transparent,
            toolbarHeight: MediaQuery.textScalerOf(context).scale(1) > 1.2
                ? 72
                : 52,
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(8),
              child: SizedBox(height: 8),
            ),
            leadingWidth: 44,
            titleSpacing: 0,
            leading: IconButton(
              tooltip: ui(context, 'Back to library'),
              icon: Transform.translate(
                offset: const Offset(0, 2),
                child: const PrototypeIcon('chevron-left', size: 16),
              ),
              onPressed: () => Navigator.maybePop(context),
            ),
            title: _tabs(),
            centerTitle: false,
            actions: [
              SizedBox(
                width: 40,
                child: IconButton(
                  tooltip: ui(context, 'Share recording'),
                  icon: Transform.translate(
                    offset: const Offset(0, 1),
                    child: const PrototypeIcon('share', size: 16),
                  ),
                  onPressed: record.isEmpty ? null : _share,
                ),
              ),
              SizedBox(
                width: 40,
                child: IconButton(
                  tooltip: ui(context, 'Recording options'),
                  icon: Transform.translate(
                    offset: const Offset(0, 2),
                    child: const PrototypeIcon('ellipsis', size: 16),
                  ),
                  onPressed: record.isEmpty ? null : _recordingActions,
                ),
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
                            child: GestureDetector(
                              onHorizontalDragStart: (_) => _swipeDistance = 0,
                              onHorizontalDragUpdate: (event) =>
                                  _swipeDistance += event.primaryDelta ?? 0,
                              onHorizontalDragEnd: (_) {
                                if (_swipeDistance.abs() >= 80)
                                  _tab(_swipeDistance > 0);
                              },
                              child: audio ? _transcriptView() : _notesView(),
                            ),
                          ),
                          if (audio)
                            _dock()
                          else if (_section == 'summary')
                            _noteQuestion(),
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
    _inline.reset();
    _pauseSource();
    personalRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _loadStamp++;
    _question.dispose();
    _search.dispose();
    _transcriptSearchFocus.dispose();
    _noteScroll.dispose();
    _transcriptScroll.dispose();
    super.dispose();
  }
}
