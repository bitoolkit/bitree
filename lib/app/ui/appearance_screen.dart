import 'package:flutter/material.dart';

import '../../l10n/formats.dart';
import '../../l10n/l10n.dart';
import '../../schedule/height_mode.dart';
import '../../ui/app_page.dart';
import '../../ui/section_label.dart';
import '../../ui/selection_controls.dart';
import '../settings_controller.dart';
import 'palette_settings.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key, required this.settings});

  final AppSettingsController settings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    Widget card(Widget child) => Material(
      color: dark ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest,
      elevation: dark ? 0 : 0.4,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: dark ? 0.55 : 0.72),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
    return AppRoutePage(
      title: l10n.appearance,
      maxWidth: 780,
      child: ListenableBuilder(
        listenable: Listenable.merge([settings, settings.timetableHeightMode]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSegmentedControl<ThemeMode>(
                    options: {
                      for (final mode in ThemeMode.values)
                        mode: mode.localizedLabel(l10n),
                    },
                    value: settings.themeMode,
                    onChanged: settings.setTheme,
                  ),
                  const SizedBox(height: 16),
                  PaletteSettings(settings: settings),
                  if (Theme.of(context).platform == TargetPlatform.android) ...[
                    const SizedBox(height: 4),
                    AppToggleTile(
                      leading: const Icon(Icons.auto_awesome_outlined),
                      title: Text(l10n.widgetUsesSystemPalette),
                      value: settings.widgetUseSystemPalette,
                      onChanged: settings.setWidgetUseSystemPalette,
                    ),
                    AppToggleTile(
                      leading: const Icon(Icons.color_lens_outlined),
                      title: Text(l10n.globalSystemPaletteExperimental),
                      value: settings.globalUseSystemPalette,
                      onChanged: settings.setGlobalUseSystemPalette,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            AppSectionHeader(l10n.timetableHeight),
            card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSegmentedControl<TimetableHeightMode>(
                    options: {
                      TimetableHeightMode.fit: l10n.timetableHeightFit,
                      TimetableHeightMode.normal: l10n.timetableHeightNormal,
                    },
                    value: settings.timetableHeightMode.value,
                    onChanged: settings.setTimetableHeightMode,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      l10n.timetableHeightHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
