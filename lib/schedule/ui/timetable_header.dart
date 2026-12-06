import 'package:flutter/material.dart';

import '../../agenda/controller.dart';
import '../../agenda/ui/calendar_list.dart';
import '../../core/time.dart';
import '../../l10n/formats.dart';
import '../../l10n/l10n.dart';

class TimetableHeader extends StatelessWidget {
  const TimetableHeader({
    super.key,
    required this.controller,
    required this.monday,
    required this.now,
    required this.gutterWidth,
    required this.todayBackground,
  });

  final AgendaController controller;
  final DateTime monday;
  final DateTime now;
  final double gutterWidth;
  final Color todayBackground;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final today = calendarDate(now);
    final dayCounts = [
      for (var day = 0; day < 7; day++)
        (
          date: monday.add(Duration(days: day)),
          count: controller
              .pendingOn(monday.add(Duration(days: day)), now: now)
              .length,
        ),
    ];

    return Row(
      children: [
        SizedBox(
          width: gutterWidth,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _monthLabel(l10n, monday),
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
        for (final day in dayCounts)
          Expanded(
            child: InkWell(
              onTap: () => showAgendaDay(context, controller, day.date),
              child: _DateHeading(
                date: day.date,
                today: today,
                todayBackground: todayBackground,
                agendaCount: day.count,
              ),
            ),
          ),
      ],
    );
  }
}

class _DateHeading extends StatelessWidget {
  const _DateHeading({
    required this.date,
    required this.today,
    required this.todayBackground,
    required this.agendaCount,
  });

  final DateTime date;
  final DateTime today;
  final Color todayBackground;
  final int agendaCount;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final current = date == today;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 96;
        final numberBadge = Badge(
          isLabelVisible: agendaCount > 0,
          alignment: AlignmentDirectional.topEnd,
          offset: wide ? const Offset(8, -2) : const Offset(4, -3),
          largeSize: 14,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          backgroundColor: current
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          textColor: current
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant,
          label: Text(
            '$agendaCount',
            style: TextStyle(
              fontSize: 9.5,
              height: 1.1,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: current
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
          ),
          child: Container(
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: current ? scheme.primary : null,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '${date.day}',
              style: TextStyle(
                fontSize: wide ? 14.5 : 15,
                height: 1.15,
                fontWeight: current ? FontWeight.w700 : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: current ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ),
        );

        final weekdayText = Text(
          wide
              ? localizedShortWeekday(l10n, date.weekday)
              : localizedNarrowWeekday(l10n, date.weekday),
          style: TextStyle(
            fontSize: wide ? 12.5 : 11,
            height: 1.2,
            fontWeight: current ? FontWeight.w600 : FontWeight.w500,
            color: current ? scheme.primary : scheme.onSurfaceVariant,
          ),
        );

        return Semantics(
          label: l10n.timetableDaySemantics(
            localizedMonthDay(l10n, date.month, date.day),
            localizedShortWeekday(l10n, date.weekday),
            current ? l10n.timetableTodaySuffix : '',
            agendaCount > 0 ? l10n.timetableAgendaSuffix(agendaCount) : '',
          ),
          child: ExcludeSemantics(
            child: Container(
              padding: EdgeInsets.symmetric(vertical: wide ? 9 : 7),
              decoration: BoxDecoration(
                color: current ? todayBackground : null,
              ),
              child: wide
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        weekdayText,
                        const SizedBox(width: 6),
                        numberBadge,
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        weekdayText,
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: numberBadge,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

String _monthLabel(AppLocalizations l10n, DateTime monday) {
  final label = l10n.monthHeader(localizedMonth(l10n, monday.month));
  for (var offset = 0; offset < 7; offset++) {
    final date = monday.add(Duration(days: offset));
    if (date.month == 10 && date.day == 24) {
      return label.replaceAll('月', '🈷️');
    }
  }
  return label;
}
