import 'package:flutter/material.dart';

import '../../agenda/deadline_clear_scope.dart';
import '../../agenda/ui/clear_deadlines_sheet.dart';
import '../../l10n/formats.dart';
import '../../l10n/l10n.dart';
import '../../mooc/ui/mooc_sheet.dart';
import '../../schedule/ui/week_range_dialog.dart';
import '../../school/ui/school_account.dart';
import '../../sync/controller.dart';
import '../../sync/ui/sync.dart';
import '../../ui/app_dialog.dart';
import '../../ui/app_menu_anchor.dart';
import '../../ui/app_menu_trigger.dart';
import '../../ui/app_notice.dart';
import '../../ui/app_page.dart';
import '../../ui/section_label.dart';
import '../../ui/selection_controls.dart';
import '../controller.dart';
import '../settings_controller.dart';
import 'about_dialog.dart';
import 'agenda_layout_days_settings.dart';
import 'appearance_screen.dart';
import 'deadline_cutoff_settings.dart';
import 'logs_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    required this.checkingForUpdates,
    required this.onCheckForUpdates,
  });

  final AppController controller;
  final bool checkingForUpdates;
  final VoidCallback onCheckForUpdates;

  Future<bool> _selectTerm(BuildContext context, String term) =>
      controller.timetable.selectTerm(
        term,
        importTerm: (term) async {
          if (!context.mounted) return false;
          return await startSync(
                context,
                controller,
                targets: {SyncTarget.schedule},
                term: term,
              ) ==
              true;
        },
      );

  Future<void> _clearSchedule(BuildContext context) async {
    final l10n = context.l10n;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.settingsDeleteScheduleQuestion,
      body: l10n.settingsDeleteScheduleBody,
      confirmLabel: l10n.settingsDeleteSchedule,
      destructive: true,
    );
    if (!confirmed) return;
    final cleared = await controller.timetable.clear();
    if (!cleared && context.mounted) {
      showAppNotice(context, context.l10n.operationDeleteFailed);
    }
  }

  Future<void> _resetDefaultDeadlineTails(BuildContext context) async {
    final count = await controller.agenda.resetDefaultDeadlineTails();
    if (!context.mounted) return;
    showAppNotice(
      context,
      count == null
          ? context.l10n.operationSaveFailed
          : context.l10n.settingsResetDefaultDeadlineTailsResult(count),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      controller,
      controller.settings,
      controller.timetable,
      controller.agenda,
    ]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final deadlineCount = controller.agenda.countDeadlinesIn(
      DeadlineClearScope.values,
    );

    final divider = Divider(
      height: 1,
      thickness: 1,
      indent: 14,
      endIndent: 14,
      color: scheme.outlineVariant.withValues(alpha: 0.45),
    );
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = controller.settings.paletteFor(
      Theme.of(context).brightness,
    );
    final activePalette = palette?.name ?? l10n.defaultPalette;
    final swatchColors =
        palette?.previewAccents ??
        [scheme.primary, const Color(0xFF1A5998), const Color(0xFF026947)];

    Widget cardGroup(List<Widget> children, {bool dividers = true}) => Material(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0 && dividers) divider,
            children[i],
          ],
        ],
      ),
    );

    Widget section(
      String title,
      List<Widget> children, {
      bool dividers = true,
      bool boxed = true,
    }) => Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionHeader(title),
          if (boxed)
            cardGroup(children, dividers: dividers)
          else ...[
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0 && dividers) divider,
              children[i],
            ],
          ],
        ],
      ),
    );

    const tilePadding = EdgeInsets.symmetric(horizontal: 14, vertical: 2);

    return AppPage(
      title: Text(l10n.navSettings),
      maxWidth: 820,
      backgroundColor: dark ? scheme.surface : scheme.surfaceContainerLow,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          cardGroup([
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: SchoolAccount(controller: controller.school),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: MoocAccountTile(controller: controller.mooc),
            ),
          ]),
          const SizedBox(height: 16),
          cardGroup([
            ListTile(
              contentPadding: tilePadding,
              leading: const Icon(Icons.palette_outlined),
              title: Text(l10n.appearance),
              subtitle: Text(
                '${controller.settings.themeMode.localizedLabel(l10n)}  $activePalette',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final color in swatchColors)
                    Container(
                      width: 11,
                      height: 11,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: scheme.outlineVariant.withValues(alpha: 0.5),
                          width: 0.5,
                        ),
                      ),
                    ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded, size: 20),
                ],
              ),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) =>
                      AppearanceScreen(settings: controller.settings),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.translate_rounded, size: 20),
                      const SizedBox(width: 14),
                      Text(
                        l10n.language,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AppSegmentedControl<AppLanguage>(
                    options: {
                      AppLanguage.system: l10n.followSystem,
                      AppLanguage.chinese: l10n.languageChinese,
                      AppLanguage.english: l10n.languageEnglish,
                    },
                    value: controller.settings.language,
                    onChanged: controller.settings.setLanguage,
                  ),
                ],
              ),
            ),
          ]),
          if (controller.timetable.schedule != null)
            section(l10n.settingsLocalSchedule, [
              LayoutBuilder(
                builder: (context, constraints) => AppMenuAnchor(
                  menuWidth: constraints.maxWidth,
                  menuChildren: [
                    for (final term in controller.timetable.terms)
                      AppMenuItemButton(
                        selected: controller.timetable.schedule!.term == term,
                        onPressed: controller.timetable.busy
                            ? null
                            : () => _selectTerm(context, term),
                        child: Text(localizedTerm(l10n, term)),
                      ),
                  ],
                  builder: (context, menu, isOpen) => ListTile(
                    contentPadding: tilePadding,
                    leading: const Icon(Icons.calendar_month_outlined),
                    title: Text(l10n.settingsTerm),
                    subtitle: Text(
                      localizedTerm(l10n, controller.timetable.schedule!.term),
                    ),
                    trailing: SizedBox.square(
                      dimension: 20,
                      child: Center(child: AppMenuArrow(isOpen: isOpen)),
                    ),
                    onTap: controller.timetable.busy
                        ? null
                        : () => isOpen ? menu.close() : menu.open(),
                  ),
                ),
              ),
              ListTile(
                contentPadding: tilePadding,
                leading: const Icon(Icons.date_range_outlined),
                title: Text(l10n.settingsWeekManagement),
                subtitle: Text(
                  l10n.weekRangeShort(
                    controller.timetable.schedule!.firstWeek,
                    controller.timetable.schedule!.lastWeek,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                onTap: controller.timetable.busy
                    ? null
                    : () => manageTermWeeks(context, controller.timetable),
              ),
            ]),
          section(l10n.settingsLocalAgenda, [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: AgendaLayoutDaysSettingsTile(
                settings: controller.settings,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: DeadlineCutoffSettingsTile(settings: controller.settings),
            ),
            ValueListenableBuilder(
              valueListenable: controller.settings.agendaEventInfoBar,
              builder: (context, infoBar, _) => SwitchListTile(
                key: const ValueKey('agenda-event-info-bar-settings'),
                contentPadding: tilePadding,
                secondary: const Icon(Icons.article_outlined),
                title: Text(l10n.settingsAgendaEventInfoBar),
                subtitle: Text(l10n.settingsAgendaEventInfoBarDescription),
                value: infoBar,
                onChanged: controller.settings.setAgendaEventInfoBar,
              ),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: Material(
              color: dark
                  ? scheme.errorContainer.withValues(alpha: 0.28)
                  : scheme.surfaceContainerLowest,
              elevation: dark ? 0 : 0.4,
              shadowColor: Colors.black.withValues(alpha: 0.06),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: scheme.error.withValues(alpha: 0.35)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (controller.timetable.schedule != null) ...[
                    ListTile(
                      contentPadding: tilePadding,
                      leading: Icon(
                        Icons.delete_outline_rounded,
                        color: scheme.error,
                      ),
                      title: Text(
                        l10n.settingsDeleteLocalSchedule,
                        style: TextStyle(color: scheme.error),
                      ),
                      onTap: controller.timetable.busy
                          ? null
                          : () => _clearSchedule(context),
                    ),
                    Divider(
                      height: 1,
                      indent: 14,
                      endIndent: 14,
                      color: scheme.error.withValues(alpha: 0.18),
                    ),
                  ],
                  ListTile(
                    contentPadding: tilePadding,
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      color: scheme.error,
                    ),
                    title: Text(
                      l10n.settingsDeleteDeadlines,
                      style: TextStyle(color: scheme.error),
                    ),
                    subtitle: Text(
                      l10n.settingsDeleteDeadlinesBody(deadlineCount),
                    ),
                    onTap:
                        !controller.agenda.ready ||
                            controller.agenda.busy ||
                            deadlineCount == 0
                        ? null
                        : () => showClearDeadlines(context, controller.agenda),
                  ),
                ],
              ),
            ),
          ),
          section(l10n.settingsApplication, [
            ListTile(
              contentPadding: tilePadding,
              leading: const Icon(Icons.description_outlined),
              title: Text(l10n.settingsExportLogs),
              trailing: const Icon(Icons.chevron_right_rounded, size: 20),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const LogsScreen()),
              ),
            ),
            ListTile(
              contentPadding: tilePadding,
              leading: checkingForUpdates
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  : const Icon(Icons.system_update_outlined),
              title: Text(
                checkingForUpdates
                    ? l10n.settingsCheckingUpdates
                    : l10n.settingsCheckUpdates,
              ),
              trailing: checkingForUpdates
                  ? const SizedBox(width: 20, height: 20)
                  : const Icon(Icons.chevron_right_rounded, size: 20),
              onTap: checkingForUpdates ? null : onCheckForUpdates,
            ),
            ListTile(
              contentPadding: tilePadding,
              leading: const Icon(Icons.info_outline_rounded),
              title: Text(l10n.settingsAbout),
              trailing: const Icon(Icons.chevron_right_rounded, size: 20),
              onTap: () => showBitreeAboutDialog(context, controller.settings),
            ),
          ]),
          if (controller.settings.developerMode)
            section(l10n.settingsDeveloperOptions, [
              ListTile(
                key: const ValueKey('reset-default-deadline-tails'),
                contentPadding: tilePadding,
                leading: const Icon(Icons.restart_alt_rounded),
                title: Text(l10n.settingsResetDefaultDeadlineTails),
                subtitle: Text(
                  l10n.settingsResetDefaultDeadlineTailsDescription,
                ),
                onTap: !controller.agenda.ready || controller.agenda.busy
                    ? null
                    : () => _resetDefaultDeadlineTails(context),
              ),
              ValueListenableBuilder(
                valueListenable: controller.settings.agendaLaneCompaction,
                builder: (context, laneCompaction, _) => SwitchListTile(
                  key: const ValueKey('agenda-lane-compaction-settings'),
                  contentPadding: tilePadding,
                  secondary: const Icon(Icons.view_column_outlined),
                  title: Text(l10n.settingsAgendaLaneCompaction),
                  subtitle: Text(l10n.settingsAgendaLaneCompactionDescription),
                  value: laneCompaction,
                  onChanged: controller.settings.setAgendaLaneCompaction,
                ),
              ),
            ]),
        ],
      ),
    );
  }
}
