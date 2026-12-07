import 'dart:async';
import 'dart:convert';

import 'package:bitree/agenda/model.dart';
import 'package:bitree/agenda/ui/calendar_screen.dart';
import 'package:bitree/app/settings_controller.dart';
import 'package:bitree/app/ui/app_screen.dart';
import 'package:bitree/app/ui/settings_screen.dart';
import 'package:bitree/app/ui/tools_screen.dart';
import 'package:bitree/main.dart';
import 'package:bitree/schedule/model.dart';
import 'package:bitree/schedule/store.dart';
import 'package:bitree/schedule/ui/home_screen.dart';
import 'package:bitree/school/storage.dart';
import 'package:bitree/ui/course_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

class _BlockingSchoolStorage extends MemorySchoolStorage {
  final readStarted = Completer<void>();
  final releaseRead = Completer<SchoolCredentials?>();

  @override
  Future<SchoolCredentials?> readCredentials() {
    if (!readStarted.isCompleted) readStarted.complete();
    return releaseRead.future;
  }
}

class _CountingScheduleStore extends MemoryScheduleStore {
  _CountingScheduleStore({super.selected});

  int reads = 0;

  @override
  Future<ScheduleLibrary> readAndMigrate() {
    reads++;
    return super.readAndMigrate();
  }
}

void main() {
  test('prepareFirstFrame completes schedule, agenda, and settings without waiting for slow account storage', () async {
    final schedule = SemesterSchedule(
      term: '2026-2027-1',
      firstMonday: DateTime.utc(2026, 8, 31),
      courses: [
        Course(
          id: 'c1',
          name: '大学物理AII',
          weekday: 1,
          startSection: 1,
          endSection: 2,
          weeks: [1, 2, 3],
          room: '理科教学楼 103',
        ),
      ],
    );
    final scheduleStore = _CountingScheduleStore(selected: schedule);
    final schoolStorage = _BlockingSchoolStorage();
    final preferences = MemoryPreferences({
      'theme': 'light',
      'coursePalettes': jsonEncode({
        'light': 'rose_pine_dawn',
        'dark': null,
        'custom': <String, Object?>{},
      }),
    });
    final controller = TestAppController(
      scheduleStore: scheduleStore,
      schoolStorage: schoolStorage,
      preferences: preferences,
      entries: [
        AgendaEntry(
          id: 'a1',
          title: '六级考试',
          kind: AgendaKind.exam,
          startsAt: DateTime.utc(2026, 12, 12, 9, 0),
          endsAt: DateTime.utc(2026, 12, 12, 11, 20),
        ),
      ],
    );

    await controller.prepareFirstFrame();

    expect(controller.timetable.ready, isTrue);
    expect(controller.timetable.schedule?.term, '2026-2027-1');
    expect(controller.agenda.ready, isTrue);
    expect(controller.agenda.entries.map((e) => e.title), ['六级考试']);
    expect(controller.settings.themeMode, ThemeMode.light);
    expect(
      controller.settings.paletteIdFor(Brightness.light),
      'rose_pine_dawn',
    );
    expect(schoolStorage.readStarted.isCompleted, isFalse);
    expect(controller.ready, isFalse);

    final fullInit = controller.initialize();
    await schoolStorage.readStarted.future;
    schoolStorage.releaseRead.complete(
      const SchoolCredentials(username: '20260001', password: 'secret'),
    );
    await fullInit;

    expect(controller.ready, isTrue);
    expect(controller.school.username, '20260001');
    // Calling initialize() after prepareFirstFrame() reuses the first-frame load.
    expect(scheduleStore.reads, 1);
  });

  testWidgets(
    'Production settings initialize loads only selected palettes first, then fills canonical order',
    (tester) async {
      final preferences = MemoryPreferences({
        'coursePalettes': jsonEncode({
          'light': 'rose_pine_dawn',
          'dark': 'ocean_dark',
          'custom': <String, Object?>{},
        }),
      });
      final settings = AppSettingsController(preferences);
      addTearDown(settings.dispose);

      await settings.initialize();

      expect(settings.paletteFor(Brightness.light)?.name, 'Rosé Pine Dawn');
      expect(settings.paletteFor(Brightness.dark)?.name, 'Deep Ocean');
      expect(settings.palettesFor(Brightness.light).keys, ['rose_pine_dawn']);
      expect(settings.palettesFor(Brightness.dark).keys, ['ocean_dark']);

      await settings.loadCoursePalettes();

      final expectedLight = [
        for (final id in CoursePalette.builtinIds)
          if (settings.palettesFor(Brightness.light).containsKey(id)) id,
      ];
      expect(
        settings.palettesFor(Brightness.light).keys.toList(),
        expectedLight,
      );
      expect(
        settings.palettesFor(Brightness.light).length +
            settings.palettesFor(Brightness.dark).length,
        CoursePalette.builtinIds.length,
      );
    },
  );

  testWidgets(
    'AppScreen mounts only HomeScreen on first frame and lazily mounts other tabs when visited',
    (tester) async {
      final preferences = MemoryPreferences({
        'theme': 'light',
        'language': 'chinese',
        'coursePalettes': jsonEncode({
          'light': 'rose_pine_dawn',
          'dark': null,
          'custom': <String, Object?>{},
        }),
      });
      final controller = TestAppController(preferences: preferences);
      await controller.prepareFirstFrame();

      await tester.pumpWidget(
        BitreeApp(
          controller: controller,
          updateChecker: (_, {silent = false}) async {},
        ),
      );

      // First frame already paints the saved theme palette without a flash.
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.light);
      expect(app.locale, const Locale('zh'));
      expect(
        app.theme?.colorScheme.surface,
        controller.settings.paletteFor(Brightness.light)?.baseColor,
      );
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(CalendarScreen), findsNothing);
      expect(find.byType(ToolsScreen), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);
      // No loading bar once timetable is ready, even before background init completes.
      expect(find.byType(LinearProgressIndicator), findsNothing);

      final bar = find.byType(NavigationBar);
      await tester.tap(find.descendant(of: bar, matching: find.text('日程')));
      await tester.pump();
      expect(find.byType(CalendarScreen), findsOneWidget);
      expect(find.byType(ToolsScreen), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);

      await tester.tap(find.descendant(of: bar, matching: find.text('设置')));
      await tester.pump();
      expect(find.byType(SettingsScreen), findsOneWidget);
      // Returning to tab 0 preserves previously visited tabs.
      await tester.tap(find.descendant(of: bar, matching: find.text('首页')));
      await tester.pump();
      expect(find.byType(CalendarScreen, skipOffstage: false), findsOneWidget);
      expect(find.byType(SettingsScreen, skipOffstage: false), findsOneWidget);

      final themeBeforeBg = tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .theme;
      await controller.initialize();
      await tester.pumpAndSettle();
      expect(find.byType(AppScreen), findsOneWidget);
      // Background initialize and non-theme settings do not rebuild ThemeData.
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme,
        same(themeBeforeBg),
      );
      await controller.settings.setAgendaLayoutDays(7);
      await tester.pump();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme,
        same(themeBeforeBg),
      );
    },
  );
}
