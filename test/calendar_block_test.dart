import 'dart:math' as math;

import 'package:bitree/agenda/agenda_color.dart';
import 'package:bitree/agenda/calendar.dart';
import 'package:bitree/agenda/deadline_source.dart';
import 'package:bitree/agenda/model.dart';
import 'package:bitree/agenda/ui/agenda_color_palette.dart';
import 'package:bitree/agenda/ui/calendar_block.dart';
import 'package:bitree/agenda/ui/timeline_colors.dart';
import 'package:bitree/schedule/building_palette.dart';
import 'package:bitree/ui/course_palette.dart';
import 'package:bitree/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/course_palettes.dart';
import 'support/system_palette.dart';
import 'support/test_app.dart';

double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  final lighter = math.max(first, second);
  final darker = math.min(first, second);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  final palettes = testPalettes();
  test('Agenda colours harmonize Base with accent and keep Text readable', () {
    for (final (id, accent) in [
      ('mocha', 0xFFB4BEFE),
      ('macchiato', 0xFFB7BDF8),
      ('frappe', 0xFFBABBF1),
    ]) {
      final palette = palettes[id]!;
      final colors = palette.agendaColors;
      expect(colors.accent, accent);
      expect(colors.text, palette.colorScheme().onSurface.toARGB32());
      expect(colors.fill, isNot(palette.baseColor.toARGB32()));
      expect(colors.fill, isNot(accent));
      expect(
        _contrast(Color(colors.text), Color(colors.fill)),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'A custom agenda color overrides the default color in $brightness',
      (tester) async {
        final theme = bitreeTheme(brightness);
        final values = agendaColorValues(theme.colorScheme, AgendaColor.green);
        final controller = TestAppController();
        final event = AgendaEntry(
          id: 'custom-color',
          title: '自定义颜色',
          kind: AgendaKind.event,
          startsAt: DateTime.utc(2026, 11, 17, 18),
          endsAt: DateTime.utc(2026, 11, 17, 19),
          color: AgendaColor.green,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 120,
                  height: 120,
                  child: CalendarBlockTile(
                    items: [CalendarItem.agenda(event)],
                    timetable: controller.timetable,
                    agenda: controller.agenda,
                    isToday: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final material = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(CalendarBlockTile),
                matching: find.byType(Material),
              )
              .first,
        );
        final title = tester.widget<Text>(find.text(event.title));
        expect(material.color, values.fill);
        expect(title.style!.color, values.text);
        expect(
          (material.shape! as RoundedRectangleBorder).side.color,
          values.accent.withValues(alpha: 0.42),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final brightness in Brightness.values) {
    for (final system in [false, true]) {
      for (final palette in <CoursePalette?>[
        null,
        ...palettes.values,
        lightTestPalette(),
      ]) {
        testWidgets(
          'Home and timeline event blocks stay visible with ${palette?.name ?? 'default'}, system=$system, $brightness',
          (tester) async {
            final systemPalette = system ? testSystemPalette() : null;
            final theme = bitreeTheme(
              brightness,
              coursePalette: palette,
              systemPalette: systemPalette,
            );
            final original = bitreeTheme(
              brightness,
              systemPalette: systemPalette,
            );
            final activePalette =
                !system && palette != null && palette.brightness == brightness
                ? palette
                : null;
            if (activePalette != null) {
              expect(theme.colorScheme, activePalette.colorScheme());
              expect(
                theme.scaffoldBackgroundColor,
                activePalette.colorScheme().surface,
              );
            } else {
              expect(theme.colorScheme, original.colorScheme);
              expect(
                theme.scaffoldBackgroundColor,
                original.scaffoldBackgroundColor,
              );
            }
            final paletteColors = palette?.agendaColors;
            final cat = brightness == palette?.brightness && !system
                ? paletteColors
                : null;
            final scheme = theme.colorScheme;
            final controller = TestAppController();
            final startsAt = DateTime.utc(2026, 11, 17, 10);
            final event = AgendaEntry(
              id: 'manual',
              title: '手动日程',
              kind: AgendaKind.event,
              startsAt: startsAt,
              endsAt: startsAt.add(const Duration(hours: 1)),
            );
            final exam = AgendaEntry(
              id: 'exam',
              title: '期末考试',
              kind: AgendaKind.exam,
              startsAt: startsAt.add(const Duration(hours: 2)),
              endsAt: startsAt.add(const Duration(hours: 3)),
            );

            Future<void> show(AgendaEntry entry) async {
              await tester.pumpWidget(
                MaterialApp(
                  theme: theme,
                  home: Scaffold(
                    body: Center(
                      child: SizedBox(
                        width: 120,
                        height: 120,
                        child: CalendarBlockTile(
                          items: [CalendarItem.agenda(entry)],
                          timetable: controller.timetable,
                          agenda: controller.agenda,
                          isToday: false,
                        ),
                      ),
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();
            }

            Material block() => tester.widget<Material>(
              find
                  .descendant(
                    of: find.byType(CalendarBlockTile),
                    matching: find.byType(Material),
                  )
                  .first,
            );
            BorderSide side() =>
                (block().shape! as RoundedRectangleBorder).side;

            await show(event);
            final material = block();
            final title = tester.widget<Text>(find.text(event.title));
            final fill = cat == null
                ? scheme.primaryContainer
                : Color(cat.fill);
            final text = cat == null
                ? scheme.onPrimaryContainer
                : Color(cat.text);
            final accent = cat == null ? scheme.primary : Color(cat.accent);
            expect(material.color, fill);
            expect(title.style!.color, text);
            expect(side().color, accent.withValues(alpha: 0.42));
            final context = tester.element(find.byType(CalendarBlockTile));
            final timeline = agendaTimelineColors(context, event, startsAt);
            expect(timeline, (fill: fill, text: text, accent: accent));
            if (cat != null) {
              final finished = agendaTimelineColors(
                context,
                event,
                startsAt.add(const Duration(hours: 2)),
              );
              expect(finished.fill, fill.withValues(alpha: fill.a * 0.5));
              final deadline = AgendaEntry(
                id: 'manual-ddl',
                title: '自建 DDL',
                kind: AgendaKind.deadline,
                startsAt: startsAt,
              );
              expect(
                agendaTimelineColors(context, deadline, startsAt),
                timeline,
              );
              expect(
                agendaTimelineColors(
                  context,
                  deadline.copyWith(done: true),
                  startsAt,
                ),
                (
                  fill: fill.withValues(alpha: 0.5),
                  text: text.withValues(alpha: 0.5),
                  accent: accent.withValues(alpha: 0.5),
                ),
              );
            }
            for (final (source, building) in [
              (DeadlineSource.lexue, '工程训练中心'),
              (DeadlineSource.eclass, '文化体育中心'),
            ]) {
              final sourcePalette = buildingPaletteNamed(building)!;
              final values = brightness == Brightness.dark
                  ? sourcePalette.dark
                  : sourcePalette.light;
              final deadline = AgendaEntry(
                id: source.name,
                title: '平台作业',
                kind: AgendaKind.deadline,
                startsAt: startsAt,
                source: source,
              );
              expect(agendaTimelineColors(context, deadline, startsAt), (
                fill: Color(values.fill),
                text: Color(values.text),
                accent: Color(values.accent),
              ));
            }
            expect(side().width, 1);
            // The fill is deliberately subtle in light mode; the outline accent
            // and text must carry visibility under both the app and system palettes.
            expect(_contrast(accent, material.color!), greaterThan(3));
            expect(_contrast(accent, scheme.surface), greaterThan(3));
            expect(
              _contrast(title.style!.color!, material.color!),
              greaterThan(4.5),
            );

            await show(exam);
            final examMaterial = block();
            final examTitle = tester.widget<Text>(find.text(exam.title));
            expect(examMaterial.color, scheme.errorContainer);
            expect(examTitle.style!.color, scheme.onErrorContainer);
            expect(side().color, scheme.error.withValues(alpha: 0.42));
            expect(
              _contrast(scheme.error, examMaterial.color!),
              greaterThan(3),
            );
            expect(
              _contrast(examTitle.style!.color!, examMaterial.color!),
              greaterThan(4.5),
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
