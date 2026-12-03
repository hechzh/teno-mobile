// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../core/model.dart';
import '../../ui/deferred_content.dart';
import '../note_halo.dart';
import '../recorder.dart' deferred as device;

Widget DevicePage(
  TenoModel model, {
  Key? key,
  String selectedHardwareId = '',
}) => model.simulatesRecorder
    ? DeferredContent(
        key: key,
        load: device.loadLibrary,
        builder: (_) =>
            device.DevicePage(model, selectedHardwareId: selectedHardwareId),
      )
    : RecorderProductPage(key: key, model: model);

Future<void> showRecorder(BuildContext context, TenoModel model) async {
  if (!model.simulatesRecorder)
    throw UnsupportedError('Recording requires the native app.');
  await device.loadLibrary();
  if (context.mounted) await device.showRecorder(context, model);
}

Future<void> requestRecording(BuildContext context, TenoModel model) async {
  if (!model.simulatesRecorder)
    throw UnsupportedError('Recording requires the native app.');
  await device.loadLibrary();
  if (context.mounted) await device.requestRecording(context, model);
}

Widget RecorderTransferStatus(TenoModel model) => model.simulatesRecorder
    ? DeferredContent(
        load: device.loadLibrary,
        builder: (_) => device.RecorderTransferStatus(model),
      )
    : const SizedBox.shrink();

void showRecorderHome(BuildContext context, TenoModel model) {
  if (model.simulatesRecorder) {
    model.showRecorderSyncOnHome();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
