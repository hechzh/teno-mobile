part of 'personal_home.dart';

extension _RecordingLibrary on _PersonalHomeState {
  Widget recordingNavigation() {
    final colors = Theme.of(context).colorScheme;
    final selected = section == 'Ask Teno'
        ? 1
        : section == 'Settings'
        ? 2
        : 0;
    const entries = [
      ('Home', 'Home', 'house'),
      ('Ask Teno', 'Assistant', 'sparkles'),
      ('Settings', 'Settings', 'settings'),
    ];
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        child: Row(
          children: [
            for (final (i, item) in entries.indexed)
              Expanded(
                child: Semantics(
                  key: ValueKey('primary-nav-${item.$1}'),
                  selected: i == selected,
                  button: true,
                  child: InkWell(
                    onTap: () => navigate(item.$1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 24,
                            child: Center(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: i == selected
                                      ? colors.secondaryContainer
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.all(
                                    i == selected ? 5 : 0,
                                  ),
                                  child: PrototypeIcon(
                                    item.$3,
                                    size: i == selected ? 6 : 16,
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          UiText(
                            item.$2,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.5,
                              color: colors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  DateTime? _recordedAt(Json item) => DateTime.tryParse(
    text(item['recorded_at'] ?? item['created_at']),
  )?.toLocal();

  String _dateHeading(DateTime? date) {
    if (date == null) return '';
    final locale = Localizations.localeOf(context).languageCode;
    return locale == 'zh'
        ? '${DateFormat('y年M月d日', locale).format(date)} · ${DateFormat.E(locale).format(date)}'
        : '${DateFormat.yMMMd(locale).format(date)} · ${DateFormat.E(locale).format(date)}';
  }

  String _rowMeta(Json item) {
    final date = _recordedAt(item);
    return [
      if (date != null) DateFormat.Hm().format(date),
      if (item['duration_ms'] is num)
        coreDuration(item['duration_ms'], context: context),
    ].join(' · ');
  }

  String _searchDate(Json item) {
    final date = _recordedAt(item);
    if (date == null) return '';
    final locale = Localizations.localeOf(context).languageCode;
    final day = locale == 'zh'
        ? DateFormat('M月d日E', locale).format(date)
        : DateFormat.MMMEd(locale).format(date);
    return '$day · ${_rowMeta(item)}';
  }

  double _localTop(BuildContext anchor) {
    final box = anchor.findRenderObject() as RenderBox;
    return box
        .localToGlobal(
          Offset.zero,
          ancestor: Overlay.of(context).context.findRenderObject(),
        )
        .dy;
  }

  Future<void> _folders(BuildContext anchor) async {
    final model = widget.model, scope = widget.model.runtime?.session.scope;
    final box = anchor.findRenderObject() as RenderBox;
    final top = _localTop(anchor) + box.size.height + 8;
    final value = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: const Color(0x44000000),
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (panel, _, _) {
        final colors = Theme.of(panel).colorScheme;
        final h = MediaQuery.sizeOf(panel).height;
        final maxHeight = math.max(90.0, h - 32);
        final naturalHeight =
            16 +
            44 * (workspaceFolders.length + 3) +
            (workspaceFolders.isEmpty ? 62 : 0) +
            10;
        final y = math.max(
          12.0,
          math.min(top, h - math.min(naturalHeight.toDouble(), maxHeight) - 16),
        );
        Widget action(
          String id,
          String label,
          String icon, {
          bool current = false,
        }) => Material(
          color: current ? colors.surfaceContainerLow : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: () => Navigator.pop(panel, id),
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    PrototypeIcon(icon, color: current ? colors.primary : null),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 15,
                          color: current ? colors.primary : colors.onSurface,
                        ),
                      ),
                    ),
                    if (current) PrototypeIcon('check', color: colors.primary),
                  ],
                ),
              ),
            ),
          ),
        );
        return Stack(
          children: [
            Positioned(
              top: y,
              left: 20,
              width: math.min(300, MediaQuery.sizeOf(panel).width - 40),
              child: Material(
                color: colors.surface,
                elevation: 8,
                shadowColor: const Color(0x33000000),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: h - y - 12),
                  child: ListView(
                    padding: const EdgeInsets.all(8),
                    shrinkWrap: true,
                    children: [
                      action(
                        '@all',
                        ui(panel, 'All folders'),
                        'folder-open',
                        current: true,
                      ),
                      if (workspaceFolders.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 20,
                          ),
                          child: UiText(
                            'No folders yet',
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      for (final folder in workspaceFolders)
                        action(
                          text(folder['id']),
                          text(folder['title']),
                          'folder',
                        ),
                      action('@new', ui(panel, 'New folder'), 'folder-plus'),
                      const Divider(height: 7),
                      TextButton(
                        onPressed: () => Navigator.pop(panel),
                        child: const UiText('Collapse folders'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    if (!mounted ||
        model.runtime?.session.scope != scope ||
        value == null ||
        value == '@all')
      return;
    if (value == '@new') {
      await perform(context, newFolder);
      return;
    }
    final folder = workspaceFolders.where((e) => e['id'] == value).firstOrNull;
    if (folder != null) await _openRow(folder);
  }

  Future<void> _openRow(Json item) async {
    await openPersonalItem(context, widget.model, item, null, workspaceFilter);
    if (mounted) await load(silent: true);
  }

  Widget recordingLibraryHome() {
    final colors = Theme.of(context).colorScheme, model = widget.model;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.brightness == Brightness.light
                  ? const Color(0xfff0f1eb)
                  : colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  PrototypeIcon('search', color: colors.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: Listenable.merge([
                        homeSearchFocus,
                        homeSearch,
                      ]),
                      builder: (ctx, _) {
                        final focus = homeSearchFocus.hasFocus;
                        return SizedBox(
                          height: 50,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: focus
                                  ? Border.all(
                                      color: colors.onSurface,
                                      width: 1.5,
                                    )
                                  : null,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: homeSearch,
                                    focusNode: homeSearchFocus,
                                    textInputAction: TextInputAction.search,
                                    autocorrect: false,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      height: 1.5,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: ui(
                                        context,
                                        'Search recordings',
                                      ),
                                      hintStyle: TextStyle(
                                        color: colors.onSurfaceVariant,
                                      ),
                                      isDense: true,
                                      filled: false,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                    ),
                                  ),
                                ),
                                if (focus && homeSearch.text.isNotEmpty)
                                  ExcludeSemantics(
                                    child: InkWell(
                                      onTap: () {
                                        homeSearch.clear();
                                        homeSearchFocus.requestFocus();
                                      },
                                      child: const Padding(
                                        padding: EdgeInsets.all(5),
                                        child: PrototypeIcon(
                                          'x',
                                          size: 12,
                                          color: Color(0xff3867a1),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  ValueListenableBuilder(
                    valueListenable: homeSearch,
                    builder: (_, value, _) => value.text.isEmpty
                        ? const SizedBox(width: 8)
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: SizedBox(
                              width: 44,
                              child: IconButton(
                                tooltip: ui(context, 'Clear search'),
                                icon: PrototypeIcon('x', color: colors.primary),
                                onPressed: () {
                                  homeSearch.clear();
                                  homeSearchFocus.requestFocus();
                                },
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: ValueListenableBuilder(
            valueListenable: homeSearch,
            builder: (_, input, _) {
              final query = input.text.trim().toLowerCase();
              bool matches(Json row) =>
                  query.isEmpty ||
                  [
                    row['title'],
                    _searchDate(row),
                    _dateHeading(_recordedAt(row)),
                  ].join(' ').toLowerCase().contains(query);
              final local = model.drafts.where(
                (draft) =>
                    text(draft['recording_id']).isEmpty &&
                    text(draft['file_id']).isEmpty &&
                    text(draft['folder_id']) == (model.workspaceFolder ?? '') &&
                    matches(draft),
              );
              final recent = items
                  .where(
                    (row) =>
                        row['type'] != 'folder' &&
                        text(row['recording_id']).isEmpty &&
                        matches(row),
                  )
                  .toList();
              return NotificationListener<ScrollNotification>(
                onNotification: (event) {
                  if (event.metrics.extentAfter < 120)
                    unawaited(_fetchMoreRecent());
                  return false;
                },
                child: RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    key: const PageStorageKey('recording-library'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 60),
                    children: [
                      if (loading) const LinearProgressIndicator(minHeight: 2),
                      if (error.isNotEmpty) ErrorNotice(error, retry: load),
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Builder(
                                builder: (anchor) => TextButton(
                                  onPressed: () => _folders(anchor),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(44, 50),
                                    foregroundColor: colors.onSurface,
                                    padding: EdgeInsets.zero,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const PrototypeIcon('folder-open'),
                                      const SizedBox(width: 10),
                                      const Flexible(
                                        child: UiText(
                                          'All folders',
                                          style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w600,
                                            height: 1.55,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const PrototypeIcon(
                                        'chevron-down',
                                        size: 16,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: ui(context, 'Import files'),
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 8),
                            icon: PrototypeIcon(
                              'upload',
                              color: colors.primary,
                            ),
                            onPressed: importFiles,
                          ),
                        ],
                      ),
                      for (final row in local) localDraftTile(row),
                      for (final (i, row) in recent.indexed) ...[
                        if (_recordedAt(row) != null &&
                            (i == 0 ||
                                _dateHeading(_recordedAt(row)) !=
                                    _dateHeading(_recordedAt(recent[i - 1]))))
                          Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: Text(
                              _dateHeading(_recordedAt(row)),
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                                letterSpacing: .3,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        Builder(
                          builder: (anchor) {
                            void menu() => unawaited(_rowMenu(row, anchor));
                            return DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: colors.outlineVariant,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Semantics(
                                      key: ValueKey('library-row-${row["id"]}'),
                                      container: true,
                                      button: true,
                                      child: InkWell(
                                        onTap: () => _openRow(row),
                                        onLongPress: menu,
                                        child: _recordingRow(row),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 38,
                                    child: IconButton(
                                      tooltip: ui(context, 'More'),
                                      icon: PrototypeIcon(
                                        'ellipsis',
                                        color: colors.onSurface,
                                      ),
                                      onPressed: menu,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                      if (!loading &&
                          recent.isEmpty &&
                          local.isEmpty &&
                          error.isEmpty)
                        if (query.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 48, 8, 38),
                            child: Center(
                              child: UiText(
                                'No matching recordings',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          )
                        else
                          EmptyState(
                            'No files in this workspace',
                            'Import a file to create your first note.',
                            action: FilledButton.icon(
                              onPressed: importFiles,
                              icon: const Icon(Icons.add),
                              label: const UiText('Import files'),
                            ),
                          ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        // The handoff leaves room between the scrolling library and its fixed navigation.
        SizedBox(
          height:
              (MediaQuery.sizeOf(context).height -
                      MediaQuery.viewInsetsOf(context).bottom -
                      620)
                  .clamp(0.0, 160.0),
        ),
      ],
    );
  }

  Widget _recordingRow(Json item, {bool preview = false}) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final type = text(item['type']), status = object(item['processing']);
    final kind = type == 'recording'
        ? context.strings.recordingFileType
        : ui(context, type == 'note' ? 'Note' : 'File');
    final small = TextStyle(
      fontSize: 12,
      height: 1.5,
      color: muted,
      letterSpacing: 0,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: preview ? 88 : 96),
      child: Padding(
        padding: preview
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 15)
            : const EdgeInsets.fromLTRB(4, 14, 4, 13.5),
        child: Row(
          crossAxisAlignment: preview
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: preview ? 0 : 3),
              child: PrototypeIcon(
                type == 'recording' ? 'mic' : 'file-text',
                color: muted,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text(item['title']).isEmpty
                        ? ui(context, 'Untitled')
                        : text(item['title']),
                    maxLines: preview ? 2 : null,
                    overflow: preview ? TextOverflow.ellipsis : null,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.55,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0,
                    ),
                  ),
                  if (_rowMeta(item).isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(_rowMeta(item), style: small),
                  ],
                  const SizedBox(height: 4),
                  Text('▱ $kind', style: small),
                  if (!preview &&
                      status.isNotEmpty &&
                      status['stage'] != 'complete')
                    ProcessingProgress(status, compact: true, browser: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _rowMenu(Json row, BuildContext anchor) async {
    final top = _localTop(anchor),
        model = widget.model,
        owner = model.runtime?.session.scope;
    final value = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: const Color(0x66172019),
      transitionDuration: const Duration(milliseconds: 130),
      pageBuilder: (panel, _, _) {
        bool exporting = false;
        return StatefulBuilder(
          builder: (panel, update) {
            final colors = Theme.of(panel).colorScheme,
                h = MediaQuery.sizeOf(panel).height;
            final items = exporting
                ? [
                    ('back', 'Back', 'arrow-left'),
                    ('audio', 'Export audio', 'audio-lines'),
                    ('transcript', 'Export transcript', 'file-text'),
                  ]
                : [
                    ('open', 'Open', 'square-arrow-out-up-right'),
                    ('rename', 'Edit title', 'pencil'),
                    ('export', 'Export', 'download'),
                    ('move', 'Move to folder', 'folder'),
                    if (row['type'] == 'recording')
                      ('tags', 'View tags', 'tag'),
                    if (row['is_primary'] != true) ...[
                      ('trash', 'Move to trash', 'trash-2'),
                      ('delete', 'Delete permanently', 'trash-2'),
                    ],
                  ];
            final menuHeight =
                152 +
                49.0 *
                    (4 +
                        (row['type'] == 'recording' ? 1 : 0) +
                        (row['is_primary'] != true ? 2 : 0));
            // Keep the preview at the row's initial menu position when switching to Export.
            final y = math.max(16.0, math.min(top, h - 16 - menuHeight));
            Widget card(Widget child) => Material(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              elevation: 6,
              shadowColor: const Color(0x33000000),
              clipBehavior: Clip.antiAlias,
              child: child,
            );
            return Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: y,
                  bottom: 0,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: card(
                            Semantics(
                              button: true,
                              child: InkWell(
                                onTap: () => Navigator.pop(panel, 'open'),
                                child: _recordingRow(row, preview: true),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 282),
                          child: card(
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final entry in items) ...[
                                    if (entry.$1 == 'delete')
                                      const Divider(height: 7),
                                    InkWell(
                                      onTap: () {
                                        if (entry.$1 == 'export' &&
                                            row['type'] == 'recording') {
                                          update(() => exporting = true);
                                          return;
                                        }
                                        if (entry.$1 == 'back') {
                                          update(() => exporting = false);
                                          return;
                                        }
                                        Navigator.pop(panel, entry.$1);
                                      },
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: 48,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          child: Row(
                                            children: [
                                              PrototypeIcon(
                                                entry.$3,
                                                color: entry.$1 == 'delete'
                                                    ? colors.error
                                                    : colors.onSurface,
                                              ),
                                              const SizedBox(width: 14),
                                              Expanded(
                                                child: UiText(
                                                  entry.$2,
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    height: 1.55,
                                                    color: entry.$1 == 'delete'
                                                        ? colors.error
                                                        : colors.onSurface,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    if (value == null || !mounted || model.runtime?.session.scope != owner)
      return;
    await perform(context, () async {
      final apiItems = [
        {'type': row['type'], 'id': row['id']},
      ];
      switch (value) {
        case 'open':
          await _openRow(row);
          return;
        case 'rename':
          final name = await _renameRecording(text(row['title']));
          if (name == null ||
              name.trim().isEmpty ||
              model.runtime?.session.scope != owner)
            return;
          await model.api(
            'PATCH',
            '/api/v1/library/items/${row['type']}/${row['id']}',
            {'title': name.trim()},
          );
        case 'move':
          final folder = await choosePersonalFolder(
            context,
            model,
            currentFolderId: text(row['folder_id']),
          );
          if (folder == null || model.runtime?.session.scope != owner) return;
          await model.api('POST', '/api/v1/library/batch', {
            'action': 'move',
            'items': apiItems,
            'folder_id': folder.isEmpty ? null : folder,
          });
        case 'delete':
          // Permanent deletion is valid only in Trash; leave its confirmation and local cleanup in the existing flow.
          if (!await confirm(
                context,
                'Move to trash?',
                'Open Trash to permanently delete this file.',
              ) ||
              !mounted ||
              model.runtime?.session.scope != owner)
            return;
          await model.api('POST', '/api/v1/library/batch', {
            'action': 'trash',
            'items': apiItems,
          });
          if (mounted)
            await push(
              context,
              PersonalListPage(model, title: 'Trash', trash: true),
            );
        case 'trash':
          await model.api('POST', '/api/v1/library/batch', {
            'action': 'trash',
            'items': apiItems,
          });
        case 'tags':
          await _viewTags(row, owner);
        default:
          await personalExport(
            context,
            model,
            row,
            initialContent: value == 'export' ? null : value,
          );
      }
      if (mounted) await load(silent: true);
    });
  }

  Future<String?> _renameRecording(String initial) {
    var draft = initial;
    return showDialog<String>(
      context: context,
      barrierColor: const Color(0x88000000),
      builder: (panel) {
        final colors = Theme.of(panel).colorScheme;
        void save() {
          if (draft.trim().isNotEmpty) Navigator.pop(panel, draft.trim());
        }

        final border = OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        );
        final actionStyle = TextButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size(46, 44),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.standard,
        );
        return Dialog(
          backgroundColor: colors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: SizedBox(
            width: math.min(280, MediaQuery.sizeOf(panel).width * .9),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const UiText(
                    'Rename',
                    style: TextStyle(
                      fontSize: 24,
                      height: 1.4,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 14.5),
                  TextFormField(
                    initialValue: initial,
                    autofocus: true,
                    onChanged: (v) => draft = v,
                    onFieldSubmitted: (_) => save(),
                    style: const TextStyle(fontSize: 16, height: 1.4),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: colors.surface,
                      isDense: true,
                      constraints: const BoxConstraints(minHeight: 45),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15.5,
                      ),
                      enabledBorder: border,
                      focusedBorder: border.copyWith(
                        borderSide: BorderSide(
                          color: colors.brightness == Brightness.light
                              ? const Color(0xff161616)
                              : colors.primary,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 23.5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        style: actionStyle,
                        onPressed: () => Navigator.pop(panel),
                        child: const UiText('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      TextButton(
                        style: actionStyle,
                        onPressed: save,
                        child: const UiText('Save'),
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
  }

  Future<void> _viewTags(Json row, String? owner) async {
    final model = widget.model;
    final recording = await model.api('GET', '/api/v1/recordings/${row['id']}');
    final ids = (recording['tags'] as List? ?? []).map(text).toSet();
    final names = <String>[];
    if (ids.isNotEmpty) {
      for (
        var offset = 0;
        mounted && model.runtime?.session.scope == owner;
        offset += 100
      ) {
        final tags = await model.list('/api/v1/tags?limit=100&offset=$offset');
        names.addAll(
          tags
              .where((tag) => ids.contains(text(tag['id'])))
              .map((t) => text(object(t['data'])['title'] ?? t['title']))
              .where((t) => t.isNotEmpty),
        );
        if (tags.length < 100 || names.length >= ids.length) break;
      }
    }
    if (!mounted || model.runtime?.session.scope != owner) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(child: heading('Tags')),
                IconButton(
                  tooltip: ui(sheet, 'Close'),
                  icon: const PrototypeIcon('x'),
                  onPressed: () => Navigator.pop(sheet),
                ),
              ],
            ),
            if (names.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: UiText('No tags'),
              )
            else
              for (final name in names)
                ListTile(
                  leading: const PrototypeIcon('tag'),
                  title: Text(name),
                ),
          ],
        ),
      ),
    );
  }
}
