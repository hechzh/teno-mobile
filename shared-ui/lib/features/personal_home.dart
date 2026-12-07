import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:intl/intl.dart';
import '../ui/prototype_icon.dart';
import '../ui/processing_progress.dart';

import 'package:flutter/material.dart';

import '../core/model.dart';
import '../ui/jwd_simulation.dart';
import '../l10n/ui_strings.dart';
import '../ui/widgets.dart';
import '../ui/personal_widgets.dart';
import 'routes/recorder.dart';
import 'personal_actions.dart';
import 'routes/personal_library.dart';
import 'routes/personal_import.dart';
import 'routes/personal_notes.dart';
import 'routes/personal_ask.dart';
import 'routes/personal_settings.dart';
import 'routes/personal_recording.dart';
import 'routes/personal_mcp.dart';

part 'recording_library_home.dart';

class PersonalHome extends StatefulWidget {
  const PersonalHome(this.model, {super.key, this.initialSection = 'Home'});
  final TenoModel model;
  final String initialSection;
  @override
  State<PersonalHome> createState() => _PersonalHomeState();
}

class _PersonalHomeState extends State<PersonalHome> {
  String section = 'Home', error = '', sort = 'created', lastRoute = '';
  List<Json> items = [];
  List<Json> workspaceFolders = [];
  List<Json> spaces = [];
  bool get workspacesSupported =>
      spaces.any((entry) => entry['id'] == 'personal');
  String? get workspaceFilter =>
      workspacesSupported ? widget.model.workspaceId : null;
  bool loading = true;
  int? selectedCount;
  int commandSequence = 0, loadSequence = 0;
  final libraryCommands = ValueNotifier<String>('');
  String _recentPath = '';
  int _recentOffset = 0;
  int? _pagingSequence;
  bool _moreRecent = false;
  final homeSearch = TextEditingController();
  final homeSearchFocus = FocusNode();
  final visited = <String>{'Home'};
  final recorderScroll = ScrollController();
  bool deviceMenuOpen = false;
  bool wasOnline = true;
  int recorderHomeRequest = 0;
  String? lastDraftsJson;
  Set<String> uploadedDrafts = {};
  Timer? timer;

  Set<String> uploadReceipts() => {
    for (final draft in widget.model.drafts)
      if (text(draft['recording_id']).isNotEmpty ||
          text(draft['file_id']).isNotEmpty)
        text(draft['id']),
  };

  @override
  void initState() {
    super.initState();
    section = widget.initialSection;
    visited.add(section);
    wasOnline = widget.model.runtime?.networkAvailable ?? true;
    recorderHomeRequest = widget.model.recorderHomeRequest;
    lastDraftsJson = widget.model.runtime?.draftsJson;
    uploadedDrafts = uploadReceipts();
    widget.model.addListener(runtimeChanged);
    homeSearch.addListener(_searchRecent);
    unawaited(load());
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (section == 'Home') unawaited(load(silent: true));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => route());
  }

  void runtimeChanged() {
    if (!mounted) return;
    setState(() {});
    if (recorderHomeRequest != widget.model.recorderHomeRequest) {
      recorderHomeRequest = widget.model.recorderHomeRequest;
      deviceMenuOpen = false;
      if (recorderScroll.hasClients) recorderScroll.jumpTo(0);
      if (section != 'Home') navigate('Home');
    }
    route();
    final state = widget.model.runtime;
    if (state == null) return;
    var refresh = state.networkAvailable && !wasOnline;
    wasOnline = state.networkAvailable;
    if (state.draftsJson != lastDraftsJson) {
      lastDraftsJson = state.draftsJson;
      final receipts = uploadReceipts();
      refresh = refresh || receipts.difference(uploadedDrafts).isNotEmpty;
      uploadedDrafts = receipts;
    }
    if (refresh && wasOnline && section == 'Home') {
      unawaited(load(silent: true));
    }
  }

  void route() {
    final value = widget.model.runtime?.openRoute ?? '';
    if (value.isEmpty || value == lastRoute || !mounted) return;
    lastRoute = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (value.startsWith('mcp:')) {
        final query =
            Uri.tryParse(value.substring(4))?.queryParameters ??
            <String, String>{};
        final id = query['connection'];
        if (id != null && RegExp(r'^[0-9a-f-]{36}$').hasMatch(id)) {
          unawaited(
            push(
              context,
              McpConnectionPage(
                widget.model,
                id,
                sourceKey: query['source'],
                snapshotId: query['snapshot'],
                chunk: int.tryParse(query['chunk'] ?? '') ?? 0,
              ),
            ),
          );
        }
      } else if (value.startsWith('recording:')) {
        unawaited(
          push(
            context,
            PersonalRecordingPage(widget.model, value.substring(10)),
          ),
        );
      } else if (value == 'halo:pair' && widget.model.simulatesRecorder) {
        unawaited(push(context, DevicePage(widget.model, beginPairing: true)));
      } else if (value.startsWith('imports:')) {
        unawaited(showPersonalImport(context, widget.model, pending: true));
      } else if (!widget.model.webExperience && value.startsWith('capture:')) {
        unawaited(showRecorder(context, widget.model));
      } else if (!widget.model.webExperience && value.startsWith('device:')) {
        if (widget.model.syncingRecorder) {
          showRecorderHome(context, widget.model);
        } else {
          unawaited(push(context, DevicePage(widget.model)));
        }
      }
    });
  }

  Future<void> load({bool silent = false}) async {
    final model = widget.model;
    if (model.simulatesRecorder) {
      if (loading && mounted) setState(() => loading = false);
      return;
    }
    final stamp = ++loadSequence, scope = model.runtime?.session.scope;
    bool current() =>
        mounted &&
        stamp == loadSequence &&
        scope == model.runtime?.session.scope;
    if (!silent && mounted) setState(() => loading = true);
    try {
      await model.restoreWorkspace();
      if (!current()) return;
      if (model.runtime?.networkAvailable == false) {
        setState(() {
          error = '';
          loading = false;
        });
        return;
      }
      List<Json> available;
      try {
        available = await model.list('/api/v1/personal/workspaces');
      } on Exception catch (e) {
        if (!e.toString().contains('NOT_FOUND') &&
            !e.toString().contains('404'))
          rethrow;
        available = [];
      }
      if (!current()) return;
      final supported = available.any((entry) => entry['id'] == 'personal');
      if (supported &&
          !available.any((entry) => entry['id'] == model.workspaceId)) {
        await model.selectWorkspace('personal');
        if (!current()) return;
      }
      final id = model.workspaceId;
      final scoped = supported
          ? '&workspace_id=' + Uri.encodeQueryComponent(id)
          : '';
      final recentPath =
          '/api/v1/library/items?sort=$sort&limit=100&include_stats=' +
          (model.capabilities['library_stats'] == 1).toString() +
          (supported ? '&type=recent_files' : '') +
          scoped;
      final values = await Future.wait([
        model.list(recentPath),
        model.list(
          '/api/v1/library/items?type=folder&sort=name&ascending=true'
                  '&limit=100&include_stats=true&folder_id=' +
              Uri.encodeQueryComponent(model.workspaceFolder ?? '') +
              scoped,
        ),
      ]);
      if (!current() || id != model.workspaceId) return;
      setState(() {
        spaces = available;
        final first = values[0];
        final keep =
            widget.model.webExperience &&
            silent &&
            recentPath == _recentPath &&
            _recentOffset > 100 &&
            first.length == 100;
        final seen = {for (final item in first) (item['type'], item['id'])};
        items = keep
            ? [
                ...first,
                ...items
                    .skip(100)
                    .where((i) => !seen.contains((i['type'], i['id']))),
              ]
            : first;
        _recentPath = recentPath;
        if (!keep) {
          _recentOffset = first.length;
          _moreRecent = first.length == 100;
        }
        _pagingSequence = null;
        workspaceFolders = values[1];
        error = '';
        loading = false;
      });
      _searchRecent();
    } catch (e) {
      if (current()) {
        setState(() {
          error = model.runtime?.networkAvailable == false
              ? ''
              : TenoModel.friendly(e);
          loading = false;
        });
      }
    }
  }

  void _searchRecent() {
    if (homeSearch.text.trim().isNotEmpty) unawaited(_fetchMoreRecent());
  }

  Future<void> _fetchMoreRecent() async {
    final model = widget.model,
        stamp = loadSequence,
        scope = model.runtime?.session.scope;
    if (!model.webExperience ||
        model.simulatesRecorder ||
        !_moreRecent ||
        loading ||
        _pagingSequence == stamp ||
        model.runtime?.networkAvailable == false)
      return;
    final path = _recentPath;
    _pagingSequence = stamp;
    bool current() =>
        mounted &&
        stamp == loadSequence &&
        path == _recentPath &&
        scope == model.runtime?.session.scope;
    try {
      do {
        final page = await model.list('$path&offset=$_recentOffset');
        if (!current()) return;
        setState(() {
          final seen = {for (final item in items) (item['type'], item['id'])};
          final fresh = page
              .where((i) => seen.add((i['type'], i['id'])))
              .toList();
          items = [...items, ...fresh];
          _recentOffset += page.length;
          _moreRecent = page.length == 100 && fresh.isNotEmpty;
        });
      } while (_moreRecent && homeSearch.text.trim().isNotEmpty);
    } catch (e) {
      if (current()) setState(() => error = TenoModel.friendly(e));
    } finally {
      if (current()) _pagingSequence = null;
    }
  }

  Future<void> chooseWorkspace(String id) async {
    if (id == '__add__') {
      final name = await inputDialog(context, 'New workspace');
      if (!mounted || name == null || name.trim().isEmpty) return;
      final scope = widget.model.runtime?.session.scope;
      final item = await widget.model.api(
        'POST',
        '/api/v1/personal/workspaces',
        {'title': name.trim(), 'client_id': requestId()},
      );
      if (!mounted || scope != widget.model.runtime?.session.scope) return;
      id = text(item['id']);
      if (id.isEmpty) return;
      spaces = [...spaces, item];
    }
    if (!await widget.model.selectWorkspace(id) || !mounted) return;
    setState(() {
      homeSearch.clear();
      items = [];
      workspaceFolders = [];
      selectedCount = null;
    });
    await load();
  }

  Widget workspacePicker() {
    final id = widget.model.workspaceId;
    final title = spaces
        .where((entry) => entry['id'] == id)
        .map((entry) => text(entry['title']))
        .firstOrNull;
    final label = id == 'personal' || title == null
        ? ui(context, 'Personal workspace')
        : title;
    return PopupMenuButton<String>(
      enabled: workspacesSupported || widget.model.webExperience,
      tooltip: ui(context, 'Switch workspace'),
      onSelected: (value) {
        if (value == '@library') {
          navigate('Library');
          return;
        }
        if (value == '@search') {
          unawaited(search());
          return;
        }
        perform(context, () => chooseWorkspace(value));
      },
      itemBuilder: (_) => [
        for (final space in spaces)
          CheckedPopupMenuItem(
            value: text(space['id']),
            checked: space['id'] == id,
            child: space['id'] == 'personal'
                ? const UiText('Personal workspace')
                : Text(text(space['title'])),
          ),
        if (widget.model.webExperience) ...[
          const PopupMenuItem(value: '@library', child: UiText('Library')),
          const PopupMenuItem(
            value: '@search',
            child: UiText('Search all files'),
          ),
        ],
        if (workspacesSupported) const PopupMenuDivider(),
        if (workspacesSupported)
          const PopupMenuItem(value: '__add__', child: UiText('New workspace')),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: widget.model.webExperience ? 24 : 22,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (widget.model.webExperience)
            const Text(
              '⌄',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            )
          else if (workspacesSupported)
            const Icon(Icons.keyboard_arrow_down, size: 18),
        ],
      ),
    );
  }

  Future<void> newFolder() async {
    final title = await inputDialog(context, 'New folder');
    if (!mounted || title == null || title.trim().isEmpty) return;
    final folder = widget.model.workspaceFolder;
    await widget.model.api('POST', '/api/v1/folders', {
      'title': title.trim(),
      if (folder != null) 'parent_id': folder,
    });
    await load();
  }

  void navigate(String value) => setState(() {
    section = value;
    visited.add(value);
    selectedCount = null;
  });
  Future<void> search() => push(
    context,
    PersonalSearchPage(widget.model, workspaceId: workspaceFilter),
  );
  Future<void> importFiles() async {
    await showPersonalImport(context, widget.model);
    if (mounted) await load();
  }

  Future<void> record() => requestRecording(context, widget.model);

  Widget libraryMenu() => PopupMenuButton<String>(
    tooltip: ui(context, 'Library options'),
    icon: const Icon(Icons.more_horiz),
    onSelected: (value) {
      if (value == 'trash') {
        unawaited(
          push(
            context,
            PersonalListPage(widget.model, title: 'Trash', trash: true),
          ),
        );
      } else {
        libraryCommands.value = '$value:${++commandSequence}';
      }
    },
    itemBuilder: (_) => [
      for (final v in [
        ('select', 'Select'),
        ('created:desc', 'Date created · newest'),
        ('modified:desc', 'Date modified · newest'),
        ('name:asc', 'Name'),
        ('trash', 'Trash'),
      ])
        PopupMenuItem(value: v.$1, child: UiText(v.$2)),
    ],
  );

  Widget sidebar() => Container(
    width: 232,
    decoration: BoxDecoration(
      border: Border(
        right: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
    ),
    child: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 28, 24, 32),
            child: UiText(
              'Teno',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w600,
                letterSpacing: -1,
              ),
            ),
          ),
          for (final row in [
            ('Home', Icons.home_outlined),
            ('Library', Icons.folder_outlined),
            ('Ask Teno', Icons.auto_awesome_outlined),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                selected: section == row.$1,
                selectedTileColor: Theme.of(
                  context,
                ).colorScheme.secondaryContainer,
                leading: Icon(row.$2, size: 22),
                title: UiText(row.$1 == 'Ask Teno' ? 'Assistant' : row.$1),
                onTap: () => navigate(row.$1),
              ),
            ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const UiText('Settings'),
              selected: section == 'Settings',
              selectedTileColor: Theme.of(
                context,
              ).colorScheme.secondaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              onTap: () => navigate('Settings'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Text(
              widget.model.runtime?.session.username ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: subtle(context)),
            ),
          ),
        ],
      ),
    ),
  );

  Widget recorderEntry() {
    final model = widget.model;
    final device = model.runtime!.device;
    final known =
        device.authorized || text(device.rememberedIdentifier).isNotEmpty;
    final label = ui(
      context,
      model.webExperience && !model.simulatesRecorder
          ? 'Halo'
          : known
          ? 'My recorder'
          : 'Add recorder',
    );
    final match = RegExp(r'^(\d{1,3})%').firstMatch(device.battery);
    final battery =
        device.authorized && match != null && int.parse(match[1]!) <= 100
        ? '${match[1]}%'
        : '';
    void open() => push(context, DevicePage(model));
    if (model.webExperience && !model.simulatesRecorder) {
      return IconButton(
        tooltip: label,
        onPressed: open,
        icon: const PrototypeIcon('radio-receiver'),
      );
    }
    if (model.simulatesRecorder) {
      final colors = recorderSyncColors(context);
      final charge = device.connected
          ? (battery.isNotEmpty ? battery : 'Halo')
          : ui(context, 'Not connected');
      return Semantics(
        expanded: deviceMenuOpen,
        button: true,
        label: '$label · $charge',
        child: Material(
          color: colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(14),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => deviceMenuOpen = !deviceMenuOpen),
            child: ExcludeSemantics(
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PrototypeIcon('disc-3', size: 16, color: colors.onSurface),
                    const SizedBox(width: 7),
                    Text(
                      charge,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(width: 7),
                    PrototypeIcon(
                      'chevron-down',
                      size: 16,
                      color: colors.onSurface,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: [label, if (battery.isNotEmpty) battery].join(', '),
        onTap: open,
        excludeSemantics: true,
        child: ActionChip(
          avatar: Icon(
            model.capturing &&
                    model.runtime!.capture.source == 'device' &&
                    !model.syncingRecorder
                ? Icons.graphic_eq
                : Icons.speaker_phone_outlined,
            size: 18,
          ),
          label: Text(
            battery.isNotEmpty
                ? battery
                : model.simulatesRecorder
                ? 'Halo'
                : '',
          ),
          onPressed: open,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide =
        widget.model.webExperience && MediaQuery.sizeOf(context).width >= 1000;
    if (widget.model.simulatesRecorder) {
      final model = widget.model;
      final device = model.runtime!.device;
      final known =
          device.authorized || text(device.rememberedIdentifier).isNotEmpty;
      final colors = recorderSyncColors(context);
      void openDevice({bool add = false}) {
        setState(() => deviceMenuOpen = false);
        unawaited(push(context, DevicePage(model, chooseDevice: add)));
      }

      Widget menuRow(Widget label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: label,
          ),
        ),
      );
      return Scaffold(
        body: SafeArea(
          child: ListView(
            controller: recorderScroll,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            children: [
              RecorderPreviewFrame(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: recorderEntry()),
                          const SizedBox(width: 12),
                          Text(
                            'Teno',
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.6,
                              letterSpacing: 1,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (deviceMenuOpen) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (known)
                                menuRow(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Halo',
                                        style: TextStyle(
                                          fontSize: 15,
                                          color: colors.onSurface,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      PrototypeIcon(
                                        'chevron-right',
                                        size: 13,
                                        color: colors.onSurface,
                                      ),
                                    ],
                                  ),
                                  () => openDevice(),
                                ),
                              menuRow(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    PrototypeIcon(
                                      'plus',
                                      size: 13,
                                      color: colors.onSurface,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        context.strings.haloAddDevice,
                                        style: TextStyle(
                                          fontSize: 15,
                                          color: colors.onSurface,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                () => openDevice(add: true),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 28),
                      UiText(
                        'Personal recordings',
                        style: TextStyle(
                          fontSize: 30,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 26),
                      if (!known && !model.recorderBatch.hasFiles)
                        menuRow(
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ui(context, 'Connect your Halo'),
                                  style: TextStyle(color: colors.primary),
                                ),
                              ),
                              PrototypeIcon(
                                'chevron-right',
                                color: colors.primary,
                              ),
                            ],
                          ),
                          () => openDevice(add: true),
                        ),
                      RecorderTransferStatus(model, showRecordings: true),
                    ],
                  ),
                ),
              ),
              RecorderSyncLab(model),
            ],
          ),
        ),
      );
    }
    final sections = ['Home', 'Library', 'Ask Teno', 'Tools', 'Settings'];
    final content = Scaffold(
      appBar: section == 'Ask Teno'
          ? null
          : AppBar(
              automaticallyImplyLeading: false,
              centerTitle: false,
              toolbarHeight: section == 'Home'
                  ? (widget.model.webExperience ? 78 : 74)
                  : 60,
              titleSpacing: section == 'Home' && widget.model.webExperience
                  ? 20
                  : null,
              title: section == 'Home'
                  ? workspacePicker()
                  : selectedCount == null
                  ? UiText(section)
                  : Text(context.strings.selectedCount(selectedCount!)),
              actions: [
                if (section == 'Home') ...[
                  recorderEntry(),
                  if (!widget.model.webExperience ||
                      widget.model.simulatesRecorder)
                    CoreAction(Icons.mic_none, 'Start recording', record),
                ],
                if (section == 'Library' && selectedCount == null) ...[
                  CoreAction(Icons.search, 'Search', search),
                  libraryMenu(),
                ],
                if (section == 'Library' && selectedCount != null)
                  TextButton(
                    onPressed: () =>
                        libraryCommands.value = 'done:${++commandSequence}',
                    child: const UiText('Done'),
                  ),
                const SizedBox(width: 12),
              ],
            ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: section == 'Ask Teno' ? 860 : 1040,
            ),
            child: IndexedStack(
              index: sections.indexOf(section),
              children: [
                home(),
                if (visited.contains('Library'))
                  PersonalListBody(
                    widget.model,
                    key: ValueKey(workspaceFilter),
                    root: true,
                    workspaceId: workspaceFilter,
                    commands: libraryCommands,
                    onSelectionChanged: (count) {
                      if (mounted) setState(() => selectedCount = count);
                    },
                  )
                else
                  const SizedBox.shrink(),
                if (visited.contains('Ask Teno'))
                  PersonalChatPage(widget.model, embedded: true)
                else
                  const SizedBox.shrink(),
                if (visited.contains('Tools'))
                  PersonalTemplates(widget.model)
                else
                  const SizedBox.shrink(),
                if (visited.contains('Settings'))
                  PersonalSettings(widget.model)
                else
                  const SizedBox.shrink(),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : widget.model.webExperience
          ? recordingNavigation()
          : NavigationBar(
              selectedIndex: section == 'Ask Teno'
                  ? 1
                  : section == 'Settings'
                  ? 2
                  : 0,
              onDestinationSelected: (i) =>
                  navigate(['Home', 'Ask Teno', 'Settings'][i]),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home_rounded),
                  label: ui(context, 'Home'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.auto_awesome_outlined),
                  label: ui(context, 'Assistant'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.settings_outlined),
                  label: ui(context, 'Settings'),
                ),
              ],
            ),
    );
    return PopScope(
      canPop: section == 'Home',
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) navigate('Home');
      },
      child: wide
          ? Scaffold(
              body: Row(
                children: [
                  sidebar(),
                  Expanded(child: content),
                ],
              ),
            )
          : content,
    );
  }

  Widget localDraftTile(Json draft) {
    final model = widget.model;
    final offlineRecorder =
        model.runtime?.networkAvailable == false &&
        draft['simulated'] != true &&
        draft['source'] == 'jwd_ble';
    return CoreTile(
      {
        ...draft,
        'type': draft['kind'] == 'file' ? 'file' : 'recording',
        if (offlineRecorder)
          'processing': {
            'stage': 'saved',
            'preserved': {'local_file': true},
            'waiting_reason':
                object(draft['processing'])['waiting_reason'] ==
                    'cloud_disabled'
                ? 'cloud_disabled'
                : 'network',
          },
      },
      offlineRecorder || draft['simulated'] == true
          ? null
          : () => push(context, PersonalLocalPage(model, text(draft['id']))),
    );
  }

  String _day(Json item) {
    final date = DateTime.tryParse(
      text(item['recorded_at'] ?? item['created_at']),
    )?.toLocal();
    return date == null
        ? ''
        : MaterialLocalizations.of(context).formatMediumDate(date);
  }

  Widget home() {
    final model = widget.model;
    if (model.webExperience && !model.simulatesRecorder)
      return recordingLibraryHome();
    final shown = model.recorderBatch.expandedSaved;
    final shownDrafts = shown.map((file) => file.localId).toSet();
    final shownRecordings = shown
        .map((file) => file.recordingId)
        .where((id) => id.isNotEmpty)
        .toSet();
    final recent = items
        .where(
          (item) =>
              item['type'] != 'folder' &&
              text(item['recording_id']).isEmpty &&
              !(item['type'] == 'recording' &&
                  shownRecordings.contains(item['id'])),
        )
        .take(10)
        .toList();
    final local = model.drafts
        .where(
          (draft) =>
              !shownDrafts.contains(draft['id']) &&
              text(draft['recording_id']).isEmpty &&
              text(draft['file_id']).isEmpty &&
              text(draft['folder_id']) == (model.workspaceFolder ?? ''),
        )
        .toList();
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(coreInset, 0, coreInset, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (loading) const LinearProgressIndicator(minHeight: 2),
          if (error.isNotEmpty) ErrorNotice(error, retry: load),
          Tooltip(
            message: ui(context, 'Search'),
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: search,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search, size: 18),
                      const SizedBox(width: 9),
                      UiText(
                        'Search',
                        style: TextStyle(color: subtle(context)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!model.webExperience) RecorderTransferStatus(model),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: PopupMenuButton<String>(
                    tooltip: ui(context, 'All folders'),
                    onSelected: (id) async {
                      if (id == '@all') {
                        navigate('Library');
                        return;
                      }
                      if (id == '@new') {
                        await perform(context, newFolder);
                        return;
                      }
                      final folder = workspaceFolders
                          .where((f) => f['id'] == id)
                          .firstOrNull;
                      if (folder != null && mounted) {
                        await openPersonalItem(
                          context,
                          model,
                          folder,
                          null,
                          workspaceFilter,
                        );
                        if (mounted) await load();
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: '@all',
                        child: UiText('View all'),
                      ),
                      for (final folder in workspaceFolders)
                        PopupMenuItem(
                          value: text(folder['id']),
                          child: Text(text(folder['title'])),
                        ),
                      const PopupMenuItem(
                        value: '@new',
                        child: UiText('New folder'),
                      ),
                    ],
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.folder_open_outlined, size: 20),
                        const SizedBox(width: 7),
                        Flexible(child: heading('All folders')),
                        const Icon(Icons.keyboard_arrow_down, size: 19),
                      ],
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => navigate('Library'),
                child: const UiText('View all'),
              ),
              CoreAction(
                Icons.file_upload_outlined,
                'Import files',
                importFiles,
              ),
              if (!model.webExperience)
                CoreAction(
                  Icons.calendar_month_outlined,
                  'Calendar',
                  () => push(context, PersonalCalendarPage(model)),
                ),
            ],
          ),
          if (MediaQuery.sizeOf(context).width >= 900 &&
              workspaceFolders.isNotEmpty)
            Wrap(
              spacing: 8,
              children: [
                for (final folder in workspaceFolders.take(6))
                  ActionChip(
                    label: Text(text(folder['title'])),
                    onPressed: () async {
                      await openPersonalItem(
                        context,
                        model,
                        folder,
                        null,
                        workspaceFilter,
                      );
                      if (mounted) await load();
                    },
                  ),
              ],
            ),
          const SizedBox(height: 8),
          if ((!model.webExperience || model.simulatesRecorder) &&
              model.capturing &&
              (!model.syncingRecorder ||
                  model.runtime!.capture.source != 'device'))
            TextButton.icon(
              onPressed: record,
              icon: const Icon(Icons.graphic_eq),
              label: Text(
                ui(context, 'Recording') +
                    ' · ' +
                    duration(model.runtime!.capture.elapsedMs),
              ),
            ),
          for (final draft in local) localDraftTile(draft),
          for (final (index, item) in recent.indexed) ...[
            if (_day(item).isNotEmpty &&
                (index == 0 || _day(recent[index - 1]) != _day(item)))
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(
                  _day(item),
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: subtle(context)),
                ),
              ),
            CoreTile(item, () async {
              await openPersonalItem(context, model, item);
              if (mounted) await load();
            }, showFolder: text(item['folder_title']).isNotEmpty),
          ],
          if (!loading &&
              recent.isEmpty &&
              local.isEmpty &&
              shownDrafts.isEmpty &&
              error.isEmpty &&
              !model.syncingRecorder)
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
    );
  }

  @override
  void dispose() {
    ++loadSequence;
    timer?.cancel();
    libraryCommands.dispose();
    homeSearch.removeListener(_searchRecent);
    homeSearch.dispose();
    homeSearchFocus.dispose();
    recorderScroll.dispose();
    widget.model.removeListener(runtimeChanged);
    super.dispose();
  }
}
