part of 'note_halo.dart';

class _Battery {
  _Battery(DeviceState device, {required bool simulated})
    : connected = device.authorized && device.connected,
      percent =
          device.authorized &&
              device.connected &&
              RegExp(r'^\d{1,3}%$').hasMatch(device.battery)
          ? device.battery
          : '',
      scene = simulated && device.authorized && device.connected
          ? text(
              jsonRows(device.candidatesJson)
                  .where((r) => r['address'] == device.identifier)
                  .firstOrNull?['battery_scene'],
            )
          : '';
  final bool connected;
  final String percent, scene;
  String get estimate => !connected
      ? 'Estimated recording time: reconnect to view'
      : switch (scene) {
          'normal' => 'Estimated recording time: about 6 hours',
          'low' => 'Estimated recording time: about 30 minutes',
          'charging' => 'Estimated recording time: charging',
          _ => 'Estimated recording time: currently unavailable',
        };
  String get hint => !connected
      ? 'The device is disconnected. Battery and runtime will update after reconnecting.'
      : switch (scene) {
          'normal' =>
            'Estimated in general mode. Actual recording time varies with usage.',
          'low' => 'Battery is low. Charge the device before a long recording.',
          'charging' =>
            'Unplug before use. The recording-time estimate will update after unplugging.',
          _ =>
            'A reliable runtime estimate is unavailable. You can still see the current battery level.',
        };
}

class _SettingRow extends StatelessWidget {
  const _SettingRow(
    this.label, {
    this.value = '',
    this.open,
    this.localizeLabel = true,
  });
  final String label, value;
  final VoidCallback? open;
  final bool localizeLabel;
  @override
  Widget build(BuildContext context) {
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _line(context))),
      ),
      child: Row(
        children: [
          Expanded(child: Text(localizeLabel ? ui(context, label) : label)),
          if (value.isNotEmpty) ...[
            const SizedBox(width: 12),
            Flexible(
              fit: FlexFit.tight,
              child: Text(
                value,
                style: _muted(context, 13),
                textAlign: TextAlign.end,
              ),
            ),
          ],
          if (open != null) ...[
            if (value.isNotEmpty) const SizedBox(width: 3),
            Text('›', style: _muted(context, 13)),
          ],
        ],
      ),
    );
    return open == null
        ? row
        : Semantics(
            button: true,
            child: InkWell(onTap: open, child: row),
          );
  }
}

class _Details extends StatelessWidget {
  const _Details({
    required this.device,
    required this.battery,
    required this.simulated,
    required this.go,
    required this.transfer,
  });
  final DeviceState device;
  final _Battery battery;
  final bool simulated;
  final ValueChanged<_Page> go;
  final VoidCallback transfer;
  @override
  Widget build(BuildContext context) {
    final candidate = jsonRows(
      device.candidatesJson,
    ).where((r) => r['address'] == device.identifier).firstOrNull;
    final serial = simulated && text(device.rememberedIdentifier).isNotEmpty
        ? 'DEMO-HALO-0001'
        : text(candidate?['serial_number']);
    final version = text(device.firmwareVersion);
    final green = TextStyle(color: _green(context), fontSize: 13, height: 1.6);
    return _PageContent([
      const SizedBox(height: 9),
      const HaloIllustration(height: 120),
      const SizedBox(height: 18),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (battery.connected) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _green(context),
              ),
            ),
            const SizedBox(width: 4),
          ],
          UiText(
            battery.connected ? 'Connected' : 'Not connected',
            style: green,
          ),
        ],
      ),
      UiText(battery.estimate, style: green, textAlign: TextAlign.center),
      if (simulated)
        UiText(
          'Runtime figures are demo estimates and have not been measured on Halo.',
          style: _muted(context),
          textAlign: TextAlign.center,
        ),
      UiText('General', style: _section.copyWith(height: 1.4)),
      const _SettingRow('Device name', value: 'Halo'),
      _SettingRow(
        'Battery level',
        value: battery.percent.isEmpty ? '—' : battery.percent,
        open: () => go(_Page.battery),
      ),
      _SettingRow(
        'Recording mode',
        value: simulated && text(device.rememberedIdentifier).isNotEmpty
            ? ui(context, 'General mode')
            : '—',
      ),
      _SettingRow('Serial number', value: serial.isEmpty ? '—' : serial),
      _SettingRow(
        'Firmware update',
        value: version.isEmpty ? '—' : version,
        open: () => go(_Page.firmware),
      ),
      const SizedBox(height: 30),
      const UiText('Transfer to the app', style: _section),
      const SizedBox(height: 3),
      _SettingRow('Transfer to Teno', open: transfer),
      const SizedBox(height: 30),
      const UiText('Privacy and security', style: _section),
      const SizedBox(height: 5),
      _SettingRow('Find', open: () => go(_Page.find)),
      const SizedBox(height: 30),
      _SettingRow(
        'Disconnect or unlink device',
        open: () => go(_Page.disconnect),
      ),
      if (simulated) ...[
        UiText(
          'Battery, serial number and version are demo values. Open a setting to see what has been verified.',
          style: _muted(context),
        ),
        const SizedBox(height: 1),
      ],
    ]);
  }
}

class _BatteryPage extends StatelessWidget {
  const _BatteryPage(this.battery, {required this.simulated});
  final _Battery battery;
  final bool simulated;
  @override
  Widget build(BuildContext context) => _PageContent([
    const SizedBox(height: 14),
    Transform.translate(
      offset: Offset(0, battery.connected ? 0 : -2),
      child: Text(
        battery.connected
            ? (battery.percent.isEmpty ? '—' : battery.percent)
            : ui(context, 'Not connected'),
        style: battery.connected ? _title.copyWith(letterSpacing: -.8) : _title,
      ),
    ),
    const SizedBox(height: 8),
    UiText(battery.estimate, style: const TextStyle(height: 1.53)),
    UiText(battery.hint, style: _muted(context)),
    _SettingRow(
      'Estimation mode',
      value: simulated ? ui(context, 'General mode') : '—',
    ),
    if (simulated)
      UiText(
        'The percentage and recording time are examples. Final estimates require calibration on measured Halo hardware and do not guarantee a recording duration.',
        style: _muted(context).copyWith(letterSpacing: -.15, wordSpacing: -.4),
      ),
  ]);
}

class _Firmware extends StatelessWidget {
  const _Firmware(this.device, {required this.simulated});
  final DeviceState device;
  final bool simulated;
  @override
  Widget build(BuildContext context) {
    final version = text(device.firmwareVersion);
    return _PageContent([
      const SizedBox(height: 16),
      const _DeviceTitle('Firmware update'),
      const SizedBox(height: 8),
      _SettingRow(
        'Current version',
        value: version.isEmpty
            ? '—'
            : simulated
            ? '$version${ui(context, ' (demo)')}'
            : version,
      ),
      UiText('Update procedure pending verification', style: _muted(context)),
      const UiText(
        'Version checks, upgrade conditions and recovery from a failed update still need verification with the supplier.',
      ),
      UiText(
        'This page does not check, download or install firmware. An unchecked version is never marked as up to date.',
        style: _muted(context),
      ),
    ]);
  }
}

class _SettingBoundary extends StatelessWidget {
  const _SettingBoundary(this.page, this.back);
  final _Page page;
  final VoidCallback back;
  @override
  Widget build(BuildContext context) {
    final find = page == _Page.find;
    return _PageContent([
      const SizedBox(height: 16),
      _DeviceTitle(find ? 'Find' : 'Disconnect or unlink device'),
      const SizedBox(height: 8),
      UiText(
        'Entry verified · Next steps pending verification',
        style: _muted(context),
      ),
      SizedBox(height: find ? 21 : 22),
      UiText(
        find
            ? 'The reference shows Find under Privacy and security without opening it.'
            : 'The reference shows one entry at the bottom without opening any further options.',
      ),
      const SizedBox(height: 18),
      UiText(
        find
            ? 'The supported Halo finding methods and their requirements still need verification, including sound, vibration, location and system finding networks.'
            : 'Temporarily disconnecting and unlinking an account are separate actions. The options, confirmation and effect on unsynced recordings still need verification.',
      ),
      const SizedBox(height: 18),
      UiText(
        find
            ? 'This screen does not activate the device, read a location or simulate a successful search.'
            : 'This screen does not disconnect or unlink a device, delete recordings or simulate completion.',
        style: _muted(context),
      ),
      SizedBox(height: find ? 34 : 35),
      _Primary('Return to device details', back),
    ]);
  }
}
