// Web shows the recorder product page; Bluetooth and capture remain native.
// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import '../../core/model.dart';
import '../note_halo.dart';

Widget DevicePage(
  TenoModel model, {
  Key? key,
  String selectedHardwareId = '',
}) => RecorderProductPage(key: key, model: model);
Future<void> showRecorder(BuildContext context, TenoModel model) async =>
    throw UnsupportedError('Recording requires the native app.');
Future<void> requestRecording(BuildContext context, TenoModel model) =>
    showRecorder(context, model);
Widget RecorderTransferStatus(TenoModel model) => const SizedBox.shrink();
void showRecorderHome(BuildContext context, TenoModel model) {}
