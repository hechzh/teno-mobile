import 'package:flutter/material.dart';
import '../l10n/ui_strings.dart';
import '../ui/prototype_icon.dart';

enum RecordingSheetLayout { standard, form, actions, sharing }

/// Bottom sheet shared by the actions and forms inside a recording.
Future<T?> showRecordingSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  RecordingSheetLayout layout = RecordingSheetLayout.standard,
  bool scrollBody = true,
  double heightFraction = .88,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    barrierColor: layout == RecordingSheetLayout.actions
        ? const Color(0x44000000)
        : Colors.black.withValues(alpha: .20),
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (sheet) {
      final media = MediaQuery.of(sheet);
      final theme = Theme.of(sheet);
      final form = layout == RecordingSheetLayout.form;
      final centerTitle = layout == RecordingSheetLayout.sharing;
      final (bodyPadding, headerPadding, closeSize) = switch (layout) {
        RecordingSheetLayout.form => (
          const EdgeInsets.fromLTRB(20, 0, 20, 24),
          const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          const Size(32, 44),
        ),
        RecordingSheetLayout.actions => (
          const EdgeInsets.fromLTRB(21, 0, 21, 21),
          const EdgeInsets.fromLTRB(21, 12, 21, 0),
          const Size(44, 48),
        ),
        RecordingSheetLayout.sharing => (
          const EdgeInsets.fromLTRB(20, 10, 20, 23),
          const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          const Size(44, 44),
        ),
        RecordingSheetLayout.standard => (
          const EdgeInsets.fromLTRB(20, 4, 20, 22),
          const EdgeInsets.fromLTRB(20, 10, 8, 8),
          const Size(40, 40),
        ),
      };
      final border = OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: theme.colorScheme.outlineVariant),
      );
      final formTheme = theme.copyWith(
        visualDensity: VisualDensity.standard,
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(
              color: theme.colorScheme.onSurface,
              width: 2,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          constraints: const BoxConstraints(minHeight: 52),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: (theme.filledButtonTheme.style ?? const ButtonStyle())
              .copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(0, 47)),
                shape: const WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                ),
              ),
        ),
      );
      return Theme(
        data: form ? formTheme : theme,
        child: Padding(
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight:
                  (media.size.height - media.viewInsets.bottom) *
                  heightFraction,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: headerPadding,
                    child: Row(
                      children: [
                        if (centerTitle) SizedBox(width: closeSize.width),
                        Expanded(
                          child: UiText(
                            title,
                            textAlign: centerTitle
                                ? TextAlign.center
                                : TextAlign.start,
                            style: const TextStyle(
                              fontSize: 18,
                              height: 1.4,
                              letterSpacing: 0,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        SizedBox.fromSize(
                          size: closeSize,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            style: IconButton.styleFrom(
                              visualDensity: VisualDensity.standard,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            tooltip: ui(sheet, 'Close'),
                            icon: PrototypeIcon(
                              'x',
                              size: 16,
                              color: theme.colorScheme.onSurface,
                            ),
                            onPressed: () => Navigator.pop(sheet),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: scrollBody
                        ? SingleChildScrollView(
                            padding: bodyPadding,
                            child: Builder(builder: builder),
                          )
                        : Padding(
                            padding: bodyPadding,
                            child: Builder(builder: builder),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class RecordingSheetSecondary extends StatelessWidget {
  const RecordingSheetSecondary(
    this.label, {
    required this.onPressed,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final chinese = Localizations.localeOf(context).languageCode == 'zh';
    final button = TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(41, 62),
        padding: EdgeInsets.symmetric(horizontal: chinese ? 10 : 4),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: UiText(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15, height: 1.55, letterSpacing: 0),
      ),
    );
    return chinese
        ? SizedBox(
            width: (MediaQuery.textScalerOf(context).scale(15) + 20)
                .clamp(41, double.infinity)
                .toDouble(),
            child: button,
          )
        : button;
  }
}

class RecordingSheetHint extends StatelessWidget {
  const RecordingSheetHint(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: UiText(
      message,
      style: TextStyle(
        fontSize: 12,
        height: 1.7,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}
