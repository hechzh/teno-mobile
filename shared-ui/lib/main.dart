import 'dart:async';
import 'package:flutter/material.dart';
import 'core/model.dart';
import 'ui/widgets.dart';
import 'features/routes/home.dart';
import 'features/login.dart';
import 'features/routes/personal_home.dart';
import 'ui/personal_widgets.dart';
import 'l10n/ui_strings.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(TenoApp(model: TenoModel()));
}

class TenoApp extends StatefulWidget {
  const TenoApp({
    super.key,
    required this.model,
    this.initialize = true,
    this.builder,
  });
  final TenoModel model;
  final bool initialize;
  final TransitionBuilder? builder;
  @override
  State<TenoApp> createState() => _TenoAppState();
}

class _TenoAppState extends State<TenoApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    widget.model.setRecorderForeground(
      lifecycle == null || lifecycle == AppLifecycleState.resumed,
    );
    if (widget.initialize) unawaited(widget.model.initialize());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.model.setRecorderForeground(state == AppLifecycleState.resumed);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.model,
    builder: (context, _) => MaterialApp(
      title: 'Teno',
      initialRoute: '/',
      navigatorObservers: [personalRouteObserver],
      builder: widget.builder,
      locale: widget.model.interfaceLanguage == 'system'
          ? null
          : Locale(widget.model.interfaceLanguage),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeResolutionCallback: (locale, supported) =>
          locale?.languageCode == 'zh'
          ? const Locale('zh')
          : const Locale('en'),
      debugShowCheckedModeBanner: false,
      theme:
          widget.model.webExperience ||
              widget.model.personalCore ||
              !widget.model.signedIn
          ? personalTheme(false, webExperience: widget.model.webExperience)
          : tenoTheme(),
      darkTheme: personalTheme(true, webExperience: widget.model.webExperience),
      themeMode: !widget.model.personalCore
          ? ThemeMode.light
          : switch (widget.model.personalSettings['theme']) {
              'light' => ThemeMode.light,
              'dark' => ThemeMode.dark,
              _ => ThemeMode.system,
            },
      // Reset the complete route stack when the account changes.
      key: ValueKey(widget.model.runtime?.session.scope ?? 'initializing'),
      home: widget.model.runtime == null
          ? Scaffold(
              body: Center(
                child: widget.model.error.isEmpty
                    ? const CircularProgressIndicator()
                    : ErrorNotice(
                        widget.model.error,
                        retry: () => unawaited(widget.model.initialize()),
                      ),
              ),
            )
          : widget.model.signedIn
          ? widget.model.webExperience || widget.model.personalCore
                ? PersonalHome(widget.model)
                : HomePage(widget.model)
          : LoginPage(widget.model),
    ),
  );
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.model.dispose();
    super.dispose();
  }
}
