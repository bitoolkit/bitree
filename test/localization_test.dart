import 'package:bitree/app/controller.dart';
import 'package:bitree/app/settings_controller.dart';
import 'package:bitree/app/ui/app_screen.dart';
import 'package:bitree/l10n/formats.dart';
import 'package:bitree/l10n/l10n.dart';
import 'package:bitree/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

Widget _app(AppController controller) => ListenableBuilder(
  listenable: Listenable.merge([controller, controller.settings]),
  builder: (context, _) => MaterialApp(
    theme: bitreeTheme(Brightness.light),
    locale: controller.settings.language.locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: bitreeLocalizationsDelegates,
    home: AppScreen(controller: controller),
  ),
);

List<String> _navigationLabels(WidgetTester tester) => tester
    .widget<NavigationBar>(find.byType(NavigationBar))
    .destinations
    .cast<NavigationDestination>()
    .map((destination) => destination.label)
    .toList();

void main() {
  testWidgets('Language selection updates the UI and persists', (tester) async {
    final preferences = MemoryPreferences();
    final controller = TestAppController(preferences: preferences);
    await controller.settings.setLanguage(AppLanguage.chinese);
    await tester.pumpWidget(_app(controller));

    expect(_navigationLabels(tester), ['首页', '日程', '工具', '设置']);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('设置'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('语言'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(_navigationLabels(tester), ['Home', 'Agenda', 'Tools', 'Settings']);
    expect(find.text('Language'), findsOneWidget);
    expect(preferences.value('language'), AppLanguage.english.name);
  });

  test('Saved language preference is restored on startup', () async {
    final controller = TestAppController(
      preferences: MemoryPreferences({'language': AppLanguage.english.name}),
    );

    await controller.initialize();

    expect(controller.settings.language, AppLanguage.english);
  });

  test('The home month header does not repeat the month suffix', () async {
    for (final locale in [const Locale('zh'), const Locale('en')]) {
      final l10n = await AppLocalizations.delegate.load(locale);
      final month = localizedMonth(l10n, 10);
      expect(l10n.monthHeader(month), month);
    }
  });

  test(
    'Scoped delegates load Material, Cupertino, and Widgets localizations',
    () async {
      final materialDelegate = bitreeLocalizationsDelegates
          .whereType<LocalizationsDelegate<MaterialLocalizations>>()
          .single;
      final cupertinoDelegate = bitreeLocalizationsDelegates
          .whereType<LocalizationsDelegate<CupertinoLocalizations>>()
          .single;
      final widgetsDelegate = bitreeLocalizationsDelegates
          .whereType<LocalizationsDelegate<WidgetsLocalizations>>()
          .single;

      final zhMaterial = await materialDelegate.load(const Locale('zh'));
      final enMaterial = await materialDelegate.load(const Locale('en'));
      final zhCupertino = await cupertinoDelegate.load(const Locale('zh'));
      final enCupertino = await cupertinoDelegate.load(const Locale('en'));
      final zhWidgets = await widgetsDelegate.load(const Locale('zh'));
      final enWidgets = await widgetsDelegate.load(const Locale('en'));

      expect(zhMaterial.okButtonLabel, '确定');
      expect(zhMaterial.formatShortDate(DateTime(2026, 12, 7)), '2026年12月7日');
      expect(enMaterial.okButtonLabel, 'OK');
      expect(zhCupertino.todayLabel, '今天');
      expect(enCupertino.todayLabel, 'Today');
      expect(zhWidgets.copyButtonLabel, '复制');
      expect(enWidgets.copyButtonLabel, 'Copy');
    },
  );
}
