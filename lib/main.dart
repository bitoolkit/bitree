import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'academics/controller.dart';
import 'academics/store.dart';
import 'agenda/controller.dart';
import 'agenda/store.dart';
import 'app/controller.dart';
import 'app/settings_controller.dart';
import 'app/ui/app_screen.dart';
import 'core/diagnostics.dart';
import 'core/platform/system_palette.dart';
import 'l10n/l10n.dart';
import 'schedule/store.dart';
import 'school/service.dart';
import 'school/storage.dart';
import 'ui/course_palette.dart';
import 'ui/theme.dart';
import 'updates/ui/update_check.dart' as updates;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final diagnostics = AppDiagnostics.instance;
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    diagnostics.error(
      'Flutter',
      details.exception,
      details.stack ?? StackTrace.current,
    );
  };
  WidgetsBinding.instance.platformDispatcher.onError = (failure, stack) {
    diagnostics.report('未处理的异常', failure, stack);
    return false;
  };
  diagnostics.info('启动 BITree（${Platform.operatingSystem}）');

  final schoolStorage = SchoolStorage();
  final controller = AppController(
    store: ScheduleStore(),
    school: SchoolService(),
    schoolStorage: schoolStorage,
    preferences: SharedPreferencesAsync(),
    agenda: AgendaController(AgendaStore()),
    academics: AcademicController(AcademicStore()),
  );
  await controller.prepareFirstFrame();
  runApp(BitreeApp(controller: controller));
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(controller.initialize()),
  );
}

class BitreeApp extends StatefulWidget {
  const BitreeApp({
    super.key,
    required this.controller,
    this.updateChecker = updates.checkForUpdates,
  });

  final AppController controller;
  final AppUpdateChecker updateChecker;

  @override
  State<BitreeApp> createState() => _BitreeAppState();
}

class _BitreeAppState extends State<BitreeApp> {
  late ThemeMode _themeMode;
  late AppLanguage _language;
  CoursePalette? _lightPalette;
  CoursePalette? _darkPalette;
  SystemPalette? _systemPalette;
  late ThemeData _lightTheme;
  late ThemeData _darkTheme;

  @override
  void initState() {
    super.initState();
    _syncThemes(force: true);
    widget.controller.settings.addListener(_onSettingsChanged);
  }

  @override
  void didUpdateWidget(covariant BitreeApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller.settings != widget.controller.settings) {
      oldWidget.controller.settings.removeListener(_onSettingsChanged);
      widget.controller.settings.addListener(_onSettingsChanged);
      _syncThemes(force: true);
    }
  }

  @override
  void dispose() {
    widget.controller.settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (_syncThemes()) setState(() {});
  }

  bool _syncThemes({bool force = false}) {
    final settings = widget.controller.settings;
    final nextMode = settings.themeMode;
    final nextLanguage = settings.language;
    final nextLight = settings.paletteFor(Brightness.light);
    final nextDark = settings.paletteFor(Brightness.dark);
    final nextSystem = settings.systemPalette;

    final systemChanged = force || nextSystem != _systemPalette;
    final lightChanged = systemChanged || nextLight != _lightPalette;
    final darkChanged = systemChanged || nextDark != _darkPalette;
    final changed =
        lightChanged ||
        darkChanged ||
        nextMode != _themeMode ||
        nextLanguage != _language;
    if (!changed) return false;

    _themeMode = nextMode;
    _language = nextLanguage;
    _lightPalette = nextLight;
    _darkPalette = nextDark;
    _systemPalette = nextSystem;
    if (lightChanged) {
      _lightTheme = bitreeTheme(
        Brightness.light,
        coursePalette: nextLight,
        systemPalette: nextSystem,
      );
    }
    if (darkChanged) {
      _darkTheme = bitreeTheme(
        Brightness.dark,
        coursePalette: nextDark,
        systemPalette: nextSystem,
      );
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    onGenerateTitle: (context) => context.l10n.appName,
    debugShowCheckedModeBanner: false,
    theme: _lightTheme,
    darkTheme: _darkTheme,
    themeMode: _themeMode,
    locale: _language.locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: bitreeLocalizationsDelegates,
    home: AppScreen(
      controller: widget.controller,
      updateChecker: widget.updateChecker,
    ),
  );
}
