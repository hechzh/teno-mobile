part of 'note_halo.dart';

Color _tone(BuildContext c, int light, Color dark) =>
    Theme.of(c).brightness == Brightness.light ? Color(light) : dark;
Color _paper(BuildContext c) =>
    _tone(c, 0xfffbfaf6, Theme.of(c).colorScheme.surface);
Color _ink(BuildContext c) =>
    _tone(c, 0xff273329, Theme.of(c).colorScheme.onSurface);
Color _soft(BuildContext c) =>
    _tone(c, 0xfff0f2eb, Theme.of(c).colorScheme.surfaceContainerLow);
Color _line(BuildContext c) =>
    _tone(c, 0xffe1e5db, Theme.of(c).colorScheme.outlineVariant);
Color _green(BuildContext c) =>
    _tone(c, 0xff42664c, Theme.of(c).colorScheme.primary);
TextStyle _muted(BuildContext c, [double size = 12]) => TextStyle(
  color: _tone(c, 0xff727a70, Theme.of(c).colorScheme.onSurfaceVariant),
  fontSize: size,
  height: 1.6,
);
const _title = TextStyle(
  fontSize: 26,
  height: 1.4,
  fontWeight: FontWeight.w500,
);
const _section = TextStyle(
  fontSize: 21,
  height: 1.35,
  fontWeight: FontWeight.w600,
);

class _PageContent extends StatelessWidget {
  const _PageContent(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 530),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

class _DeviceTitle extends StatelessWidget {
  const _DeviceTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(0, -4),
    child: UiText(title, style: _title),
  );
}

class _TextAction extends StatelessWidget {
  const _TextAction(this.label, this.press, {this.size = 15});
  final String label;
  final VoidCallback press;
  final double size;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: press,
    style: TextButton.styleFrom(
      minimumSize: const Size(0, 44),
      visualDensity: VisualDensity.standard,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      foregroundColor: _green(context),
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        fontSize: size,
        height: 1.6,
        letterSpacing: 0,
        fontWeight: FontWeight.w400,
      ),
    ),
    child: Transform.translate(
      offset: Offset(0, size == 12 ? -2 : 0),
      child: UiText(label),
    ),
  );
}

class _Primary extends StatelessWidget {
  const _Primary(
    this.label,
    this.press, {
    this.connecting = false,
    this.bound = false,
  });
  final String label;
  final VoidCallback? press;
  final bool connecting, bound;
  @override
  Widget build(BuildContext context) {
    final green = bound
        ? _tone(context, 0xff365740, _green(context))
        : _green(context);
    return FilledButton(
      onPressed: press,
      style: FilledButton.styleFrom(
        minimumSize: Size.fromHeight(bound ? 50 : 44),
        visualDensity: VisualDensity.standard,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: green,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        disabledForegroundColor: Theme.of(context).colorScheme.onPrimary,
        disabledBackgroundColor: green.withValues(alpha: .65),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(bound ? 14 : 12),
        ),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 15,
          height: 1.6,
          fontWeight: FontWeight.w500,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (connecting) ...[
            SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Theme.of(context).colorScheme.onPrimary,
                backgroundColor: Colors.white38,
                value: MediaQuery.disableAnimationsOf(context) ? .33 : null,
              ),
            ),
            const SizedBox(width: 7),
          ],
          Flexible(child: UiText(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

class _ChooseDevice extends StatelessWidget {
  const _ChooseDevice(this.choose);
  final VoidCallback choose;
  @override
  Widget build(BuildContext context) => _PageContent([
    const SizedBox(height: 16),
    const _DeviceTitle('Connect your device'),
    const SizedBox(height: 7),
    UiText('Select a device to connect', style: _muted(context)),
    const SizedBox(height: 23),
    Material(
      color: _soft(context),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: _line(context)),
      ),
      child: InkWell(
        onTap: choose,
        child: const Padding(
          padding: EdgeInsets.fromLTRB(24, 35, 24, 25),
          child: Column(
            children: [
              HaloIllustration(height: 120),
              SizedBox(height: 20),
              Text(
                'Halo',
                style: TextStyle(
                  fontSize: 20,
                  height: 1.6,
                  letterSpacing: -.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ]);
}

class _Panel extends StatelessWidget {
  const _Panel(this.children, {this.missing = false});
  final List<Widget> children;
  final bool missing;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(24, missing ? 14 : 16, 24, missing ? 20 : 24),
    decoration: BoxDecoration(
      color: _soft(context),
      border: Border(top: BorderSide(color: _line(context))),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class _PanelHeader extends StatelessWidget {
  const _PanelHeader(this.title, this.close, {this.missing = false});
  final String title;
  final VoidCallback? close;
  final bool missing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Transform.translate(
          offset: const Offset(0, -2),
          child: UiText(
            title,
            style: _section.copyWith(fontSize: missing ? 21 : 19, height: 1.4),
          ),
        ),
      ),
      if (close != null)
        SizedBox.square(
          dimension: 44,
          child: IconButton(
            tooltip: ui(context, 'Close'),
            icon: ExcludeSemantics(
              child: Transform.translate(
                offset: const Offset(0, -3),
                child: Text(
                  '×',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: missing ? 25 : 21,
                    height: 1,
                    color: _tone(context, 0xff273329, Colors.white),
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ),
            onPressed: close,
          ),
        ),
    ],
  );
}

class _FoundPanel extends StatelessWidget {
  const _FoundPanel(
    this.candidate, {
    required this.connecting,
    required this.onConnect,
    required this.close,
  });
  final Json candidate;
  final bool connecting;
  final VoidCallback onConnect, close;
  @override
  Widget build(BuildContext context) {
    final serial = text(candidate['serial_number']);
    return _Panel([
      _PanelHeader('Connect Teno Halo', connecting ? null : close),
      SizedBox(height: connecting ? 9 : 10),
      const HaloIllustration(height: 120),
      const SizedBox(height: 20),
      Text(
        serial.isEmpty ? text(candidate['name']) : 'SN: $serial',
        textAlign: TextAlign.center,
        style: _muted(context, 13),
      ),
      const SizedBox(height: 10),
      _Primary(
        connecting ? 'Connecting…' : 'Connect',
        connecting ? null : onConnect,
        connecting: connecting,
      ),
    ]);
  }
}

class _MissingPanel extends StatelessWidget {
  const _MissingPanel({
    required this.close,
    required this.retry,
    required this.later,
  });
  final VoidCallback close, retry, later;
  @override
  Widget build(BuildContext context) => _Panel([
    _PanelHeader('Device not found', close, missing: true),
    const SizedBox(height: 14),
    UiText(
      'Make sure the green standby light is steady and place the device near your phone.',
      style: _muted(context, 14),
    ),
    const SizedBox(height: 14),
    UiText(
      'If the device won’t turn on, charge it first. Unplug before use.',
      style: _muted(context, 14),
    ),
    const SizedBox(height: 25),
    _Primary('Try again', retry),
    const SizedBox(height: 8),
    _TextAction('Connect later', later),
  ], missing: true);
}

class _WelcomeBackground extends StatelessWidget {
  const _WelcomeBackground(this.model);
  final TenoModel model;
  @override
  Widget build(BuildContext context) {
    final device = model.runtime!.device;
    return _PageContent([
      Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: _soft(context),
            border: Border.all(color: _line(context)),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const HaloIllustration(height: 26),
              const SizedBox(width: 9),
              Text(device.battery),
              const SizedBox(width: 5),
              const PrototypeIcon('chevron-down', size: 13),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      const UiText('Personal recordings', style: _title),
      const SizedBox(height: 8),
      UiText('Device connected · General mode', style: _muted(context)),
      for (final file in jsonRows(device.filesJson))
        _SettingRow(text(file['name']), value: '', localizeLabel: false),
    ]);
  }
}

class _PairModal extends StatelessWidget {
  const _PairModal({
    required this.bound,
    required this.expanded,
    required this.starting,
    required this.toggle,
    required this.act,
  });
  final bool bound, expanded, starting;
  final VoidCallback toggle, act;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final helpLine = _tone(context, 0xffe9ebe4, colors.outlineVariant);
    final helpColor = _tone(context, 0xff47634e, colors.primary);
    final compact = MediaQuery.sizeOf(context).width <= 350;
    final helpText = _muted(context, 14).copyWith(
      color: _tone(context, 0xff71776e, colors.onSurfaceVariant),
      height: 1.85,
    );
    final content = bound
        ? Material(
            color: _tone(context, 0xfffffefb, colors.surfaceContainerLow),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                compact ? 18 : 24,
                12,
                compact ? 18 : 24,
                26,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 32,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _tone(
                          context,
                          0xffdcded7,
                          colors.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      SizedBox.square(
                        dimension: 31,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _green(context),
                              width: 1.7,
                            ),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 11,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: _green(context)),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: _green(context)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Teno Halo',
                        style: _muted(context, 13).copyWith(
                          color: _tone(context, 0xff5b655c, colors.onSurface),
                        ),
                      ),
                      const Spacer(),
                      UiText(
                        'Account binding',
                        style: _muted(context, 11).copyWith(
                          letterSpacing: .5,
                          color: _tone(
                            context,
                            0xff81877f,
                            colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _tone(
                            context,
                            0xfff5eee0,
                            colors.surfaceContainerHigh,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: PrototypeIcon(
                          'lock-keyhole',
                          size: 16,
                          color: _tone(context, 0xffa47a36, colors.onSurface),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Transform.translate(
                          offset: const Offset(-1, -1),
                          child: UiText(
                            'Recorder belongs to another account',
                            style: TextStyle(
                              fontSize: compact ? 19 : 21,
                              height: 1.45,
                              letterSpacing: -.2,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  UiText(
                    'This device can’t connect to this account yet. Unlink it using the original account, then come back to connect.',
                    style: helpText,
                  ),
                  const SizedBox(height: 22),
                  Divider(height: 1, color: helpLine),
                  Semantics(
                    expanded: expanded,
                    button: true,
                    child: InkWell(
                      onTap: toggle,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Row(
                          children: [
                            Expanded(
                              child: UiText(
                                'How do I unlink the device?',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: helpColor,
                                ),
                              ),
                            ),
                            PrototypeIcon(
                              expanded ? 'chevron-up' : 'chevron-down',
                              size: 16,
                              color: helpColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (expanded) ...[
                    UiText(
                      'Sign in with the account linked to this device. Unlink it there, then switch back to this account and connect.',
                      style: helpText,
                    ),
                    const SizedBox(height: 10),
                    UiText(
                      'The exact steps are pending confirmation. This demo does not unlink the device.',
                      style: _muted(context).copyWith(
                        height: 1.85,
                        color: _tone(
                          context,
                          0xff899083,
                          colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Divider(height: 1, color: helpLine),
                  const SizedBox(height: 24),
                  _Primary('Got it', act, bound: true),
                ],
              ),
            ),
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Material(
              color: _paper(context),
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 30, 22, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: PrototypeIcon(
                        'circle-check',
                        size: 16,
                        color: _green(context),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Transform.translate(
                      offset: const Offset(0, -1),
                      child: const UiText(
                        'Connection successful',
                        style: _section,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const UiText(
                      'Your Teno Halo is connected.',
                      style: TextStyle(fontSize: 14, height: 1.8),
                      textAlign: TextAlign.center,
                    ),
                    const UiText(
                      'You can start using it now.',
                      style: TextStyle(fontSize: 14, height: 1.8),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    _Primary('Get started', starting ? null : act),
                  ],
                ),
              ),
            ),
          );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: ui(
        context,
        bound ? 'Recorder belongs to another account' : 'Connection successful',
      ),
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: bound ? 2 : 0,
            sigmaY: bound ? 2 : 0,
          ),
          child: ColoredBox(
            color: Color(bound ? 0x4d18231e : 0x701a211a),
            child: Align(
              alignment: bound ? Alignment.bottomCenter : Alignment.center,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
