// Web has no device or microphone routes; native retains its original exports.
// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import '../../core/model.dart';

Widget DevicePage(
  TenoModel model, {
  Key? key,
  String selectedHardwareId = '',
}) => const SizedBox.shrink();
Future<void> showRecorder(BuildContext context, TenoModel model) async =>
    throw UnsupportedError('Recording requires the native app.');
Future<void> requestRecording(BuildContext context, TenoModel model) =>
    showRecorder(context, model);
Widget RecorderTransferStatus(TenoModel model) => const SizedBox.shrink();
void showRecorderHome(BuildContext context, TenoModel model) {}
