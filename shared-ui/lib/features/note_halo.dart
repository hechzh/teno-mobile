import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/model.dart';
import '../l10n/ui_strings.dart';
import '../platform/runtime.g.dart';
import '../ui/jwd_simulation.dart';
import '../ui/prototype_icon.dart';
import '../ui/widgets.dart';
import 'halo_guide_art.dart';
export 'halo_guide_art.dart' show HaloIllustration;

part 'halo_pairing_panels.dart';
part 'halo_device_panels.dart';

enum _Page { details, choose, search, battery, firmware, find, disconnect }

class HaloDevicePage extends StatefulWidget {
  const HaloDevicePage(
    this.model, {
    super.key,
    this.chooseDevice = false,
    this.beginPairing = false,
  });
  final TenoModel model;
  final bool chooseDevice, beginPairing;

  @override
  State<HaloDevicePage> createState() => _HaloDevicePageState();
}

class _HaloDevicePageState extends State<HaloDevicePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  TenoModel get model => widget.model;
  DeviceState get device => model.runtime!.device;
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
    animationBehavior: AnimationBehavior.preserve,
  );
  final scroll = ScrollController();
  late _Page page;
  bool paused = false,
      ended = false,
      foundClosed = false,
      missingClosed = false,
      requestedHelp = false;
  bool boundHelp = false,
      chooseFromDetails = false,
      starting = false,
      connecting = false;
  bool foreground = true;
  String lastDebugRoute = '', lastPanel = '';

  bool get simulated => model.simulatesRecorder;
  bool get bound =>
      page == _Page.search &&
      device.status == 'Simulated recorder belongs to another account';
  bool get success => page == _Page.search && device.authorized;
  bool get waiting => device.busy || connecting;
  bool get modal => bound || success;

  @override
  void initState() {
    super.initState();
    final route = model.runtime?.openRoute ?? '';
    final current = model.runtime?.device;
    page = _Page.details;
    if (widget.chooseDevice) {
      page = _Page.choose;
    } else if (simulated && current != null && !current.authorized) {
      final pendingSearch =
          route.startsWith('halo-demo:search:') &&
          (current.scanning ||
              current.busy ||
              current.status == 'Recorder found' ||
              current.status == 'No recorders found' ||
              current.status ==
                  'Simulated recorder belongs to another account');
      if (widget.beginPairing || pendingSearch) {
        page = _Page.search;
      } else if (text(current.rememberedIdentifier).isEmpty) {
        page = _Page.choose;
      }
    }
    lastDebugRoute = route;
    model.addListener(runtimeChanged);
    WidgetsBinding.instance.addObserver(this);
    if (page == _Page.search) {
      updateClock();
      if (widget.beginPairing && !device.scanning)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && page == _Page.search && !device.authorized)
            unawaited(startSearch());
        });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    model.removeListener(runtimeChanged);
    if (simulated &&
        page == _Page.search &&
        model.runtime?.device.authorized == false) {
      unawaited(
        model
            .command('jwd_debug', {'action': 'cancel_scan'})
            .catchError((_) => <String, dynamic>{}),
      );
    }
    scroll.dispose();
    clock.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (model.signedIn && page == _Page.search && !ended && !paused && !modal) {
      unawaited(debug(foreground ? 'resume_scan' : 'pause_scan'));
      updateClock();
    }
  }

  void updateClock() {
    final play =
        page == _Page.search && foreground && !paused && !ended && !modal;
    if (play && !clock.isAnimating) clock.repeat();
    if (!play && clock.isAnimating) clock.stop();
  }

  void runtimeChanged() {
    if (!mounted || model.runtime == null) return;
    final route = model.runtime!.openRoute;
    setState(() {
      if (lastDebugRoute != route) {
        lastDebugRoute = route;
        if (route.startsWith('halo-demo:search:')) {
          resetGuide();
        } else if (route.startsWith('halo-demo:details:') &&
            page != _Page.battery) {
          page = _Page.details;
          goTop();
        } else if (route.startsWith('halo-demo:choose:')) {
          page = _Page.choose;
          chooseFromDetails = false;
          goTop();
        }
      }
      if (bound || success) connecting = false;
      if (device.status == 'Recorder found') requestedHelp = false;
    });
    updateClock();
  }

  void resetGuide() {
    page = _Page.search;
    lastPanel = '';
    paused = ended = foundClosed = missingClosed = requestedHelp = boundHelp =
        connecting = false;
    clock.value = 0;
    goTop();
  }

  void goTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) scroll.jumpTo(0);
    });
  }

  Future<void> debug(String action) async {
    if (simulated && model.signedIn) {
      await perform(
        context,
        () => model.command('jwd_debug', {'action': action}),
      );
    }
  }

  Future<void> startSearch() async {
    if (!simulated) {
      await perform(
        context,
        () => model.command('jwd_mode', {'enabled': true, 'pair': true}),
      );
      return;
    }
    await debug('restart_scan');
    if (!mounted) return;
    setState(resetGuide);
    updateClock();
  }

  void go(_Page next) {
    setState(() {
      if (next == _Page.choose && page != _Page.search) {
        chooseFromDetails = page == _Page.details;
      }
      page = next;
    });
    updateClock();
    goTop();
  }

  Future<void> back() async {
    if (modal || waiting && page == _Page.search) return;
    if (page == _Page.search) {
      await debug('cancel_scan');
      if (mounted) go(_Page.choose);
    } else if (page == _Page.choose && chooseFromDetails ||
        ![_Page.details, _Page.choose].contains(page)) {
      go(_Page.details);
    } else {
      await Navigator.maybePop(context);
    }
  }

  Future<void> transfer() async {
    if (starting) return;
    if (!simulated) {
      go(_Page.choose);
      return;
    }
    setState(() => starting = true);
    try {
      if (device.authorized && !model.syncingRecorder && !model.capturing) {
        await model.host.controlDevice(DeviceAction.sync, '', '');
      }
      if (mounted) {
        model.showRecorderSyncOnHome();
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(TenoModel.friendly(error))));
    } finally {
      if (mounted) setState(() => starting = false);
    }
  }

  Future<void> connect(Json row) async {
    if (waiting || device.authorized || bound) return;
    setState(() => connecting = true);
    try {
      await perform(
        context,
        () => model.host.controlDevice(
          DeviceAction.connect,
          text(row['address']),
          text(row['name']),
        ),
      );
    } finally {
      if (mounted) setState(() => connecting = false);
    }
  }

  Future<void> togglePause() async {
    if (ended) return startSearch();
    setState(() => paused = !paused);
    updateClock();
    await debug(paused ? 'pause_scan' : 'resume_scan');
  }

  Future<void> later() async {
    setState(() {
      ended = paused = missingClosed = true;
      requestedHelp = false;
    });
    updateClock();
    await debug('cancel_scan');
  }

  Widget content(BuildContext context) {
    final battery = _Battery(device, simulated: simulated);
    if (success) return _WelcomeBackground(model);
    return switch (page) {
      _Page.details => _Details(
        device: device,
        battery: battery,
        simulated: simulated,
        go: go,
        transfer: transfer,
      ),
      _Page.choose => _ChooseDevice(startSearch),
      _Page.battery => _BatteryPage(battery, simulated: simulated),
      _Page.firmware => _Firmware(device, simulated: simulated),
      _Page.find ||
      _Page.disconnect => _SettingBoundary(page, () => go(_Page.details)),
      _Page.search => searchBody(),
    };
  }

  Widget searchBody() {
    final candidate = jsonRows(device.candidatesJson)
        .where((r) => r['jwd'] == true && text(r['address']).isNotEmpty)
        .firstOrNull;
    final missing = device.status == 'No recorders found';
    final foundPanel = !modal && !ended && !foundClosed && candidate != null;
    final missingPanel =
        !modal &&
        !foundPanel &&
        !ended &&
        !missingClosed &&
        (requestedHelp || missing);
    final panel = foundPanel
        ? 'found'
        : missingPanel
        ? 'missing'
        : '';
    if (panel != lastPanel) {
      lastPanel = panel;
      if (panel.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              !scroll.hasClients ||
              scroll.position.maxScrollExtent <= 0 ||
              lastPanel != panel)
            return;
          final extent = scroll.position.maxScrollExtent - (simulated ? 70 : 0);
          if (extent > scroll.offset) {
            scroll.animateTo(
              extent,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
            );
          }
        });
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(22, 12, 22, missingPanel ? 4 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedBuilder(
                animation: clock,
                builder: (context, _) {
                  final time = clock.value * 18;
                  final step = haloGuideSteps.firstWhere(
                    (s) => s.$1 > time,
                    orElse: () => haloGuideSteps.first,
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Transform.translate(
                          offset: const Offset(0, -2),
                          child: UiText(step.$2, textAlign: TextAlign.center),
                        ),
                      ),
                      const SizedBox(height: 4),
                      HaloGuideArt(time),
                      const SizedBox(height: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 30),
                        child: Transform.translate(
                          offset: const Offset(0, -2),
                          child: UiText(
                            step.$3,
                            textAlign: TextAlign.center,
                            style: _muted(context, 13),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              if (panel.isEmpty) ...[
                const SizedBox(height: 34),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 21),
                  child: UiText(
                    ended
                        ? 'Connection paused'
                        : candidate != null
                        ? 'Teno Halo found'
                        : missing
                        ? 'Device not found'
                        : 'Searching for nearby devices…',
                    style: _muted(context, 13),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 8),
                _TextAction(
                  ended
                      ? 'Restart connection'
                      : candidate != null
                      ? 'View discovered device'
                      : 'Can’t find the device?',
                  () {
                    if (ended) {
                      unawaited(startSearch());
                      return;
                    }
                    setState(() {
                      if (candidate != null) {
                        foundClosed = false;
                      } else {
                        requestedHelp = true;
                        missingClosed = false;
                      }
                    });
                  },
                ),
              ] else
                const SizedBox(height: 10),
            ],
          ),
        ),
        if (foundPanel)
          _FoundPanel(
            candidate,
            connecting: waiting,
            onConnect: () => connect(candidate),
            close: () => setState(() => foundClosed = true),
          ),
        if (missingPanel)
          _MissingPanel(
            retry: startSearch,
            later: later,
            close: () => setState(() {
              missingClosed = true;
              requestedHelp = false;
            }),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!model.signedIn || model.runtime == null) {
      return const PageFrame(
        title: 'Recorder',
        child: Center(child: UiText('Sign in to continue.')),
      );
    }
    final title = success
        ? 'Personal'
        : switch (page) {
            _Page.details => 'Device information',
            _Page.choose => 'Select device',
            _Page.search => 'Teno Halo',
            _Page.battery => 'Battery level',
            _Page.firmware => 'Firmware update',
            _Page.find => 'Find',
            _Page.disconnect => 'Disconnect or unlink device',
          };
    final exit =
        !modal &&
        (page == _Page.details || page == _Page.choose && !chooseFromDetails);
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: exit,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(back());
      },
      child: Scaffold(
        backgroundColor: colors.surface,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 410),
              child: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Material(
                      color: _paper(context),
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                        side: BorderSide(color: _line(context)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(1),
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.6,
                            letterSpacing: 0,
                            color: _ink(context),
                          ),
                          child: Stack(
                            children: [
                              ExcludeSemantics(
                                excluding: modal,
                                child: ExcludeFocus(
                                  excluding: modal,
                                  child: IgnorePointer(
                                    ignoring: modal,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        SizedBox(
                                          height: success
                                              ? 49
                                              : page == _Page.search
                                              ? 71
                                              : 72,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            child: Row(
                                              children: [
                                                if (!success) ...[
                                                  SizedBox(
                                                    width: 36,
                                                    child: IconButton(
                                                      padding: EdgeInsets.zero,
                                                      tooltip: ui(
                                                        context,
                                                        'Back',
                                                      ),
                                                      icon: ExcludeSemantics(
                                                        child: Transform.translate(
                                                          offset: const Offset(
                                                            0,
                                                            -2,
                                                          ),
                                                          child: Text(
                                                            '‹',
                                                            style: TextStyle(
                                                              fontFamily:
                                                                  'NotoSansSC',
                                                              fontSize: 28,
                                                              height: 1,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: _green(
                                                                context,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      color: _green(context),
                                                      onPressed:
                                                          page ==
                                                                  _Page
                                                                      .search &&
                                                              waiting
                                                          ? null
                                                          : back,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                ],
                                                Expanded(
                                                  child: Transform.translate(
                                                    offset: Offset(
                                                      -1,
                                                      page == _Page.search ||
                                                              success
                                                          ? 0
                                                          : -2,
                                                    ),
                                                    child: UiText(
                                                      title,
                                                      style: TextStyle(
                                                        letterSpacing:
                                                            title == 'Teno Halo'
                                                            ? -.25
                                                            : 0,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                if (page == _Page.search &&
                                                    !success)
                                                  _TextAction(
                                                    ended
                                                        ? 'Replay animation'
                                                        : paused
                                                        ? 'Play animation'
                                                        : 'Pause animation',
                                                    togglePause,
                                                    size: 12,
                                                  ),
                                                if (page == _Page.details &&
                                                    !device.authorized)
                                                  _TextAction(
                                                    'Connect',
                                                    () => go(_Page.choose),
                                                    size: 13,
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        content(context),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (modal)
                                Positioned.fill(
                                  child: _PairModal(
                                    bound: bound,
                                    expanded: boundHelp,
                                    starting: starting,
                                    toggle: () =>
                                        setState(() => boundHelp = !boundHelp),
                                    act: success
                                        ? transfer
                                        : () async {
                                            setState(() {
                                              boundHelp = false;
                                              foundClosed = false;
                                            });
                                            await debug('dismiss_bound');
                                          },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (simulated && !modal)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            icon: const Icon(Icons.tune, size: 16),
                            label: const UiText('JWD connection simulator'),
                            onPressed: () => JwdSimulationControl(
                              model,
                            ).open(context, onDevicePage: true),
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
}

class HaloConnectionGuide extends StatefulWidget {
  const HaloConnectionGuide({
    super.key,
    required this.charging,
    required this.onSwitch,
  });
  final bool charging;
  final VoidCallback onSwitch;

  @override
  State<HaloConnectionGuide> createState() => _HaloConnectionGuideState();
}

class _HaloConnectionGuideState extends State<HaloConnectionGuide> {
  @override
  void initState() {
    super.initState();
    revealGuide();
  }

  @override
  void didUpdateWidget(HaloConnectionGuide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.charging != oldWidget.charging) revealGuide();
  }

  void revealGuide() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted)
        Scrollable.ensureVisible(
          context,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
        );
    });
  }

  @override
  Widget build(BuildContext context) {
    final charging = widget.charging;
    final strings = context.strings;
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surface,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          children: [
            Text(
              charging ? strings.haloChargeTitle : strings.haloWakeTitle,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            Image.asset(
              'assets/device-media/halo-${charging ? 'charge' : 'wake'}.${MediaQuery.disableAnimationsOf(context) ? 'png' : 'webp'}',
              package: kIsWeb ? 'teno_mobile' : null,
              height: 270,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
            const SizedBox(height: 8),
            const SizedBox(height: 6),
            Text(
              charging ? strings.haloChargeHelp : strings.haloWakeHelp,
              textAlign: TextAlign.center,
            ),
            TextButton(
              onPressed: widget.onSwitch,
              child: Text(
                charging ? strings.haloShowButton : strings.haloNoResponse,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
