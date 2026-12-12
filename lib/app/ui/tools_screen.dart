import 'package:flutter/material.dart';

import '../../academics/model.dart';
import '../../academics/ui/credit_progress_screen.dart';
import '../../academics/ui/exams_screen.dart';
import '../../academics/ui/grade_simulation_screen.dart';
import '../../academics/ui/grades_screen.dart';
import '../../agenda/model.dart';
import '../../campus_card/ui/campus_card_screen.dart';
import '../../classrooms/ui/classroom_screen.dart';
import '../../core/time.dart';
import '../../l10n/l10n.dart';
import '../../ui/app_page.dart';
import '../../ui/section_label.dart';
import '../../wencui/ui/wencui_map_screen.dart';
import '../controller.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({
    super.key,
    required this.controller,
    this.onOpenCampusCard,
  });

  final AppController controller;
  final VoidCallback? onOpenCampusCard;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      controller.academics,
      controller.agenda,
      controller.campusCard,
      controller.settings,
    ]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final record = controller.academics.record;
    final stats = record.grades.isEmpty ? null : AcademicStats(record.grades);
    final gradesSummary = stats == null
        ? null
        : [
            if (stats.gpa != null) 'GPA ${stats.gpa!.toStringAsFixed(2)}',
            if (stats.averageScore != null)
              stats.averageScore!.toStringAsFixed(1),
          ].join('  ');
    final creditsSummary = record.grades.isEmpty
        ? null
        : l10n.credits(creditText(stats!.earnedCredits));
    final now = campusNow();
    final upcomingExams = controller.agenda.entries
        .where(
          (entry) =>
              entry.kind == AgendaKind.exam &&
              !entry.deleted &&
              !entry.isFinished(now),
        )
        .length;
    final examSummary = upcomingExams > 0
        ? l10n.agendaItemCount(upcomingExams)
        : null;

    final academicTools = [
      (
        title: l10n.gradesAndAcademics,
        summary: gradesSummary,
        icon: Icons.school_outlined,
        page: GradesScreen(controller: controller),
        onTap: null,
      ),
      (
        title: l10n.creditProgress,
        summary: creditsSummary,
        icon: Icons.checklist_rounded,
        page: CreditProgressScreen(controller: controller),
        onTap: null,
      ),
      (
        title: l10n.examScheduleTool,
        summary: examSummary,
        icon: Icons.event_available_outlined,
        page: ExamsScreen(controller: controller),
        onTap: null,
      ),
      (
        title: l10n.gradeSimulation,
        summary: null,
        icon: Icons.calculate_outlined,
        page: GradeSimulationScreen(controller: controller),
        onTap: null,
      ),
    ];
    final cardBalance = controller.campusCard.code?.balance;
    final campusTools = [
      (
        title: l10n.campusCardPay,
        summary: cardBalance == null
            ? null
            : l10n.campusCardBalanceAmount(cardBalance),
        icon: Icons.qr_code_2_rounded,
        page: CampusCardScreen(
          controller: controller.campusCard,
          platform: controller.campusCardPlatform,
          disclaimerAccepted: controller.settings.campusCardDisclaimerAccepted,
          onAcceptDisclaimer: controller.settings.acceptCampusCardDisclaimer,
        ),
        onTap: onOpenCampusCard,
      ),
      (
        title: l10n.emptyClassroomQuery,
        summary: null,
        icon: Icons.meeting_room_outlined,
        page: ClassroomScreen(
          repository: controller.classroomRepository,
          school: controller.school,
          timetable: controller.timetable,
        ),
        onTap: null,
      ),
      (
        title: l10n.wencuiMap,
        summary: null,
        icon: Icons.map_outlined,
        page: WencuiMapScreen(timetable: controller.timetable),
        onTap: null,
      ),
    ];

    Widget buildSection(
      String header,
      List<
        ({
          String title,
          String? summary,
          IconData icon,
          Widget page,
          VoidCallback? onTap,
        })
      >
      items,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(header),
        Material(
          color: dark
              ? scheme.surfaceContainerLow
              : scheme.surfaceContainerLowest,
          elevation: dark ? 0 : 0.4,
          shadowColor: Colors.black.withValues(alpha: 0.06),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: scheme.outlineVariant.withValues(
                alpha: dark ? 0.55 : 0.72,
              ),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 52,
                    endIndent: 16,
                    color: scheme.outlineVariant.withValues(alpha: 0.48),
                  ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  leading: Icon(
                    items[i].icon,
                    size: 21,
                    color: scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    items[i].title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (items[i].summary case final summary?
                          when summary.isNotEmpty) ...[
                        Text(
                          summary,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 19,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
                      ),
                    ],
                  ),
                  onTap:
                      items[i].onTap ??
                      () => Navigator.of(context).push<void>(
                        MaterialPageRoute(builder: (_) => items[i].page),
                      ),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return AppPage(
      title: Text(l10n.toolsTitle),
      maxWidth: 820,
      backgroundColor: dark ? scheme.surface : scheme.surfaceContainerLow,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          buildSection(l10n.academicTools, academicTools),
          const SizedBox(height: 22),
          buildSection(l10n.campusTools, campusTools),
        ],
      ),
    );
  }
}
