import 'package:flutter/material.dart';

import '../../l10n/formats.dart';
import '../../l10n/l10n.dart';
import '../../schedule/controller.dart';
import '../../schedule/ui/conflicting_courses.dart';
import '../../schedule/ui/course_tile.dart';
import '../../ui/course_palette.dart';
import '../../ui/design.dart';
import '../calendar.dart';
import '../controller.dart';
import '../model.dart';
import 'agenda_color_palette.dart';
import 'calendar_list.dart';

class CalendarBlockTile extends StatelessWidget {
  const CalendarBlockTile({
    super.key,
    required this.items,
    required this.timetable,
    required this.agenda,
    required this.isToday,
    this.courseProgress,
  });

  final List<CalendarItem> items;
  final TimetableController timetable;
  final AgendaController agenda;
  final bool isToday;
  final double? courseProgress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (items.every((item) => item.course != null)) {
      return items.length == 1
          ? CourseTile(
              course: items.single.course!,
              controller: timetable,
              isToday: isToday,
              date: items.single.startsAt,
              progress: courseProgress,
            )
          : ConflictingCourses(
              courses: items.map((item) => item.course!).toList(),
              controller: timetable,
              isToday: isToday,
              date: items.first.startsAt,
            );
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final exam = items.any((item) => item.entry?.kind == AgendaKind.exam);
    final customColors = items.length == 1 && items.single.entry?.color != null
        ? agendaColorValues(theme.colorScheme, items.single.entry!.color!)
        : null;
    final palette = agendaPaletteColors(theme);
    // The outline carries contrast for subtle fills in both palette modes.
    final background = exam
        ? scheme.errorContainer
        : customColors != null
        ? customColors.fill
        : palette == null
        ? scheme.primaryContainer
        : Color(palette.fill);
    final foreground = exam
        ? scheme.onErrorContainer
        : customColors != null
        ? customColors.text
        : palette == null
        ? scheme.onPrimaryContainer
        : Color(palette.text);
    final outline = exam
        ? scheme.error
        : customColors != null
        ? customColors.accent
        : palette == null
        ? scheme.primary
        : Color(palette.accent);
    final summary = items
        .map(
          (item) =>
              '${item.entry?.kind.localizedLabel(l10n) ?? l10n.course} '
              '${localizedCalendarItemTitle(l10n, item)}\n'
              '${item.entry == null ? localizedCourseTime(l10n, item.course!) : localizedAgendaTime(l10n, item.entry!)}',
        )
        .join('\n');
    return Semantics(
      button: true,
      label: summary,
      child: Tooltip(
        triggerMode: TooltipTriggerMode.manual,
        message: summary,
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: AppCorners.compact,
            side: BorderSide(color: outline.withValues(alpha: 0.42), width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => items.length == 1
                ? openCalendarItem(context, timetable, agenda, items.single)
                : showCalendarItems(
                    context,
                    timetable,
                    agenda,
                    l10n.agendaChooseItems,
                    items,
                  ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final media = MediaQuery.of(context);
                final scale = media.textScaler.scale(1);
                if (constraints.maxHeight < 40 * scale ||
                    constraints.maxWidth < 20) {
                  if (constraints.maxHeight < 15 * scale ||
                      constraints.maxWidth < 4) {
                    return const SizedBox.expand();
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Center(
                      child: Text(
                        items
                            .map(
                              (item) => localizedCalendarItemTitle(l10n, item),
                            )
                            .join(' / '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          height: 1.2,
                          color: foreground,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                }

                final narrow = constraints.maxWidth < 100;
                final horizontalPadding = narrow ? 2.5 : 10.0;
                final verticalPadding = narrow ? 4.0 : 7.0;
                final spacing = narrow ? 2.5 : 4.0;
                final contentWidth =
                    constraints.maxWidth - horizontalPadding * 2;
                final contentHeight =
                    constraints.maxHeight - verticalPadding * 2;
                if (contentWidth <= 0 || contentHeight <= 0) {
                  return const SizedBox.shrink();
                }

                final fontSize = narrow ? 10.5 : 13.5;
                final locationFontSize = narrow ? 9.5 : 12.0;
                final showBadge =
                    constraints.maxHeight >= 48 * scale &&
                    (exam || items.length > 1);
                final locationText = items.length == 1
                    ? items.single.location.trim()
                    : '';
                final footerTime =
                    !narrow &&
                        constraints.maxHeight >= 80 * scale &&
                        items.length == 1 &&
                        items.single.entry != null
                    ? localizedAgendaTime(l10n, items.single.entry!)
                    : '';
                final badgeHeight = showBadge ? (15.0 * scale + 4.0) : 0.0;
                final footerHeight = footerTime.isNotEmpty
                    ? (15.0 * scale + 6.0)
                    : 0.0;
                final bodyAvailable =
                    contentHeight - badgeHeight - footerHeight;

                final titleText = items
                    .map((item) => localizedCalendarItemTitle(l10n, item))
                    .join('\n');
                final titleStyle = TextStyle(
                  fontSize: fontSize,
                  height: narrow ? 1.24 : 1.32,
                  letterSpacing: narrow ? -0.15 : -0.1,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                );
                final locationStyle = TextStyle(
                  fontSize: locationFontSize,
                  height: narrow ? 1.2 : 1.26,
                  color: foreground.withValues(alpha: 0.78),
                );

                final defaults = DefaultTextStyle.of(context);
                TextPainter measure(String text, TextStyle style) =>
                    TextPainter(
                      text: TextSpan(
                        text: text,
                        style: defaults.style
                            .merge(style)
                            .copyWith(
                              fontWeight: media.boldText
                                  ? FontWeight.bold
                                  : null,
                              height: media.lineHeightScaleFactorOverride,
                              letterSpacing: media.letterSpacingOverride,
                              wordSpacing: media.wordSpacingOverride,
                            ),
                      ),
                      textDirection: Directionality.of(context),
                      textScaler: media.textScaler,
                      locale: Localizations.maybeLocaleOf(context),
                      textHeightBehavior:
                          defaults.textHeightBehavior ??
                          DefaultTextHeightBehavior.maybeOf(context),
                      textWidthBasis: defaults.textWidthBasis,
                    )..layout(maxWidth: contentWidth);

                final titlePainter = measure(titleText, titleStyle);
                final locationPainter = locationText.isEmpty
                    ? null
                    : measure(locationText, locationStyle);

                var titleLines = titlePainter.computeLineMetrics().length;
                var locationLines = locationPainter == null
                    ? 0
                    : locationPainter.computeLineMetrics().length;

                if (bodyAvailable <= 0) {
                  titleLines = 0;
                  locationLines = 0;
                } else if (titlePainter.height +
                        (locationLines > 0
                            ? locationPainter!.height + spacing
                            : 0) >
                    bodyAvailable) {
                  if (locationPainter != null) {
                    final leftoverAfterTitle =
                        bodyAvailable - titlePainter.height - spacing;
                    if (leftoverAfterTitle > 0) {
                      locationLines = _fittingLines(
                        locationPainter,
                        contentWidth,
                        leftoverAfterTitle,
                      );
                    } else {
                      locationLines = 0;
                      titleLines = _fittingLines(
                        titlePainter,
                        contentWidth,
                        bodyAvailable,
                      );
                    }
                  } else {
                    titleLines = _fittingLines(
                      titlePainter,
                      contentWidth,
                      bodyAvailable,
                    );
                  }
                }
                titlePainter.dispose();
                locationPainter?.dispose();

                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: verticalPadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showBadge) ...[
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: outline.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: narrow ? 4 : 5,
                              vertical: 1.5,
                            ),
                            child: Text(
                              items.length == 1
                                  ? l10n.exam
                                  : l10n.agendaItemCount(items.length),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                height: 1.15,
                                fontWeight: FontWeight.w600,
                                color: foreground,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      if (titleLines > 0)
                        Flexible(
                          child: Text(
                            titleText,
                            textAlign: TextAlign.start,
                            softWrap: true,
                            maxLines: titleLines,
                            overflow: TextOverflow.ellipsis,
                            style: titleStyle,
                          ),
                        ),
                      if (titleLines > 0 && locationLines > 0)
                        SizedBox(height: spacing),
                      if (locationLines > 0)
                        Text(
                          locationText,
                          textAlign: TextAlign.start,
                          softWrap: true,
                          maxLines: locationLines,
                          overflow: TextOverflow.ellipsis,
                          style: locationStyle,
                        ),
                      if (footerTime.isNotEmpty) ...[
                        const Spacer(),
                        Text(
                          footerTime,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.15,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: foreground.withValues(alpha: 0.68),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

int _fittingLines(TextPainter painter, double width, double height) {
  painter.maxLines = null;
  painter.ellipsis = null;
  painter.layout(maxWidth: width);
  var upper = painter.computeLineMetrics().length;
  if (painter.height <= height) return upper;

  var lower = 0;
  painter.ellipsis = '…';
  while (lower < upper) {
    final middle = (lower + upper + 1) ~/ 2;
    painter.maxLines = middle;
    painter.layout(maxWidth: width);
    if (painter.height <= height) {
      lower = middle;
    } else {
      upper = middle - 1;
    }
  }
  painter.maxLines = lower > 0 ? lower : 1;
  painter.layout(maxWidth: width);
  return lower;
}
