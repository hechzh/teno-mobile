import 'package:flutter/material.dart';

import '../core/model.dart';
import 'widgets.dart';

/// Developer controls for the browser recorder. The device pages receive their usual runtime events.
class JwdSimulationControl extends StatelessWidget {
  const JwdSimulationControl(this.model, {super.key});
  final TenoModel model;

  Future<void> open(BuildContext context) async {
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
            child: Text(
              zh
                  ? '模拟设备和录音只保存在当前标签页。'
                  : 'Simulated devices and recordings stay in this tab.',
            ),
          ),
          SwitchListTile(
            title: Text(zh ? '设备在附近' : 'Recorder in range'),
            value: state['available'] == true,
            onChanged: (_) => Navigator.pop(sheet, 'range'),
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
    await perform(
      context,
      () => choice == 'exit'
          ? model.command('jwd_mode', {'enabled': false})
          : model.command('jwd_debug', {'action': choice}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    final title = zh ? 'JWD 连接模拟器' : 'JWD connection simulator';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.bug_report_outlined),
      title: Text(title),
      subtitle: model.simulatesRecorder
          ? Text(zh ? '模拟模式已开启' : 'Simulation active')
          : null,
      trailing: const Icon(Icons.chevron_right),
      onTap: () => open(context),
    );
  }
}
