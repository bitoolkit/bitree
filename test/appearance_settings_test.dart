import 'package:bitree/app/settings_controller.dart';
import 'package:bitree/app/ui/appearance_screen.dart';
import 'package:bitree/app/ui/settings_screen.dart';
import 'package:bitree/main.dart';
import 'package:bitree/schedule/height_mode.dart';
import 'package:bitree/ui/app_menu_anchor.dart';
import 'package:bitree/ui/course_palette.dart';
import 'package:bitree/ui/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

void main() {
  testWidgets(
    'Appearance subpage exposes all appearance choices without developer mode',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = TestAppController();
      await controller.initialize();
      await controller.settings.setLanguage(AppLanguage.chinese);
      await tester.pumpWidget(
        BitreeApp(
          controller: controller,
          updateChecker: (context, {silent = false}) async {},
        ),
      );
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('设置'),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.settings.developerMode, isFalse);
      expect(find.byType(SegmentedButton<ThemeMode>), findsNothing);
      expect(find.text('深色模式调色板'), findsNothing);
      expect(find.text('课表高度'), findsNothing);
      await tester.tap(find.text('外观'));
      await tester.pumpAndSettle();
      expect(find.byType(AppearanceScreen), findsOneWidget);
      expect(find.text('课表高度'), findsOneWidget);
      expect(find.byType(SegmentedButton<TimetableHeightMode>), findsOneWidget);
      expect(find.text('浅色模式调色板'), findsOneWidget);
      expect(find.text('深色模式调色板'), findsOneWidget);
      expect(find.text('导入调色板'), findsOneWidget);
      expect(find.text('默认'), findsNWidgets(2));

      for (final (label, mode) in [
        ('浅色', ThemeMode.light),
        ('跟随系统', ThemeMode.system),
        ('深色', ThemeMode.dark),
      ]) {
        await tester.tap(
          find.descendant(
            of: find.byType(SegmentedButton<ThemeMode>),
            matching: find.text(label),
          ),
        );
        await tester.pumpAndSettle();
        expect(controller.settings.themeMode, mode);
        expect(
          tester
              .widget<SegmentedButton<ThemeMode>>(
                find.byType(SegmentedButton<ThemeMode>),
              )
              .selected,
          {mode},
        );
      }

      final systemPaletteSwitch = find.widgetWithText(
        SwitchListTile,
        '小组件使用系统调色板',
      );
      await tester.ensureVisible(systemPaletteSwitch);
      expect(tester.widget<SwitchListTile>(systemPaletteSwitch).value, isFalse);
      await tester.tap(systemPaletteSwitch);
      await tester.pumpAndSettle();
      expect(controller.settings.widgetUseSystemPalette, isTrue);
      expect(tester.widget<SwitchListTile>(systemPaletteSwitch).value, isTrue);
      final globalPaletteSwitch = find.widgetWithText(
        SwitchListTile,
        '全局系统调色板（实验性）',
      );
      await tester.ensureVisible(globalPaletteSwitch);
      expect(tester.widget<SwitchListTile>(globalPaletteSwitch).value, isFalse);
      await tester.tap(globalPaletteSwitch);
      await tester.pumpAndSettle();
      expect(controller.settings.globalUseSystemPalette, isTrue);
      expect(controller.settings.widgetUseSystemPalette, isTrue);
      expect(tester.widget<SwitchListTile>(globalPaletteSwitch).value, isTrue);
      // Missing platform colours keep the existing app appearance.
      expect(controller.settings.systemPalette, isNull);
      await tester.ensureVisible(find.text('深色模式调色板'));
      await tester.tap(find.text('深色模式调色板'));
      await tester.pumpAndSettle();
      for (final label in [
        '默认',
        'Slate Blue',
        'Espresso',
        'Deep Forest',
        'Deep Ocean',
        'Midnight Indigo',
        'Rosé Pine',
        'Catppuccin Mocha',
        'Catppuccin Macchiato',
        'Catppuccin Frappé',
        'Nord',
      ]) {
        expect(find.widgetWithText(AppMenuItemButton, label), findsOneWidget);
      }
      await tester.tap(
        find.widgetWithText(AppMenuItemButton, 'Catppuccin Mocha'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Catppuccin Mocha'), findsOneWidget);
      expect(controller.settings.paletteIdFor(Brightness.dark), 'mocha');
      expect(controller.settings.widgetUseSystemPalette, isTrue);
      final theme = Theme.of(tester.element(find.byType(AppearanceScreen)));
      expect(
        theme.extension<CoursePaletteTheme>()!.palette,
        same(controller.settings.paletteFor(Brightness.dark)),
      );
      final mochaScheme = controller.settings
          .paletteFor(Brightness.dark)!
          .colorScheme();
      expect(theme.colorScheme.surface, mochaScheme.surface);
      expect(theme.colorScheme.primary, mochaScheme.primary);
      expect(
        theme.colorScheme.surface,
        isNot(bitreeTheme(Brightness.dark).colorScheme.surface),
      );

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(AppearanceScreen), findsNothing);
      expect(find.text('深色模式调色板'), findsNothing);
      expect(find.widgetWithText(ListTile, '深色  Catppuccin Mocha'), findsOneWidget);
      await tester.tap(find.text('外观'));
      await tester.pumpAndSettle();
      expect(find.text('Catppuccin Mocha'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(systemPaletteSwitch).value, isTrue);
      expect(tester.widget<SwitchListTile>(globalPaletteSwitch).value, isTrue);
      expect(controller.settings.developerMode, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'Desktop appearance hides Android system palette toggles and applies light presets',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      try {
        final controller = TestAppController();
        await controller.initialize();
        await controller.settings.setLanguage(AppLanguage.chinese);
        await controller.settings.setTheme(ThemeMode.light);
        await tester.pumpWidget(
          BitreeApp(
            controller: controller,
            updateChecker: (context, {silent = false}) async {},
          ),
        );
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('设置'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('外观'));
        await tester.pumpAndSettle();

        expect(find.text('小组件使用系统调色板'), findsNothing);
        expect(find.text('全局系统调色板（实验性）'), findsNothing);

        final defaultLight = Theme.of(
          tester.element(find.byType(AppearanceScreen)),
        ).colorScheme;
        expect(defaultLight.primary, copper);

        await tester.tap(find.text('浅色模式调色板'));
        await tester.pumpAndSettle();
        for (final label in [
          '默认',
          'Slate Blue',
          'Warm Paper',
          'Misty Moss',
          'Sea Glass',
          'Wisteria',
          'Rosé Pine Dawn',
          'Catppuccin Latte',
          'Nord',
        ]) {
          expect(find.widgetWithText(AppMenuItemButton, label), findsOneWidget);
        }
        await tester.tap(find.widgetWithText(AppMenuItemButton, 'Slate Blue'));
        await tester.pumpAndSettle();
        final slateLight = Theme.of(
          tester.element(find.byType(AppearanceScreen)),
        ).colorScheme;
        expect(slateLight.primary, const Color(0xFF255188));
        expect(slateLight.primary, isNot(defaultLight.primary));
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
