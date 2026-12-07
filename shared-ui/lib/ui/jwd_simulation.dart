import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/model.dart';
import '../l10n/ui_strings.dart';
import '../features/routes/recorder.dart' show DevicePage;
import 'prototype_icon.dart';
import 'widgets.dart';

/// Developer controls for the browser recorder. The device pages receive their usual runtime events.
class JwdSimulationControl extends StatelessWidget {
  const JwdSimulationControl(this.model, {super.key});
  final TenoModel model;

  Future<void> open(BuildContext context, {bool onDevicePage = false}) async {
    if (!model.simulatesRecorder) {
      await perform(context, () async {
        await model.command('jwd_mode', {'enabled': true});
      });
      return;
    }
    final state = await model.command('jwd_debug', {'action': 'state'});
    if (!context.mounted) return;
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Text(
              zh ? 'JWD 模拟器' : 'JWD simulator',
              style: Theme.of(sheet).textTheme.titleLarge,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Text(context.strings.haloPreviewHelp),
          ),
          for (final item in [
            ('lock', 'Lock screen preview'),
            ('island', 'Dynamic Island preview'),
          ])
            ListTile(
              leading: Icon(
                item.$1 == 'lock' ? Icons.lock_outline : Icons.phone_iphone,
              ),
              title: UiText(item.$2),
              onTap: () => Navigator.pop(sheet, item.$1),
            ),
          SwitchListTile(
            title: Text(zh ? '设备在附近' : 'Recorder in range'),
            value: state['available'] == true,
            onChanged: (_) => Navigator.pop(sheet, 'range'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: DropdownButtonFormField<String>(
              initialValue: state['outcome'] as String? ?? 'found',
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.strings.haloSimulatorOutcome,
              ),
              items: [
                for (final item in [
                  ('found', context.strings.haloSimulatorFound),
                  ('missing', context.strings.haloSimulatorMissing),
                  ('bound', context.strings.haloSimulatorBound),
                ])
                  DropdownMenuItem(value: item.$1, child: Text(item.$2)),
              ],
              onChanged: (value) {
                if (value != null) Navigator.pop(sheet, 'outcome_$value');
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: DropdownButtonFormField<String>(
              initialValue: state['batteryScene'] as String? ?? 'normal',
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.strings.haloDemoBattery,
              ),
              items: [
                for (final item in [
                  ('normal', context.strings.haloSimulatorNormalPower),
                  ('low', context.strings.haloSimulatorLowPower),
                  ('charging', context.strings.haloSimulatorCharging),
                  ('unknown', context.strings.haloSimulatorUnknownPower),
                  ('offline', context.strings.haloSimulatorOffline),
                ])
                  DropdownMenuItem(value: item.$1, child: Text(item.$2)),
              ],
              onChanged: (value) {
                if (value != null) Navigator.pop(sheet, 'battery_$value');
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.bluetooth_connected),
            title: Text(context.strings.haloDemoReconnect),
            enabled: state['connected'] != true,
            onTap: () => Navigator.pop(sheet, 'reconnect'),
          ),
          SwitchListTile(
            title: Text(zh ? '下次传输校验失败' : 'Fail next transfer verification'),
            value: state['failNext'] == true,
            onChanged: (_) => Navigator.pop(sheet, 'failure'),
          ),
          ListTile(
            leading: const Icon(Icons.bluetooth_disabled),
            title: Text(zh ? '模拟蓝牙掉线' : 'Drop Bluetooth connection'),
            enabled: state['connected'] == true,
            onTap: () => Navigator.pop(sheet, 'drop'),
          ),
          for (final fault in [
            ('stall', '中途停顿 45 秒', 'Stall for 45 seconds'),
            ('timeout', '中途停顿 60 秒', 'Stall for 60 seconds'),
            ('device_stop', '录音卡停止传输', 'Recorder stops transfer'),
            ('wrong_file', '文件数据不匹配', 'Mismatched file data'),
            ('early_end', '结束信号先到', 'Early end signal'),
            ('missing_end', '结束信号缺失', 'Missing end signal'),
          ])
            ListTile(
              title: Text(zh ? fault.$2 : fault.$3),
              onTap: () => Navigator.pop(sheet, fault.$1),
            ),
          ListTile(
            leading: const Icon(Icons.restart_alt),
            title: Text(zh ? '重置模拟设备' : 'Reset simulated recorder'),
            onTap: () => Navigator.pop(sheet, 'reset'),
          ),
          ListTile(
            leading: const Icon(Icons.close),
            title: Text(zh ? '退出模拟' : 'Exit simulator'),
            onTap: () => Navigator.pop(sheet, 'exit'),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'lock' || choice == 'island') {
      await openSurface(context, choice, state: state);
      return;
    }
    await perform(context, () async {
      if (choice == 'exit') {
        await model.command('jwd_mode', {'enabled': false});
      } else {
        await model.command('jwd_debug', {'action': choice});
        if (!onDevicePage &&
            context.mounted &&
            (choice.startsWith('battery_') || choice.startsWith('outcome_'))) {
          await push(context, DevicePage(model));
        }
      }
    });
  }

  Future<void> openSurface(
    BuildContext context,
    String surface, {
    Json? state,
  }) async {
    final debug =
        state ?? await model.command('jwd_debug', {'action': 'state'});
    if (!context.mounted) return;
    final returned = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _SystemSyncPreview(
          model,
          surface: surface,
          appearanceDate:
              DateTime.tryParse(text(debug['appearanceDate'])) ??
              DateTime.now(),
        ),
      ),
    );
    if (returned == true && context.mounted) {
      model.showRecorderSyncOnHome();
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    final title = zh ? 'JWD 连接模拟器' : 'JWD connection simulator';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.bug_report_outlined),
      title: Text(title),
      subtitle: Text(
        model.simulatesRecorder
            ? (zh ? '模拟模式已开启' : 'Simulation active')
            : context.strings.haloPreviewHelp,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => open(context),
    );
  }
}

ColorScheme recorderSyncColors(BuildContext context) {
  final base = Theme.of(context).colorScheme;
  final dark = base.brightness == Brightness.dark;
  return base.copyWith(
    surface: Color(dark ? 0xff1b201d : 0xfffafbf9),
    onSurface: Color(dark ? 0xffe9eeeb : 0xff242a26),
    onSurfaceVariant: Color(dark ? 0xffb1bab4 : 0xff778078),
    outlineVariant: Color(dark ? 0xff384139 : 0xffe3e7e1),
    surfaceContainerLow: Color(dark ? 0xff26332b : 0xffeef2ec),
    primary: Color(dark ? 0xffa9c7b1 : 0xff41674e),
  );
}

class RecorderPreviewFrame extends StatelessWidget {
  const RecorderPreviewFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final colors = recorderSyncColors(context);
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 410, minHeight: 640),
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(26),
          color: colors.surface,
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

class RecorderSyncLab extends StatelessWidget {
  const RecorderSyncLab(
    this.model, {
    super.key,
    this.surface = 'app',
    this.onSurface,
  });
  final TenoModel model;
  final String surface;
  final ValueChanged<String>? onSurface;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final connected = model.runtime?.device.connected == true;
    final colors = recorderSyncColors(context);
    final small = TextStyle(
      fontSize: 13,
      height: 1.6,
      color: colors.onSurfaceVariant,
    );
    final control = JwdSimulationControl(model);
    Widget command(String action, String label, {bool enabled = true}) =>
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 44),
            foregroundColor: colors.onSurface,
            side: BorderSide(color: colors.outlineVariant),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
            textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontSize: 13,
              height: 1.6,
              fontWeight: FontWeight.w400,
              letterSpacing: 0,
            ),
          ),
          onPressed: !enabled
              ? null
              : () => perform(
                  context,
                  () => model.command('jwd_debug', {'action': action}),
                ),
          child: Text(label),
        );
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 410),
        padding: const EdgeInsets.fromLTRB(10, 18, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text(strings.haloPreviewSurface, style: small),
                DropdownButton<String>(
                  value: surface,
                  borderRadius: BorderRadius.circular(9),
                  items: [
                    for (final item in [
                      ('app', strings.haloPreviewInApp),
                      ('lock', strings.haloPreviewLock),
                      ('island', strings.haloPreviewIsland),
                    ])
                      DropdownMenuItem(
                        value: item.$1,
                        child: Text(item.$2, style: small),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null || value == surface) return;
                    if (onSurface != null) {
                      onSurface!(value);
                    } else {
                      control.openSurface(context, value);
                    }
                  },
                ),
                IconButton(
                  tooltip: ui(context, 'JWD connection simulator'),
                  onPressed: () => control.open(context),
                  icon: const Icon(Icons.tune, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                command('range', strings.haloSimDisconnect, enabled: connected),
                command(
                  'reconnect',
                  strings.haloSimReconnect,
                  enabled: !connected,
                ),
                command('reset', strings.haloSimRestart),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              strings.haloSyncPreviewInfo,
              style: small.copyWith(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _SystemSyncPreview extends StatefulWidget {
  const _SystemSyncPreview(
    this.model, {
    required this.surface,
    required this.appearanceDate,
  });
  final TenoModel model;
  final String surface;
  final DateTime appearanceDate;
  @override
  State<_SystemSyncPreview> createState() => _SystemSyncPreviewState();
}

class _SystemSyncPreviewState extends State<_SystemSyncPreview> {
  late String surface = widget.surface;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.model,
    builder: (context, _) {
      final model = widget.model;
      final batch = model.recorderBatch;
      final device = model.runtime!.device;
      final files = batch.inFolder(model.workspaceFolder ?? '');
      final done = files.where((file) => file.saved).length;
      final strings = context.strings;
      final status = files.isEmpty
          ? ui(context, 'No active transfer')
          : done == files.length
          ? strings.haloSystemComplete
          : !device.connected
          ? strings.haloSyncAwaitConnection
          : switch (device.syncStage) {
              'preparing' => strings.haloSyncChecking,
              'waiting_data' => strings.haloWaitData,
              'waiting_end' => strings.haloWaitEnd,
              'waiting_retry' => ui(context, 'Waiting to retry'),
              'recovering' => strings.haloResuming,
              'verifying' => ui(context, 'Verifying complete recording'),
              _ => strings.haloSystemTransferring,
            };
      final subtitle = strings.haloSystemFileCount(files.length, done);
      final progress = batch.progress(files) ?? 0;
      final island = surface == 'island';
      final date = widget.appearanceDate;
      final locale = Localizations.localeOf(context);
      final day = DateFormat(
        locale.languageCode == 'zh' ? 'M月d日 EEEE' : 'EEEE, MMM d',
        locale.toString(),
      ).format(date);
      final clock =
          '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
      void returnHome() => Navigator.pop(context, true);
      final radius = BorderRadius.circular(island ? 32 : 24);
      final action = Semantics(
        container: true,
        button: true,
        label: [
          ui(context, 'Open sync status'),
          status,
          if (files.isNotEmpty) subtitle,
          '${(progress * 100).floor()}%',
        ].join(' · '),
        child: Material(
          color: const Color(0xff080808),
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: returnHome,
            child: ExcludeSemantics(
              child: Container(
                width: island ? 150 : double.infinity,
                constraints: BoxConstraints(minHeight: island ? 44 : 98),
                padding: EdgeInsets.symmetric(
                  horizontal: island ? 12 : 17,
                  vertical: island ? 8 : 20,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    PrototypeIcon(
                      'disc-3',
                      size: island ? 18 : 16,
                      color: Colors.white,
                    ),
                    if (!island) ...[
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              status,
                              style: const TextStyle(
                                fontSize: 17,
                                height: 1.6,
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (files.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                subtitle,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.6,
                                  color: Color(0xffa5abb0),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                    ],
                    SizedBox.square(
                      dimension: island ? 36 : 43,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 5,
                        strokeAlign:
                            CircularProgressIndicator.strokeAlignInside,
                        trackGap: 0,
                        strokeCap: StrokeCap.butt,
                        color: const Color(0xff50a6ff),
                        backgroundColor: const Color(0xff183a60),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final note = Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text(
          island
              ? strings.haloSystemIslandReturn
              : strings.haloSystemLockReturn,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xffd2dce2),
            fontSize: 12,
            height: 1.6,
          ),
        ),
      );
      final statusBar = Container(
        constraints: const BoxConstraints(minHeight: 34),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: DefaultTextStyle(
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            height: 1.6,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(clock),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('5G'),
                  const SizedBox(width: 10),
                  Transform(
                    transform: Matrix4.skewX(-.22),
                    child: const ColoredBox(
                      color: Colors.white,
                      child: SizedBox(width: 12, height: 7),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      return Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            children: [
              Semantics(
                container: true,
                explicitChildNodes: true,
                label: ui(context, 'iOS appearance preview'),
                child: RecorderPreviewFrame(
                  child: CustomPaint(
                    painter: const _SystemWallpaper(),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 640),
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 26),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            children: [
                              if (island)
                                LayoutBuilder(
                                  builder: (context, bounds) {
                                    if (bounds.maxWidth <
                                        150 +
                                            MediaQuery.textScalerOf(
                                                  context,
                                                ).scale(13) *
                                                8) {
                                      return Column(
                                        children: [statusBar, action],
                                      );
                                    }
                                    return Stack(
                                      alignment: Alignment.topCenter,
                                      children: [statusBar, action],
                                    );
                                  },
                                )
                              else
                                statusBar,
                              if (island) ...[
                                const SizedBox(height: 73),
                                Container(
                                  width: 58,
                                  height: 58,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: const Color(0xffedf1e9),
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  child: const Text(
                                    'T',
                                    textScaler: TextScaler.noScaling,
                                    style: TextStyle(
                                      color: Color(0xff345d45),
                                      fontSize: 32,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Teno',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    height: 1.6,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  strings.haloSystemDesktop,
                                  style: const TextStyle(
                                    color: Color(0xffc4d2d8),
                                    fontSize: 13,
                                    height: 1.6,
                                  ),
                                ),
                                note,
                              ] else ...[
                                const SizedBox(height: 24),
                                Text(
                                  day,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    height: 1.6,
                                    color: Colors.white,
                                  ),
                                ),
                                Transform.translate(
                                  offset: const Offset(0, -8),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      clock,
                                      style: const TextStyle(
                                        fontFamily: 'NotoSansSC',
                                        fontSize: 75,
                                        height: 1.3,
                                        letterSpacing: 0,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w500,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (!island)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 18),
                                action,
                                note,
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              RecorderSyncLab(
                model,
                surface: surface,
                onSurface: (value) {
                  if (value == 'app') {
                    returnHome();
                  } else {
                    setState(() => surface = value);
                  }
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _SystemWallpaper extends CustomPainter {
  const _SystemWallpaper();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xff142633),
    );
    // CSS elliptical radial gradients sized to the farthest corner of this screen.
    void glow(double x, double y, double stop, Color color) {
      canvas.save();
      canvas.translate(x * size.width, y * size.height);
      canvas.scale(
        math.sqrt2 * math.max(x, 1 - x) * size.width * stop,
        math.sqrt2 * math.max(y, 1 - y) * size.height * stop,
      );
      const rect = Rect.fromLTWH(-1, -1, 2, 2);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            radius: .5,
            colors: [color, color.withAlpha(0)],
          ).createShader(rect),
      );
      canvas.restore();
    }

    glow(.90, .65, .65, const Color(0xff467a8b));
    glow(.10, .12, .42, const Color(0xffc88030));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SystemWallpaper oldDelegate) => false;
}
