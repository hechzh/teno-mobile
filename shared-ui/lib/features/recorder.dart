import '../l10n/ui_strings.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/model.dart';
import '../ui/jwd_simulation.dart' show recorderSyncColors;
import '../ui/prototype_icon.dart';
import '../platform/runtime.g.dart';
import '../ui/widgets.dart';
import '../ui/personal_widgets.dart';
import 'detail.dart';
import 'generation_options.dart';
import 'personal_import.dart';
import 'note_halo.dart';

Future<void> startPhone(BuildContext context, TenoModel model) async =>
    perform(context, () async {
      if (!model.capturing)
        await model.host.startPhone(
          'Recording ' + dateLabel(DateTime.now().toIso8601String()),
        );
      model.changed(await model.host.snapshot());
      if (context.mounted) await showRecorder(context, model);
    });

void showRecorderHome(BuildContext context, TenoModel model) {
  model.showRecorderSyncOnHome();
  Navigator.of(context).popUntil((route) => route.isFirst);
}

Future<void> requestRecording(BuildContext context, TenoModel model) async {
  if (model.capturing || model.syncingRecorder) {
    return showRecorder(context, model);
  }
  final device = model.runtime!.device;
  if (device.authorized) {
    if (device.busy) return;
    return perform(context, () async {
      await model.host.controlDevice(DeviceAction.start, '', '');
      model.changed(await model.host.snapshot());
      if (context.mounted) await showRecorder(context, model);
    });
  }
  if (model.simulatesRecorder) {
    await push(context, DevicePage(model));
    return;
  }
  final choice = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    builder: (sheet) => Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MenuRow(
            Icons.speaker_phone_outlined,
            text(device.rememberedIdentifier).isEmpty
                ? 'Add recorder'
                : 'Reconnect recorder',
            () => Navigator.pop(sheet, false),
          ),
          MenuRow(
            Icons.phone_android,
            'Record with phone',
            () => Navigator.pop(sheet, true),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted || choice == null) return;
  if (choice) {
    await startPhone(context, model);
  } else {
    await push(context, DevicePage(model));
  }
}

Future<void> showRecorder(BuildContext context, TenoModel model) async {
  if (model.syncingRecorder &&
      (!model.capturing || model.runtime!.capture.source == 'device')) {
    showRecorderHome(context, model);
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: .20),
    builder: (_) => Padding(
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
            width: .7,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Material(
            color: Colors.transparent,
            child: RecorderSheet(model),
          ),
        ),
      ),
    ),
  );
}

// Only confirmed models use the complete radio name as their serial.
String recorderSerial(String name) {
  if (RegExp(r'^VTR7860_(?:[A-Za-z0-9-]+_)*[A-Za-z0-9-]+$').hasMatch(name) ||
      RegExp(r'^HQ-10_(?:[A-Za-z0-9-]+_)*[A-Za-z0-9]{11}$').hasMatch(name)) {
    return name;
  }
  // Existing hardware families expose a vendor-defined 11-character suffix.
  return RegExp(r'_([A-Za-z0-9]{11})$').firstMatch(name)?.group(1) ?? '';
}

String? recorderTransferError(BuildContext context, DeviceState device) {
  if (device.syncStage == 'cleanup_failed') {
    return ui(context, 'Could not remove some recorder files');
  }
  if (device.syncStage != 'failed') return null;
  if (device.status.contains('Could not verify the saved recording.')) {
    return ui(context, 'Could not verify the saved recording.');
  }
  final detail = statusText(context, device.status);
  if (detail.isNotEmpty &&
      (Localizations.localeOf(context).languageCode != 'zh' ||
          detail != device.status)) {
    return detail;
  }
  return ui(context, 'Recorder sync interrupted');
}

class RecorderTransferStatus extends StatelessWidget {
  const RecorderTransferStatus(
    this.model, {
    super.key,
    this.showRecordings = false,
  });
  final TenoModel model;
  final bool showRecordings;

  String _fileStatus(
    BuildContext context,
    RecorderBatchFile file,
    DeviceState device,
  ) {
    final strings = context.strings;
    if (file.saved) return strings.haloSyncDone;
    if (file.skipped) {
      return file.skippedReply == 'MCU&SHUT'
          ? strings.haloSkippedStopped
          : strings.haloSkippedReadError;
    }
    if (!device.connected || device.syncStage == 'waiting_device') {
      return strings.haloSyncWaitingRow;
    }
    if (file.waiting) return ui(context, 'Waiting to retry');
    if (!file.active) return strings.haloQueued;
    final progress = file.progress;
    return switch (device.syncStage) {
      'preparing' => strings.haloQueued,
      'waiting_data' => strings.haloWaitData,
      'waiting_retry' => ui(context, 'Waiting to retry'),
      'waiting_end' => strings.haloWaitEnd,
      'recovering' => strings.haloResuming,
      'verifying' => ui(context, 'Verifying complete recording'),
      _ =>
        progress == null
            ? strings.haloSystemTransferring
            : strings.haloSyncPercent((progress * 100).floor()),
    };
  }

  Widget _track(
    double? progress,
    double height,
    ColorScheme colors,
    Color track,
  ) => LinearProgressIndicator(
    value: progress,
    minHeight: height,
    color: colors.primary,
    backgroundColor: track,
    borderRadius: BorderRadius.circular(height),
    trackGap: 0,
    stopIndicatorRadius: 0,
  );

  Widget _recordingRow(
    BuildContext context,
    ColorScheme colors, {
    required String name,
    required int durationMs,
    required String status,
    required bool saved,
  }) {
    final seconds = durationMs ~/ 1000;
    final ss = (seconds % 60).toString().padLeft(2, '0');
    final length = seconds >= 3600
        ? context.strings.haloDurationHours(
            seconds ~/ 3600,
            ((seconds ~/ 60) % 60).toString().padLeft(2, '0'),
            ss,
          )
        : seconds >= 60
        ? context.strings.haloDurationMinutes(seconds ~/ 60, ss)
        : coreDuration(durationMs, context: context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 23),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(
              fontFamily: 'NotoSansSC',
              fontSize: 18,
              height: 1.6,
              letterSpacing: 0,
              color: saved ? colors.onSurface : colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 7),
          Text(
            [if (durationMs > 0) length, status].join('  ·  '),
            style: TextStyle(
              fontSize: 12,
              height: 1.6,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final device = model.runtime!.device;
    final stage = device.syncStage;
    final folder = model.workspaceFolder ?? '';
    final batch = model.recorderBatch;
    final files = batch.inFolder(folder);
    final saved = files.where((f) => f.saved).length;
    final skipped = files.where((f) => f.skipped && !f.saved).length;
    final error = recorderTransferError(context, device);
    final recovering = const {
      'waiting_data',
      'waiting_device',
      'waiting_retry',
      'waiting_end',
      'recovering',
    }.contains(stage);
    final working = model.syncingRecorder || recovering;
    final complete =
        !working &&
        error == null &&
        files.isNotEmpty &&
        saved + skipped == files.length;
    final visible =
        (!batch.hasFiles || files.isNotEmpty) &&
        (working || error != null || complete);
    if (!visible && !showRecordings) return const SizedBox.shrink();

    final current = batch.currentFile;
    final active = current?.folder == folder ? current : null;
    final progress = files.isNotEmpty
        ? batch.progress(files)
        : (device.receiving || recovering) && device.expectedBytes > 0
        ? (device.receivedBytes / device.expectedBytes).clamp(0.0, .99)
        : null;
    final expanded = files.isNotEmpty && batch.expandedFolder == folder;
    final strings = context.strings;
    final colors = recorderSyncColors(context);
    final muted = TextStyle(
      fontSize: 12,
      height: 1.6,
      color: colors.onSurfaceVariant,
    );
    final headline =
        error ??
        (complete
            ? (skipped > 0
                  ? strings.haloSyncWithSkips(saved, skipped)
                  : strings.haloSyncedCount(saved))
            : switch (stage) {
                'waiting_data' => strings.haloWaitData,
                'waiting_device' => strings.haloSyncDropped,
                'waiting_retry' => ui(context, 'Waiting to retry'),
                'waiting_end' => strings.haloWaitEnd,
                'recovering' => strings.haloResuming,
                'cleaning' => ui(
                  context,
                  'Removing saved recording from recorder',
                ),
                'verifying' => ui(context, 'Verifying complete recording'),
                _ =>
                  device.receiving && stage != 'preparing'
                      ? active == null
                            ? ui(context, 'Syncing from recorder')
                            : strings.haloSyncCurrent(
                                files.indexOf(active) + 1,
                                files.length,
                              )
                      : '${ui(context, 'Checking for recordings to sync')}…',
              });

    final rate =
        model.simulatesRecorder && active?.reportedBytesPerSecond != null
        ? active!.reportedBytesPerSecond!.toDouble()
        : batch.bytesPerSecond;
    String speed = '';
    if (stage == 'waiting_device') {
      speed = strings.haloSyncAwaitConnection;
    } else if (stage == 'preparing') {
      speed = strings.haloSyncChecking;
    } else if (device.receiving &&
        !recovering &&
        stage != 'verifying' &&
        (rate ?? 0) > 0) {
      final kib = rate! / 1024;
      final display = kib.toStringAsFixed(kib == kib.roundToDouble() ? 0 : 1);
      speed = model.simulatesRecorder
          ? strings.haloSyncPreviewSpeed(display)
          : '$display KB/s';
    }
    final count = model.simulatesRecorder
        ? strings.haloSyncTally(saved, files.length)
        : strings.haloSavedCount(saved, files.length);
    final showFallbackPercent =
        !model.simulatesRecorder &&
        !complete &&
        progress != null &&
        (files.isEmpty || recovering);
    final progressLabel = progress == null
        ? ''
        : '${(progress * 100).floor()}%';
    final open = files.isNotEmpty
        ? model.toggleRecorderBatch
        : error == null
        ? null
        : () => push(context, DevicePage(model));
    final visibleCopyIds = {
      if (visible)
        for (final file in files)
          if (file.saved) file.localId,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (visible)
          Container(
            padding: const EdgeInsets.only(top: 13, bottom: 17),
            decoration: BoxDecoration(
              border: Border.symmetric(
                horizontal: BorderSide(color: colors.outlineVariant),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  container: true,
                  button: open != null,
                  expanded: files.isEmpty ? null : expanded,
                  label: [
                    headline,
                    if (!complete && files.isNotEmpty) count,
                    if (!expanded && active != null && recovering) active.name,
                    if (!complete && progressLabel.isNotEmpty) progressLabel,
                    if (speed.isNotEmpty) speed,
                  ].join(' · '),
                  child: InkWell(
                    onTap: open,
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Padding(
                              padding: const EdgeInsets.only(top: 5, bottom: 9),
                              child: Row(
                                children: [
                                  if (error == null)
                                    PrototypeIcon(
                                      'refresh-cw',
                                      size: 17,
                                      color: colors.onSurface,
                                    )
                                  else
                                    Icon(
                                      Icons.sync_problem,
                                      size: 17,
                                      color: colors.error,
                                    ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      headline,
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.6,
                                        color: colors.onSurface,
                                      ),
                                    ),
                                  ),
                                  if (files.isNotEmpty)
                                    RotatedBox(
                                      quarterTurns: expanded ? 2 : 0,
                                      child: PrototypeIcon(
                                        'chevron-down',
                                        size: 17,
                                        color: colors.onSurface,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          if (working && error == null)
                            _track(
                              progress,
                              5,
                              colors,
                              colors.surfaceContainerLow,
                            ),
                          if (!complete &&
                              (files.isNotEmpty ||
                                  speed.isNotEmpty ||
                                  showFallbackPercent))
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 8,
                                children: [
                                  Text(
                                    [
                                      if (speed.isNotEmpty) speed,
                                      if (showFallbackPercent) progressLabel,
                                    ].join(' · '),
                                    style: muted,
                                  ),
                                  if (files.isNotEmpty)
                                    Text(count, style: muted),
                                ],
                              ),
                            ),
                          if (!model.simulatesRecorder &&
                              !expanded &&
                              active != null &&
                              recovering)
                            Text(active.name, style: muted),
                        ],
                      ),
                    ),
                  ),
                ),
                if (expanded)
                  Container(
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.fromLTRB(13, 16, 13, 4),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          strings.haloSyncQueueCount(files.length),
                          style: muted,
                        ),
                        for (final file in files)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: colors.outlineVariant,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  children: [
                                    Text(
                                      file.name,
                                      style: TextStyle(
                                        fontFamily: 'NotoSansSC',
                                        fontSize: 13,
                                        height: 1.6,
                                        letterSpacing: 0,
                                        color: colors.onSurface,
                                      ),
                                    ),
                                    Text(
                                      _fileStatus(context, file, device),
                                      style: muted.copyWith(
                                        color: colors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                if (!file.skipped) ...[
                                  const SizedBox(height: 9),
                                  _track(
                                    file.progress ?? 0,
                                    3,
                                    colors,
                                    colors.outlineVariant,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(strings.haloSyncSequential, style: muted),
                        ),
                      ],
                    ),
                  ),
                if (stage == 'waiting_retry' &&
                    device.connected &&
                    !device.busy)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: () => perform(
                        context,
                        () =>
                            model.host.controlDevice(DeviceAction.sync, '', ''),
                      ),
                      child: Text(strings.haloRetryNow),
                    ),
                  ),
                if (error != null && files.isNotEmpty)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: () => push(context, DevicePage(model)),
                      child: Text(strings.haloDeviceDetails),
                    ),
                  ),
              ],
            ),
          ),
        if (showRecordings) ...[
          if (visible && !expanded)
            for (final file in files)
              _recordingRow(
                context,
                colors,
                name: file.name,
                durationMs: file.durationMs,
                status: _fileStatus(context, file, device),
                saved: file.saved,
              ),
          for (final draft in model.drafts)
            if (text(draft['folder_id']) == folder &&
                text(draft['id']).isNotEmpty &&
                visibleCopyIds.add(text(draft['id'])))
              _recordingRow(
                context,
                colors,
                name: text(draft['title'] ?? draft['jwd_file']),
                durationMs: (draft['duration_ms'] as num?)?.toInt() ?? 0,
                status: strings.haloSyncDone,
                saved: true,
              ),
        ],
      ],
    );
  }
}

class DevicePage extends StatefulWidget {
  const DevicePage(
    this.model, {
    super.key,
    this.selectedHardwareId = '',
    this.chooseDevice = false,
    this.beginPairing = false,
  });
  final bool chooseDevice, beginPairing;
  final TenoModel model;
  final String selectedHardwareId;
  @override
  State<DevicePage> createState() => _DevicePageState();
}

class _DevicePageState extends State<DevicePage> {
  TenoModel get model => widget.model;
  bool initiating = false;
  int scanAttempt = 0;
  bool showNearby = false;
  bool helpOpen = false;
  bool chargingHelp = false;
  bool startedConnection = false;
  String deviceError = '';
  String syncError = '';
  @override
  void dispose() {
    final device = model.runtime?.device;
    if (startedConnection &&
        device != null &&
        !device.authorized &&
        (device.scanning || device.busy || device.connected)) {
      unawaited(
        model.host
            .controlDevice(DeviceAction.disconnect, '', '')
            .catchError((_) {}),
      );
    }
    super.dispose();
  }

  Future<bool> command(
    DeviceAction action, {
    String id = '',
    String name = '',
  }) async {
    if (action == DeviceAction.disconnect || action == DeviceAction.unpair) {
      scanAttempt++;
      startedConnection = false;
      if (initiating) setState(() => initiating = false);
    }
    if (deviceError.isNotEmpty) setState(() => deviceError = '');
    try {
      if (const [
        DeviceAction.scan,
        DeviceAction.compatibilityScan,
        DeviceAction.connect,
        DeviceAction.probe,
      ].contains(action)) {
        startedConnection = true;
      }
      await model.host.controlDevice(action, id, name);
      return true;
    } catch (e) {
      if (mounted) {
        setState(() {
          if (action == DeviceAction.sync) {
            syncError = TenoModel.friendly(e);
          } else {
            deviceError = TenoModel.friendly(e);
          }
        });
      }
      return false;
    }
  }

  Future<void> connectAutomatically([
    DeviceAction action = DeviceAction.scan,
  ]) async {
    if (initiating || !model.signedIn) return;
    final scope = model.runtime!.session.scope;
    final attempt = ++scanAttempt;
    setState(() {
      initiating = true;
      deviceError = '';
      helpOpen = false;
      chargingHelp = false;
    });
    try {
      // Prepare the existing device key. Previously saved connections can work offline.
      try {
        if (!model.simulatesRecorder)
          await model
              .api('POST', '/api/v1/recorders/prepare', {})
              .timeout(const Duration(seconds: 2));
      } catch (_) {}
      if (!mounted ||
          attempt != scanAttempt ||
          !model.signedIn ||
          model.runtime!.session.scope != scope ||
          ModalRoute.of(context)?.isCurrent == false)
        return;
      final device = model.runtime!.device;
      if (!device.connected && !device.busy && !device.scanning)
        await command(action);
    } finally {
      if (mounted && attempt == scanAttempt) setState(() => initiating = false);
    }
  }

  Future<void> restoreDeviceCode(String id, String name) async {
    if (!model.signedIn) return;
    final scope = model.runtime!.session.scope;
    final key = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const UiText('Restore original device code'),
        content: TextField(
          controller: key,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          maxLength: 16,
          decoration: const InputDecoration(
            label: UiText('Original 16-character key'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const UiText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const UiText('Use original key'),
          ),
        ],
      ),
    );
    final value = key.text;
    key.clear();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    key.dispose();
    if (accepted != true ||
        !mounted ||
        !model.signedIn ||
        scope != model.runtime!.session.scope)
      return;
    await perform(context, () => model.host.bindDevice(id, name, value, false));
  }

  Future<void> confirmPhysicalRecorder(Json row) async {
    final owner = model.runtime!.session.scope;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const UiText('Authorize this recorder'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text(row['name']),
              style: Theme.of(dialog).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            const UiText(
              'Confirm that this is the recorder for your pending operation. Teno will verify its authorization and hardware ID before continuing.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const UiText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const UiText('Confirm and authorize'),
          ),
        ],
      ),
    );
    if (!mounted ||
        accepted != true ||
        !model.signedIn ||
        model.runtime!.session.scope != owner)
      return;
    await perform(
      context,
      () => model.command('recorder_identity_compat', {
        'address': row['address'],
        'compat_token': row['compat_token'],
        'confirm': true,
        if (widget.selectedHardwareId.isNotEmpty)
          'selected_hardware_id': widget.selectedHardwareId,
      }),
    );
  }

  Future<void> sync() async {
    if (syncError.isNotEmpty) setState(() => syncError = '');
    if (await command(DeviceAction.sync) && mounted) {
      showRecorderHome(context, model);
    }
  }

  Future<void> unpair() async {
    final scope = model.runtime!.session.scope;
    final accepted = await confirm(
      context,
      'Unpair recorder?',
      'The recorder will be removed from this phone. Recordings on the card and in Teno are kept.',
    );
    if (accepted && mounted && model.runtime?.session.scope == scope) {
      await command(DeviceAction.unpair);
    }
  }

  List<Widget> connectionHelp(DeviceState device, {required bool remembered}) {
    final connecting = initiating || device.busy || device.scanning;
    final nearby = jsonRows(device.candidatesJson)
        .where(
          (row) =>
              text(row['address']).isNotEmpty &&
              (row['scan_source'] != 'remembered' ||
                  row['gatt_status'] == 'verified'),
        )
        .toList();
    final rejected = nearby
        .where(
          (row) =>
              row['key_rejected'] == true &&
              row['gatt_status'] == 'verified' &&
              (device.identifier.isEmpty ||
                  row['address'] == device.identifier),
        )
        .firstOrNull;
    final physical = device.connected && !connecting
        ? nearby
              .where(
                (row) =>
                    row['address'] == device.identifier &&
                    row['gatt_status'] == 'verified' &&
                    row['operation_compat'] == true &&
                    row['identity_timeout'] == true &&
                    text(row['compat_token']).isNotEmpty,
              )
              .firstOrNull
        : null;
    return [
      if (physical != null)
        FilledButton.icon(
          onPressed: () => confirmPhysicalRecorder(physical),
          icon: const Icon(Icons.bluetooth_connected),
          label: const UiText('Authorize this recorder'),
        ),
      if (connecting && startedConnection) ...[
        const LinearProgressIndicator(minHeight: 3),
        TextButton(
          onPressed: () => command(DeviceAction.disconnect),
          child: const UiText('Cancel connection'),
        ),
      ] else if (!connecting && !device.connected) ...[
        FilledButton(
          onPressed: remembered
              ? () => command(
                  DeviceAction.connect,
                  id: text(device.rememberedIdentifier),
                  name: text(device.rememberedName),
                )
              : connectAutomatically,
          child: UiText(
            remembered
                ? 'Reconnect recorder'
                : startedConnection
                ? 'Retry connection'
                : 'Scan for recorders',
          ),
        ),
        if (remembered)
          TextButton(
            onPressed: connectAutomatically,
            child: const UiText('Scan for recorders'),
          )
        else if (defaultTargetPlatform == TargetPlatform.android)
          TextButton(
            onPressed: () =>
                connectAutomatically(DeviceAction.compatibilityScan),
            child: const UiText('Compatibility scan'),
          ),
      ] else if (startedConnection)
        TextButton(
          onPressed: () => command(DeviceAction.disconnect),
          child: const UiText('Disconnect'),
        ),
      if (!connecting && rejected != null)
        TextButton(
          onPressed: () => restoreDeviceCode(
            text(rejected['address']),
            text(rejected['name']),
          ),
          child: const UiText('Restore original device code'),
        ),
      if (!connecting && !device.connected && nearby.isNotEmpty) ...[
        TextButton(
          onPressed: () => setState(() => showNearby = !showNearby),
          child: Text(
            showNearby
                ? ui(context, 'Hide other devices')
                : context.strings.otherDeviceCount(nearby.length),
          ),
        ),
        if (showNearby)
          for (final row in nearby)
            ListTile(
              title: Text(
                text(row['name']).isEmpty ||
                        row['name'] == 'Unnamed Bluetooth device'
                    ? text(row['address'])
                    : text(row['name']),
              ),
              subtitle: Text(
                statusText(
                  context,
                  text(row['probe_error']).isNotEmpty
                      ? text(row['probe_error'])
                      : switch (row['gatt_status']) {
                          'verified' => 'Recording service verified · Connect',
                          'unsupported' => 'Recording service unavailable',
                          _ => 'Ready for device verification',
                        },
                ),
              ),
              enabled: row['gatt_status'] != 'unsupported',
              onTap: () => command(
                row['gatt_status'] == 'verified'
                    ? DeviceAction.connect
                    : DeviceAction.probe,
                id: text(row['address']),
                name: text(row['name']),
              ),
            ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: model,
    builder: (context, _) {
      if (!model.signedIn) {
        return const PageFrame(
          title: 'Recorder',
          child: Center(child: UiText('Sign in to continue.')),
        );
      }
      if (model.webExperience || model.simulatesRecorder) {
        return HaloDevicePage(
          model,
          chooseDevice: widget.chooseDevice,
          beginPairing: widget.beginPairing,
        );
      }
      final device = model.runtime!.device;
      final remembered = text(device.rememberedIdentifier).isNotEmpty;
      final known = remembered || device.authorized;
      final sameDevice = device.identifier == device.rememberedIdentifier;
      final name = device.authorized && device.name.isNotEmpty
          ? device.name
          : !device.authorized || sameDevice
          ? text(device.rememberedName)
          : '';
      final serial = recorderSerial(name);
      final failure = recorderTransferError(context, device);
      final busy = initiating || device.busy || device.scanning;
      final canManage =
          !busy &&
          (!model.capturing || model.runtime!.capture.phase == 'interrupted');
      final canTransfer = device.authorized && !busy && !model.capturing;
      final transferring = device.authorized && model.syncingRecorder;
      final missing =
          startedConnection &&
          !busy &&
          !device.connected &&
          (device.status.startsWith('No JWD recorder found') ||
              device.status.startsWith('Your last recorder is unavailable') ||
              device.status.startsWith('No recorder found') ||
              device.status == 'No recorders found');
      final guiding = !device.connected && (helpOpen || missing);
      final status = deviceError.isNotEmpty
          ? statusText(context, deviceError)
          : missing
          ? context.strings.haloNotFound
          : device.authorized
          ? ui(context, 'Recorder connected')
          : startedConnection && failure == null
          ? statusText(context, device.status)
          : ui(context, 'Recorder not connected');
      return PageFrame(
        title: 'Halo',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          children: [
            if (guiding)
              HaloConnectionGuide(
                charging: chargingHelp,
                onSwitch: () => setState(() => chargingHelp = !chargingHelp),
              )
            else
              const HaloIllustration(height: 148),
            if (!known && !guiding)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: UiText(
                  'Turn on your JWD recorder and keep it close to this phone.',
                  textAlign: TextAlign.center,
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                status,
                style: TextStyle(color: subtle(context)),
                textAlign: TextAlign.center,
              ),
            ),
            if (!device.authorized)
              ...connectionHelp(device, remembered: remembered),
            if (!device.connected && !guiding && !busy)
              TextButton.icon(
                onPressed: () => setState(() => helpOpen = true),
                icon: const Icon(Icons.help_outline),
                label: Text(context.strings.haloConnectHelp),
              ),
            if (guiding && !busy)
              TextButton(
                onPressed: () => Navigator.maybePop(context),
                child: Text(context.strings.haloConnectLater),
              ),
            if (known) ...[
              if (failure != null)
                MenuRow(
                  Icons.sync_problem,
                  'Transfer to Teno',
                  canTransfer ? sync : null,
                  subtitle: failure,
                ),
              const Divider(),
              MenuRow(
                Icons.battery_std_outlined,
                'Battery',
                () => push(
                  context,
                  PageFrame(
                    title: 'Battery',
                    child: AnimatedBuilder(
                      animation: model,
                      builder: (context, _) {
                        final battery = model.runtime!.device.battery;
                        return ListView(
                          padding: const EdgeInsets.all(22),
                          children: [
                            const HaloIllustration(height: 138),
                            Text(
                              battery.isEmpty
                                  ? ui(context, 'Not received')
                                  : statusText(context, battery),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineLarge,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                trailing: Text(
                  device.authorized
                      ? statusText(context, device.battery)
                      : ui(context, 'Not received'),
                ),
              ),
              MenuRow(
                Icons.numbers,
                'Serial number',
                null,
                subtitle: serial.isEmpty ? 'Not available yet' : serial,
              ),
              MenuRow(
                Icons.system_update_outlined,
                'Firmware update',
                () => push(context, RecorderFirmwarePage(model)),
              ),
              const Divider(),
              if (failure == null)
                MenuRow(
                  Icons.sync,
                  'Transfer to Teno',
                  transferring
                      ? () => showRecorderHome(context, model)
                      : canTransfer
                      ? sync
                      : null,
                  subtitle: syncError.isNotEmpty
                      ? statusText(context, syncError)
                      : failure,
                  trailing: Icon(
                    Icons.chevron_right,
                    color: canTransfer || transferring
                        ? subtle(context)
                        : Theme.of(context).disabledColor,
                  ),
                ),
              const Divider(),
              MenuRow(
                Icons.search,
                'Find recorder',
                () => push(
                  context,
                  Builder(
                    builder: (detail) => PageFrame(
                      title: 'Find recorder',
                      child: ListView(
                        padding: const EdgeInsets.all(22),
                        children: [
                          UiText(
                            'Find recorder',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 12),
                          const UiText(
                            'Check the device name and serial number on your Halo.',
                          ),
                          const SizedBox(height: 16),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const UiText('Device name'),
                            trailing: const Text('Halo'),
                          ),
                          if (serial.isNotEmpty)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const UiText('Serial number'),
                              subtitle: Text(serial),
                            ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => Navigator.pop(detail),
                            child: const UiText('Done'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (device.authorized)
                OutlinedButton(
                  onPressed: canManage
                      ? () => command(DeviceAction.disconnect)
                      : null,
                  child: const UiText('Disconnect'),
                ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: canManage ? unpair : null,
                child: const UiText('Unpair recorder'),
              ),
            ] else if (!model.webExperience)
              TextButton(
                onPressed: () => startPhone(context, model),
                child: const UiText('Record with phone'),
              ),
          ],
        ),
      );
    },
  );
}

class RecorderFirmwarePage extends StatelessWidget {
  const RecorderFirmwarePage(this.model, {super.key});
  final TenoModel model;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: model,
    builder: (context, _) {
      final device = model.runtime!.device;
      final firmware = text(device.firmwareVersion).trim();
      return PageFrame(
        title: 'Firmware update',
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            MenuRow(
              Icons.memory_outlined,
              'Current firmware',
              null,
              subtitle: firmware.isEmpty ? 'Not received' : firmware,
            ),
            const Divider(),
            const UiText('No firmware package is available in Teno.'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: device.authorized && !device.busy && !model.capturing
                  ? () => perform(
                      context,
                      () => model.host.controlDevice(
                        DeviceAction.refresh,
                        '',
                        '',
                      ),
                    )
                  : null,
              child: const UiText('Read firmware version'),
            ),
          ],
        ),
      );
    },
  );
}

class RecorderSheet extends StatefulWidget {
  const RecorderSheet(this.model, {super.key});
  final TenoModel model;
  @override
  State<RecorderSheet> createState() => _RecorderSheetState();
}

class _RecorderSheetState extends State<RecorderSheet> {
  late final notes = TextEditingController(
    text: widget.model.runtime?.capture.notes,
  );
  Timer? debounce;
  bool writing = false;
  String ownerId = '';
  String template = '@default';
  String? outputLanguage;
  bool optionsTouched = false;
  bool returningToHome = false;
  @override
  void initState() {
    super.initState();
    ownerId = widget.model.runtime!.capture.localId;
    if (ownerId.isNotEmpty) unawaited(restoreOptions());
  }

  Future<void> restoreOptions() async {
    try {
      final value = await widget.model.command('note_template', {
        'id': ownerId,
      });
      if (mounted && !optionsTouched)
        setState(() {
          template = text(value['template_id']).isEmpty
              ? '@default'
              : text(value['template_id']);
          outputLanguage = value['output_language_origin'] == 'override'
              ? text(value['output_language'])
              : null;
        });
    } catch (_) {
      /* Older hosts keep defaults. */
    }
  }

  Future<void> saveOptions() async {
    final id = widget.model.runtime!.capture.localId;
    if (id.isNotEmpty)
      await widget.model.command('note_template', {
        'id': id,
        'template_id': template,
        ...widget.model.generationLanguage(outputLanguage),
      });
  }

  Future<void> save() async {
    final id = widget.model.runtime!.capture.localId;
    if (id.isNotEmpty) ownerId = id;
    if (ownerId.isNotEmpty)
      await widget.model.host.saveNotes(ownerId, notes.text);
  }

  Future<void> control(bool stop) async => perform(context, () async {
    if (stop &&
        !await confirm(
          context,
          'Stop recording?',
          'The complete recording will be saved on this phone. Your cloud processing preference will apply.',
        ))
      return;
    debounce?.cancel();
    await save();
    // A preference write must never prevent the recorder from saving audio.
    if (stop) {
      try {
        await saveOptions();
      } catch (_) {}
    }
    final c = widget.model.runtime!.capture;
    if (c.source == 'device') {
      await widget.model.host.controlDevice(
        stop
            ? DeviceAction.stop
            : c.phase == 'paused'
            ? DeviceAction.resume
            : DeviceAction.pause,
        '',
        '',
      );
    } else {
      await widget.model.host.controlPhone(
        stop
            ? PhoneAction.stop
            : c.phase == 'paused'
            ? PhoneAction.resume
            : PhoneAction.pause,
      );
    }
  });
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.model,
    builder: (context, _) {
      final c = widget.model.runtime!.capture;
      if (c.source == 'device' &&
          widget.model.syncingRecorder &&
          !returningToHome &&
          ModalRoute.isCurrentOf(context) == true) {
        returningToHome = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (ModalRoute.isCurrentOf(context) == true) {
            showRecorderHome(context, widget.model);
          } else {
            returningToHome = false;
          }
        });
        return const SizedBox.shrink();
      }
      final active =
          ['recording', 'paused'].contains(c.phase) &&
          (c.source != 'device' || !widget.model.runtime!.device.busy);
      final finished = !widget.model.capturing;
      final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
      return SizedBox(
        height:
            MediaQuery.sizeOf(context).height *
            (keyboardOpen
                ? .94
                : MediaQuery.textScalerOf(context).scale(1) > 1.2
                ? .92
                : .82),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            0,
            22,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 4,
                  margin: const EdgeInsets.only(top: 6, bottom: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(74, 42),
                      shape: const StadiumBorder(),
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerLowest,
                    ),
                    onPressed: active ? () => control(false) : null,
                    child: UiText(c.phase == 'paused' ? 'Resume' : 'Pause'),
                  ),
                  Flexible(
                    child: Text(
                      duration(c.elapsedMs),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(64, 42),
                      shape: const StadiumBorder(),
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerLowest,
                    ),
                    onPressed: active ? () => control(true) : null,
                    child: const UiText('Stop'),
                  ),
                ],
              ),
              if (!keyboardOpen && active)
                GenerationOptions(
                  widget.model,
                  template: template,
                  language: outputLanguage,
                  onLanguage: (value) async {
                    optionsTouched = true;
                    final old = outputLanguage;
                    outputLanguage = value;
                    try {
                      await saveOptions();
                      if (mounted) setState(() {});
                    } catch (_) {
                      outputLanguage = old;
                      rethrow;
                    }
                  },
                  onTemplate: (value) async {
                    optionsTouched = true;
                    final old = template;
                    template = value;
                    try {
                      await saveOptions();
                      if (mounted) setState(() {});
                    } catch (_) {
                      template = old;
                      rethrow;
                    }
                  },
                ),
              if (!keyboardOpen &&
                  finished &&
                  c.localId.isNotEmpty &&
                  !c.localId.startsWith('jwd:'))
                TextButton(
                  onPressed: () =>
                      push(context, PersonalLocalPage(widget.model, c.localId)),
                  child: const UiText('Saved recording & template'),
                ),
              if (!keyboardOpen) ...[
                const SizedBox(height: 14),
                const UiText(
                  'Recording highlights',
                  style: TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.w300,
                    color: muted,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                if (!['recording', 'paused'].contains(c.phase))
                  Text(
                    statusText(context, c.status),
                    style: const TextStyle(fontSize: 12, color: muted),
                  ),
              ],
              Expanded(
                child: ListView(
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: UiText(
                        'Transcription starts after recording is saved and uploaded. Cloud processing settings apply.',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ),
                    if (writing || notes.text.isNotEmpty)
                      TextField(
                        controller: notes,
                        minLines: 4,
                        maxLines: null,
                        onChanged: (_) {
                          debounce?.cancel();
                          debounce = Timer(
                            const Duration(milliseconds: 400),
                            () => unawaited(perform(context, save)),
                          );
                        },
                        decoration: const InputDecoration(
                          hint: UiText('Type main ideas'),
                        ),
                      ),
                    if (!writing && notes.text.isEmpty)
                      Column(
                        children: [
                          for (final hint in [
                            (Icons.outlined_flag, 'Mark key moments'),
                            (Icons.edit_outlined, 'Type main ideas'),
                          ])
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.outlineVariant,
                                      ),
                                    ),
                                    child: Icon(
                                      hint.$1,
                                      color: subtle(context),
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      ui(context, hint.$2),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: subtle(context),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              if (keyboardOpen)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    child: const UiText('Close keyboard'),
                  ),
                )
              else if (c.phase == 'interrupted')
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      final navigator = Navigator.of(context);
                      navigator.pop();
                      navigator.push(
                        MaterialPageRoute<void>(
                          builder: (_) => DevicePage(widget.model),
                        ),
                      );
                    },
                    child: const UiText('Reconnect recorder'),
                  ),
                )
              else if (finished)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      await perform(context, save);
                      if (!context.mounted) return;
                      final navigator = Navigator.of(context);
                      navigator.pop();
                      final id = c.localId;
                      if (id.isNotEmpty && !id.startsWith('jwd:'))
                        unawaited(
                          navigator.push(
                            MaterialPageRoute<void>(
                              builder: (_) => LocalPage(widget.model, id),
                            ),
                          ),
                        );
                    },
                    child: const UiText('Done'),
                  ),
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Column(
                      children: [
                        CoreAction(
                          Icons.edit_outlined,
                          'Type note',
                          () => setState(() => writing = true),
                          size: 60,
                        ),
                        const SizedBox(height: 8),
                        const UiText(
                          'Type',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        CoreAction(
                          Icons.flag_outlined,
                          'Add highlight',
                          active
                              ? () {
                                  final addition =
                                      '[' +
                                      duration(c.elapsedMs) +
                                      '] Highlight';
                                  notes.text = notes.text.isEmpty
                                      ? addition
                                      : notes.text + '\n' + addition;
                                  setState(() => writing = true);
                                  unawaited(perform(context, save));
                                }
                              : null,
                          size: 60,
                        ),
                        const SizedBox(height: 8),
                        const UiText(
                          'Highlight',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        ),
      );
    },
  );
  @override
  void dispose() {
    debounce?.cancel();
    if (ownerId.isNotEmpty)
      unawaited(
        widget.model.host
            .saveNotes(ownerId, notes.text)
            .catchError((Object _) {}),
      );
    notes.dispose();
    super.dispose();
  }
}
