part of 'model.dart';

/// Presentation of the current card transfer. Only the host saves files.
class RecorderBatchFile {
  RecorderBatchFile(this.name, this.folder);
  final String name;
  String folder;
  String localId = '', recordingId = '';
  bool active = false, waiting = false;
  String? skippedReply;
  bool get skipped => skippedReply != null;
  int bytes = 0, received = 0, durationMs = 0;
  int? reportedBytesPerSecond;
  bool get saved => localId.isNotEmpty;
  double? get progress => saved
      ? 1
      : bytes > 0
      ? (received / bytes).clamp(0.0, .99)
      : null;
}

class RecorderSyncBatch {
  final _files = <(String, String), RecorderBatchFile>{};
  (String, String)? _owner;
  Set<String> _previousDrafts = {};
  String? _draftsJson;
  bool _running = false;
  String? expandedFolder;
  DateTime? _sampleAt;
  RecorderBatchFile? _sampleFile;
  int _sampleBytes = 0;
  double? bytesPerSecond;

  double? progress(List<RecorderBatchFile> files) {
    final included = files.where((f) => !f.skipped);
    if (included.isEmpty || included.any((f) => f.bytes <= 0)) return null;
    final total = included.fold<int>(0, (n, f) => n + f.bytes);
    final received = included.fold<int>(
      0,
      (n, f) => n + (f.saved ? f.bytes : f.received.clamp(0, f.bytes)),
    );
    final value = received / total;
    return included.every((f) => f.saved) ? 1 : value.clamp(0, .99).toDouble();
  }

  List<RecorderBatchFile> inFolder(String folder) =>
      _files.values.where((file) => file.folder == folder).toList();
  bool get hasFiles => _files.isNotEmpty;
  Iterable<RecorderBatchFile> get expandedSaved => _files.values.where(
    (file) => file.saved && file.folder == expandedFolder,
  );
  RecorderBatchFile? get currentFile {
    final pending = _files.values.where((f) => !f.saved && !f.skipped);
    return pending.where((f) => f.active).firstOrNull ?? pending.singleOrNull;
  }

  void update(RuntimeState state, String folder, bool transferring) {
    final device = state.device;
    final card = device.identifier.isNotEmpty
        ? device.identifier
        : text(device.rememberedIdentifier);
    final owner = (state.session.scope, card);
    final ownerChanged = _owner != owner || !state.session.signedIn;
    if (ownerChanged) {
      _owner = owner;
      _files.clear();
      _previousDrafts = {};
      _draftsJson = null;
      _running = false;
      expandedFolder = null;
    }
    if (!state.session.signedIn) return;
    final rows = jsonRows(device.filesJson);
    final tasks = rows.where((r) => r['sync_task'] == true);
    final skippedKeys = {
      for (final row in tasks)
        if (row['sync_skipped'] == true) (text(row['dir']), text(row['name'])),
    };
    _files.removeWhere(
      (key, file) => file.skipped && !skippedKeys.contains(key),
    );
    final running =
        transferring ||
        tasks.any((r) => r['sync_skipped'] != true) ||
        const {
          'waiting_device',
          'waiting_retry',
          'recovering',
        }.contains(device.syncStage);
    if (running && !_running) {
      // A transient empty snapshot may separate a disconnect and its retry.
      final resumes = tasks.any(
        (r) =>
            r['sync_skipped'] != true &&
            _files[(text(r['dir']), text(r['name']))]?.saved == false,
      );
      if (!resumes) {
        _files.clear();
        expandedFolder = null;
      }
    }
    _running = running;
    for (final file in _files.values) {
      file.active = false;
      file.waiting = false;
    }
    for (final task in tasks) {
      final name = text(task['name']);
      if (name.isEmpty) continue;
      final key = (text(task['dir']), name);
      final file = _files.putIfAbsent(
        key,
        () => RecorderBatchFile(name, text(task['folder_id'] ?? folder)),
      );
      final length = task['size'] ?? task['length'];
      if (length is num && length > 0) file.bytes = length.toInt();
      final durationMs = task['duration_ms'];
      final durationSeconds = task['duration'];
      if (durationMs is num && durationMs > 0) {
        file.durationMs = durationMs.toInt();
      } else if (durationSeconds is num && durationSeconds > 0) {
        file.durationMs = (durationSeconds * 1000).round();
      }
      final checkpoint = task['received'];
      if (checkpoint is num && file.bytes > 0) {
        file.received = checkpoint.toInt().clamp(0, file.bytes);
      }
      final rate = task['transfer_rate_bps'];
      file.reportedBytesPerSecond = rate is num && rate > 0
          ? rate.toInt()
          : null;
      file.active = task['sync_active'] == true;
      file.waiting = task['sync_waiting'] == true;
      file.skippedReply = task['sync_skipped'] == true
          ? text(task['sync_last_reply'])
          : null;
    }

    final active = _files.values.where((f) => f.active && !f.saved).firstOrNull;
    if (active != null && device.expectedBytes > 0) {
      active.bytes = device.expectedBytes;
      active.received = device.receivedBytes.clamp(0, active.bytes);
    }
    if (active == null ||
        !device.receiving ||
        active != _sampleFile ||
        active.received < _sampleBytes) {
      _sampleFile = active;
      _sampleAt = DateTime.now();
      _sampleBytes = active?.received ?? 0;
      bytesPerSecond = null;
    } else {
      final now = DateTime.now();
      final elapsed = now.difference(_sampleAt!).inMilliseconds;
      if (elapsed >= 600) {
        bytesPerSecond = (active.received - _sampleBytes) * 1000 / elapsed;
        _sampleBytes = active.received;
        _sampleAt = now;
      }
    }

    if (state.draftsJson != _draftsJson) {
      _draftsJson = state.draftsJson;
      final seen = <String>{};
      for (final draft in jsonRows(state.draftsJson)) {
        if (draft['source'] != 'jwd_ble' || text(draft['jwd_device']) != card)
          continue;
        final id = text(draft['id']);
        if (id.isEmpty) continue;
        seen.add(id);
        final key = (text(draft['jwd_directory']), text(draft['jwd_file']));
        final file = _files[key];
        if (file == null ||
            file.skipped ||
            (file.localId != id &&
                (ownerChanged || _previousDrafts.contains(id))))
          continue;
        file.localId = id;
        file.recordingId = text(draft['recording_id']);
        file.folder = text(draft['folder_id']);
        final durationMs = draft['duration_ms'];
        if (durationMs is num && durationMs > 0)
          file.durationMs = durationMs.toInt();
      }
      _previousDrafts = seen;
    }
    for (final row in rows.where((r) => r['sync_previously_saved'] == true)) {
      final key = (text(row['dir']), text(row['name']));
      if (_files[key]?.saved == false) _files.remove(key);
    }

    if (!running &&
        text(device.syncStage).isEmpty &&
        _files.values.any((f) => !f.saved && !f.skipped)) {
      expandedFolder = null;
    }
  }
}
