import 'package:flutter/material.dart';

import '../../agenda/ui/agenda_reminder.dart';
import '../../app/controller.dart';
import '../../app/ui/add_menu.dart';
import '../../l10n/formats.dart';
import '../../l10n/l10n.dart';
import '../../sync/ui/sync.dart';
import '../../sync/ui/sync_button.dart';
import '../../ui/app_dialog.dart';
import '../../ui/app_page.dart';
import '../../ui/design.dart';
import '../model.dart';
import 'course_detail.dart';
import 'course_editor.dart';
import 'schedule_menu.dart';
import 'week_pager.dart';
import 'week_selector.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.now,
    this.active = true,
  });

  final AppController controller;
  final DateTime now;
  final bool active;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller.timetable, controller.agenda]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final schedule = controller.timetable.schedule;
    final currentSemester = semesterAt(controller.timetable.schedules, now);
    final currentWeek = currentSemester?.term == schedule?.term
        ? currentSemester?.weekAt(now)
        : null;
    final selectedDate =
        schedule != null && schedule.weekAt(now) != controller.timetable.week
        ? schedule
              .mondayAt(controller.timetable.week)
              .add(const Duration(hours: 9))
        : now;
    final showFloatingReminder = MediaQuery.sizeOf(context).width < 900;

    final monday = schedule?.mondayAt(controller.timetable.week);
    final sunday = monday?.add(const Duration(days: 6));
    final dateRangeText = monday == null || sunday == null
        ? ''
        : '${localizedMonthDay(l10n, monday.month, monday.day)}–'
              '${sunday.month == monday.month ? '${sunday.day}日' : localizedMonthDay(l10n, sunday.month, sunday.day)}';

    final weeks = controller.timetable.weeks;
    final weekIdx = weeks.indexOf(controller.timetable.week);
    final canPrev = weekIdx > 0;
    final canNext = weekIdx >= 0 && weekIdx < weeks.length - 1;

    return AppPage(
      maxWidth: double.infinity,
      title: schedule == null
          ? Text(l10n.homeTitle)
          : LayoutBuilder(
              builder: (context, constraints) {
                final selector = WeekSelector(controller: controller.timetable);
                final scale = MediaQuery.textScalerOf(context).scale(1);
                final showRange = constraints.maxWidth >= 290 * scale;
                final showStepper = constraints.maxWidth >= 430 * scale;
                final compact = constraints.maxWidth < 200 * scale;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: selector),
                    if (showRange && dateRangeText.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        dateRangeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (showStepper) ...[
                      const SizedBox(width: 14),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: AppCorners.control,
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(
                              alpha: 0.75,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _StepperIcon(
                              icon: Icons.chevron_left_rounded,
                              onPressed: canPrev
                                  ? () => controller.timetable.selectWeek(
                                      weeks[weekIdx - 1],
                                    )
                                  : null,
                            ),
                            if (currentWeek != null)
                              Tooltip(
                                message:
                                    controller.timetable.week == currentWeek
                                    ? ''
                                    : l10n.backToThisWeek,
                                child: InkWell(
                                  key: controller.timetable.week == currentWeek
                                      ? null
                                      : const ValueKey('return-to-this-week'),
                                  borderRadius: BorderRadius.circular(6),
                                  onTap:
                                      controller.timetable.week == currentWeek
                                      ? null
                                      : () => controller.timetable.selectWeek(
                                          currentWeek,
                                        ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    child: Text(
                                      l10n.today,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            controller.timetable.week ==
                                                currentWeek
                                            ? scheme.onSurfaceVariant
                                                  .withValues(alpha: 0.55)
                                            : scheme.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            _StepperIcon(
                              icon: Icons.chevron_right_rounded,
                              onPressed: canNext
                                  ? () => controller.timetable.selectWeek(
                                      weeks[weekIdx + 1],
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ] else if (currentWeek != null &&
                        controller.timetable.week != currentWeek) ...[
                      if (compact)
                        IconButton(
                          tooltip: l10n.backToThisWeek,
                          onPressed: () =>
                              controller.timetable.selectWeek(currentWeek),
                          icon: const Icon(Icons.today_outlined, size: 20),
                        )
                      else
                        TextButton(
                          onPressed: () =>
                              controller.timetable.selectWeek(currentWeek),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: Text(l10n.backToThisWeek),
                        ),
                    ],
                  ],
                );
              },
            ),
      actions: [
        AddButton(
          timetable: controller.timetable,
          agenda: controller.agenda,
          date: selectedDate,
        ),
        SyncButton(controller: controller),
        ScheduleMenu(controller: controller.timetable, app: controller),
      ],
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: schedule == null
                    ? Center(
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          alignment: WrapAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: controller.timetable.busy
                                  ? null
                                  : () => startSync(context, controller),
                              icon: const Icon(Icons.input_rounded, size: 20),
                              label: Text(l10n.syncAll),
                            ),
                            OutlinedButton.icon(
                              onPressed: controller.timetable.busy
                                  ? null
                                  : () => editCourse(
                                      context,
                                      controller.timetable,
                                    ),
                              icon: const Icon(Icons.add_rounded, size: 20),
                              label: Text(l10n.addCourse),
                            ),
                          ],
                        ),
                      )
                    : WeekPager(
                        key: ValueKey((
                          schedule.term,
                          schedule.firstMonday,
                          controller.timetable.weeks.first,
                          controller.timetable.weeks.last,
                        )),
                        timetable: controller.timetable,
                        agenda: controller.agenda,
                        heightMode: controller.settings.timetableHeightMode,
                        active: active,
                      ),
              ),
              if (schedule != null &&
                  schedule.courses.any((course) => !course.isScheduled))
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _unscheduled(context),
                    child: Text(l10n.timedCourses),
                  ),
                ),
            ],
          ),
          if (!controller.timetable.ready)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 3),
            ),
          if (showFloatingReminder)
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: AgendaReminder(
                    controller: controller.agenda,
                    entries: controller.agenda.ready
                        ? controller.agenda.pendingOn(now, now: now)
                        : const [],
                    now: now,
                    active: active,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _unscheduled(BuildContext context) => showAppDialog<void>(
    context: context,
    builder: (dialogContext) => AppDialog(
      title: Text(context.l10n.timedCourses),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final course in controller.timetable.schedule!.courses.where(
            (course) => !course.isScheduled,
          ))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(course.name),
              onTap: () {
                Navigator.pop(dialogContext);
                showCourse(context, controller.timetable, course);
              },
            ),
        ],
      ),
    ),
  );
}

class _StepperIcon extends StatelessWidget {
  const _StepperIcon({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Icon(
          icon,
          size: 18,
          color: onPressed == null
              ? scheme.onSurfaceVariant.withValues(alpha: 0.35)
              : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
