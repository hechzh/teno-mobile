import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../platform/runtime.g.dart';

part 'recorder_sync_batch.dart';

typedef Json = Map<String, dynamic>;

Json object(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};
List<Json> rows(Object? value) =>
    value is List ? value.map(object).toList() : [];
List<Json> jsonRows(String value) => rows(jsonDecode(value));
String text(Object? value) => value?.toString() ?? '';
String recordingStatus(Object? value) => switch (text(value)) {
  'local' => 'Saved on this phone',
  'queued' => 'Waiting to upload',
  'uploading' => 'Uploading',
  'processing' || 'transcribing' => 'Preparing transcript and summary',
  'transcribed' || 'uploaded' => 'Ready',
  'recording' => 'Recording',
  'failed' => 'Upload needs attention',
  'invalid' => 'Audio could not be verified',
  _ => text(value),
};
String requestId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

String duration(Object? value) {
  final seconds = ((value is num ? value : 0) / 1000).floor().clamp(0, 999999);
  return (seconds ~/ 60).toString().padLeft(2, '0') +
      ':' +
      (seconds % 60).toString().padLeft(2, '0');
}

String dateLabel(Object? value) {
  final date = DateTime.tryParse(text(value))?.toLocal();
  if (date == null) return '';
  return date.year.toString() +
      '-' +
      date.month.toString().padLeft(2, '0') +
      '-' +
      date.day.toString().padLeft(2, '0');
}

class TenoModel extends ChangeNotifier implements RuntimeEvents {
  TenoModel({
    RuntimeHost? host,
    this.webExperience = false,
    this.simulatesRecorder = false,
  }) : host = host ?? RuntimeHost();
  final RuntimeHost host;
  // Opt-in only for the independent browser host. Native behavior stays unchanged.
  final bool webExperience;
  final bool simulatesRecorder;
  RuntimeState? runtime;
  List<Json> recordings = [], folders = [];
  Json capabilities = {}, personalSettings = {};
  bool personalCore = false;
  String _workspace = 'personal', _workspaceOwner = '';
  String get workspaceId =>
      _workspaceOwner == runtime?.session.scope ? _workspace : 'personal';
  String? get workspaceFolder => workspaceId == 'personal' ? null : workspaceId;
  String get defaultNoteTemplate =>
      text(personalSettings['default_template_id']).isEmpty
      ? 'teno:brief'
      : text(personalSettings['default_template_id']);

  Future<void> restoreWorkspace() async {
    final owner = runtime?.session.scope ?? '';
    if (owner.isEmpty || _workspaceOwner == owner) return;
    var folder = '';
    if (!webExperience) {
      try {
        folder = text((await command('workspace_destination'))['folder_id']);
      } catch (_) {
        // Older native hosts use their built-in personal workspace.
      }
    }
    if (_disposed ||
        runtime?.session.scope != owner ||
        _workspaceOwner == owner)
      return;
    _workspace = folder.isEmpty ? 'personal' : folder;
    _workspaceOwner = owner;
  }

  Future<bool> selectWorkspace(String id) async {
    final owner = runtime?.session.scope ?? '';
    if (owner.isEmpty) return false;
    if (!webExperience) {
      await command('workspace_destination', {
        'scope': owner,
        'folder_id': id == 'personal' ? '' : id,
      });
    }
    if (_disposed || runtime?.session.scope != owner) return false;
    _workspaceOwner = owner;
    _workspace = id;
    recorderBatch.expandedFolder = null;
    return true;
  }

  // Device/browser UI preference, independent of account and audio language.
  String interfaceLanguage = 'system';
  String get outputLanguage =>
      (interfaceLanguage == 'zh' ||
          interfaceLanguage == 'system' &&
              WidgetsBinding.instance.platformDispatcher.locale.languageCode ==
                  'zh')
      ? 'zh-CN'
      : 'en-US';
  Json generationLanguage([String? override]) => {
    'output_language': override ?? outputLanguage,
    'output_language_origin': override == null ? 'interface' : 'override',
  };
  Future<void> loadInterfaceLanguage() async {
    try {
      final value = await command('interface_locale');
      final locale = text(value['locale']);
      if (['system', 'zh', 'en'].contains(locale)) interfaceLanguage = locale;
      if (!_disposed) notifyListeners();
    } catch (_) {
      /* Older hosts safely follow the device language. */
    }
  }

  Future<void> setInterfaceLanguage(String locale) async {
    if (!['system', 'zh', 'en'].contains(locale))
      throw ArgumentError.value(locale);
    await command('interface_locale', {'locale': locale});
    if (_disposed) return;
    interfaceLanguage = locale;
    notifyListeners();
  }

  String error = '';
  bool loading = false, moreAvailable = true;
  Timer? _processingTimer;
  bool _disposed = false;
  bool get signedIn => runtime?.session.signedIn ?? false;
  final recorderBatch = RecorderSyncBatch();
  void toggleRecorderBatch() {
    final folder = workspaceFolder ?? '';
    recorderBatch.expandedFolder = recorderBatch.expandedFolder == folder
        ? null
        : folder;
    notifyListeners();
  }

  List<Json> get drafts => runtime == null ? [] : jsonRows(runtime!.draftsJson);
  bool get syncingRecorder {
    final device = runtime?.device;
    return device?.receiving == true ||
        const [
          'preparing',
          'receiving',
          'verifying',
          'waiting_data',
          'waiting_end',
          'cleaning',
        ].contains(device?.syncStage) ||
        (runtime?.capture.source == 'device' &&
            runtime?.capture.phase == 'saving');
  }

  int _recorderHomeRequest = 0;
  int get recorderHomeRequest => _recorderHomeRequest;

  void showRecorderSyncOnHome() {
    recorderBatch.expandedFolder = null;
    _recorderHomeRequest++;
    notifyListeners();
  }

  Timer? _recorderDiscoveryTimer;
  bool _recorderForeground = false;
  String? _recorderRequestScope;

  void setRecorderForeground(bool active) {
    if ((webExperience && !simulatesRecorder) ||
        _disposed ||
        active == _recorderForeground)
      return;
    _recorderForeground = active;
    _scheduleRecorderDiscovery();
  }

  void _scheduleRecorderDiscovery() {
    _recorderDiscoveryTimer?.cancel();
    if (!_recorderForeground ||
        !signedIn ||
        (webExperience && !simulatesRecorder))
      return;
    unawaited(_discoverRecorder());
    _recorderDiscoveryTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(_discoverRecorder());
    });
  }

  Future<void> _discoverRecorder() async {
    final device = runtime?.device;
    final scope = runtime?.session.scope;
    if (_disposed ||
        !_recorderForeground ||
        !signedIn ||
        scope == null ||
        _recorderRequestScope == scope ||
        device == null ||
        device.connected ||
        device.busy ||
        device.scanning ||
        syncingRecorder ||
        capturing)
      return;
    _recorderRequestScope = scope;
    try {
      await host.controlDevice(DeviceAction.discoverSilently, '', '');
    } catch (_) {
      // Manual connection remains available in the device page.
    } finally {
      if (_recorderRequestScope == scope) _recorderRequestScope = null;
    }
  }

  bool get capturing => [
    'starting',
    'recording',
    'paused',
    'stopping',
    'saving',
    'interrupted',
  ].contains(runtime?.capture.phase);

  Future<void> initialize() async {
    RuntimeEvents.setUp(this);
    await loadInterfaceLanguage();
    try {
      changed(await host.snapshot());
      if (signedIn) {
        await loadPersonal();
        await refresh();
      }
    } catch (e) {
      error = friendly(e);
      notifyListeners();
    }
    _processingTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (signedIn &&
          !loading &&
          recordings.any(
            (r) =>
                ['queued', 'processing', 'transcribing'].contains(r['status']),
          )) {
        unawaited(refresh());
      }
    });
  }

  @override
  void changed(RuntimeState state) {
    if (_disposed) return;
    final previous = runtime;
    if (previous != null && state.sequence < previous.sequence) return;
    final accountChanged = previous?.session.scope != state.session.scope;
    if (accountChanged) {
      recordings = [];
      folders = [];
      error = '';
      personalSettings = {};
      capabilities = {};
      personalCore = false;
    }
    runtime = state;
    if (!webExperience || simulatesRecorder) {
      recorderBatch.update(state, workspaceFolder ?? '', syncingRecorder);
    }
    notifyListeners();
    if (accountChanged ||
        previous?.session.signedIn != state.session.signedIn) {
      _scheduleRecorderDiscovery();
    }
  }

  final Map<String, Future<Json>> _generations = {};
  final Map<String, String> _generationIds = {};
  Future<Json> api(String method, String path, [Json? body]) async {
    final generating =
        method == 'POST' &&
        ((path.startsWith('/api/v1/recordings/') && path.endsWith('/notes')) ||
            path == '/api/v1/notes/generate' ||
            (path.startsWith('/api/v1/notes/') &&
                path.endsWith('/regenerate')));
    if (generating && body != null && !body.containsKey('output_language'))
      body = {...body, ...generationLanguage()};
    if (generating && body?.containsKey('client_id') == true) {
      final intent = {...body!}..remove('client_id');
      final key = '${runtime?.session.scope}:$path:${jsonEncode(intent)}';
      final existing = _generations[key];
      if (existing != null) return existing;
      final proposedId = text(body['client_id']);
      final id = _generationIds.putIfAbsent(key, () => proposedId);
      final future = _request(method, path, {...intent, 'client_id': id})
          .then((result) {
            _generationIds.remove(key);
            return result;
          })
          .whenComplete(() {
            _generations.remove(key);
          });
      _generations[key] = future;
      return future;
    }
    return _request(method, path, body);
  }

  Future<Json> _request(String method, String path, [Json? body]) async {
    final scope = runtime?.session.scope;
    final result = await host.request(
      method,
      path,
      body == null ? null : jsonEncode(body),
    );
    if (scope != runtime?.session.scope)
      throw StateError('Account changed. Reload this page.');
    return object(jsonDecode(result));
  }

  Future<List<Json>> list(String path) async =>
      rows((await api('GET', path))['items']);

  Future<Json> command(String action, [Json? args]) async => object(
    jsonDecode(
      await host.platformCommand(
        action,
        args == null ? null : jsonEncode(args),
      ),
    ),
  );

  Future<void> loadPersonal() async {
    try {
      final native = await command('preferences');
      personalCore = native['personal_core'] == true;
      personalSettings = object(native['settings']);
      if (!_disposed) notifyListeners();
    } catch (_) {}
    try {
      capabilities = await api('GET', '/api/v1/capabilities');
      personalCore = personalCore || capabilities['personal_core'] == 1;
      if (personalCore) {
        personalSettings = await api('GET', '/api/v1/personal/preferences');
        await command('cache_preferences', personalSettings);
      }
    } catch (_) {
      /* Local recording remains available offline. */
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> updatePersonal(Json values) async {
    personalSettings = await api(
      'PATCH',
      '/api/v1/personal/preferences',
      values,
    );
    await command('cache_preferences', personalSettings);
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh({bool append = false}) async {
    if (!signedIn || loading) return;
    loading = true;
    error = '';
    notifyListeners();
    try {
      final offset = append ? recordings.length : 0;
      final values = await Future.wait([
        list('/api/v1/recordings?limit=50&offset=' + offset.toString()),
        list('/api/v1/folders?limit=200'),
      ]);
      recordings = append ? [...recordings, ...values[0]] : values[0];
      folders = values[1];
      moreAvailable = values[0].length == 50;
    } catch (e) {
      error = friendly(e);
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> signIn(String server, String username, String password) async {
    await host.login(server, username.trim(), password);
    changed(await host.snapshot());
    await loadPersonal();
    await refresh();
  }

  Future<void> signOut() async {
    await host.logout();
    changed(await host.snapshot());
  }

  static String friendly(Object error) {
    if (error is PlatformException) {
      final stable = switch (error.code.toUpperCase()) {
        'INVALID_CREDENTIALS' =>
          'Invalid username or password. Check your Teno account and try again.',
        'UNAUTHORIZED' ||
        'AUTH_EXPIRED' ||
        'HTTP_401' => 'Your session expired. Sign in again.',
        'FORBIDDEN' || 'HTTP_403' => 'You do not have access to this item.',
        'NOT_FOUND' || 'HTTP_404' => 'This item is no longer available.',
        'RATE_LIMITED' || 'HTTP_429' => 'Too many requests. Try again shortly.',
        'NETWORK_ERROR' =>
          'The network request failed. Check your connection and try again.',
        _ => null,
      };
      if (stable != null) return stable;
      final message = error.message;
      if (message == null ||
          message.length > 600 ||
          message.contains('Traceback') ||
          message.contains('Stack trace'))
        return 'The action could not be completed. Try again.';
      return message;
    }
    final value = error.toString();
    // Never put arguments, request bodies or authentication headers in UI errors.
    if (value.contains('PlatformException(')) {
      final parts = value.split(', ');
      if (parts.length > 1) return parts[1];
    }
    return value
        .replaceFirst(RegExp(r'^(Error|Exception):\s*'), '')
        .replaceFirst('Bad state: ', '');
  }

  @override
  void dispose() {
    _disposed = true;
    _processingTimer?.cancel();
    _recorderDiscoveryTimer?.cancel();
    RuntimeEvents.setUp(null);
    super.dispose();
  }
}
