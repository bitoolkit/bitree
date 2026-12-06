import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/formats.dart';
import '../../l10n/l10n.dart';
import '../../ui/design.dart';
import '../controller.dart';
import '../model.dart';
import 'course_colors.dart';
import 'course_detail.dart';

class CourseTile extends StatelessWidget {
  const CourseTile({
    super.key,
    required this.course,
    required this.controller,
    required this.isToday,
    this.date,
    this.progress,
  });

  final Course course;
  final TimetableController controller;
  final bool isToday;
  final DateTime? date;

  /// Grid-relative frontier normalized to this inset card; clamp the fill to 0..1.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    final colors = courseColors(context, course);
    final effectiveFill = dark
        ? colors.fill
        : Color.lerp(colors.fill, scheme.surface, isToday ? 0.24 : 0.42)!;
    final titleInk = _tintedInk(
      colors.text,
      colors.accent,
      effectiveFill,
      dark: dark,
    );
    final secondaryInk = progress != null
        ? titleInk
        : Color.lerp(effectiveFill, titleInk, dark ? 0.80 : 0.78)!;
    final timeInk = Color.lerp(effectiveFill, titleInk, dark ? 0.66 : 0.64)!;
    final timeRange = localizedCourseTime(l10n, course);

    return Semantics(
      button: true,
      label: l10n.courseDetailsSemantics(
        course.name,
        timeRange,
        course.room,
        progress != null
            ? l10n.courseIsOngoing
            : isToday
            ? l10n.courseIsToday
            : '',
      ),
      child: ExcludeSemantics(
        child: Tooltip(
          triggerMode: TooltipTriggerMode.manual,
          message: '${course.name}\n${course.room}\n${course.teacher}',
          child: Material(
            color: colors.fill,
            shape: RoundedRectangleBorder(
              borderRadius: AppCorners.compact,
              side: isToday
                  ? BorderSide(
                      color: colors.accent.withValues(alpha: 0.42),
                      width: 1,
                    )
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => showCourse(context, controller, course, date: date),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 100;
                  final fontSize = narrow ? 10.5 : 13.5;
                  final media = MediaQuery.of(context);
                  final scale = media.textScaler.scale(1);
                  final compact = constraints.maxHeight < 40 * scale;

                  final leftPad = compact
                      ? 2.0
                      : (narrow ? 2.5 : 10.0);
                  final rightPad = compact
                      ? 2.0
                      : (narrow ? 2.5 : 10.0);
                  final verticalPadding = compact
                      ? 0.0
                      : (narrow ? 4.0 : 8.0);
                  final spacing = narrow ? 2.5 : 4.0;
                  final width = constraints.maxWidth - leftPad - rightPad;
                  final available =
                      constraints.maxHeight - verticalPadding * 2;

                  Widget content;
                  if (width <= 0 || available <= 0) {
                    content = const SizedBox.shrink();
                  } else {
                    final defaults = DefaultTextStyle.of(context);
                    final titleStyle = TextStyle(
                      fontSize: fontSize,
                      height: narrow ? 1.24 : 1.32,
                      letterSpacing: narrow ? -0.15 : -0.1,
                      fontWeight: FontWeight.w600,
                      color: titleInk,
                    );
                    final roomStyle = TextStyle(
                      fontSize: narrow ? 9.5 : fontSize - 1.5,
                      height: narrow ? 1.2 : 1.28,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: secondaryInk,
                    );

                    TextPainter measure(String text, TextStyle style, double maxWidth) =>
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
                        )..layout(maxWidth: maxWidth);

                    final showTimeFooter =
                        !narrow &&
                        !compact &&
                        timeRange.isNotEmpty &&
                        constraints.maxHeight >= 86 * scale;
                    final footerReserve = showTimeFooter ? (15.0 * scale + 6.0) : 0.0;
                    final bodyAvailable = available - footerReserve;

                    final showRoomIcon = !narrow && width >= 88;
                    final roomTextWidth = showRoomIcon ? width - 15.0 : width;

                    final title = measure(course.name, titleStyle, width);
                    final room = measure(
                      course.room,
                      roomStyle,
                      math.max(1, roomTextWidth),
                    );
                    var titleLines = title.computeLineMetrics().length;
                    var roomLines = course.room.isEmpty
                        ? 0
                        : room.computeLineMetrics().length;
                    if (title.height +
                            (roomLines > 0 ? room.height + spacing : 0) >
                        bodyAvailable) {
                      // Keep the location intact; the title uses leftover space.
                      if (roomLines > 0) {
                        roomLines = _fittingLines(
                          room,
                          math.max(1, roomTextWidth),
                          bodyAvailable,
                        );
                        final titleSpace =
                            bodyAvailable - room.height - spacing;
                        titleLines = titleSpace > 0
                            ? _fittingLines(title, width, titleSpace)
                            : 0;
                      } else {
                        titleLines = _fittingLines(title, width, bodyAvailable);
                      }
                    }
                    title.dispose();
                    room.dispose();

                    if (titleLines <= 0 && roomLines <= 0) {
                      content = const SizedBox.shrink();
                    } else {
                      final roomWidget = Text(
                        course.room,
                        textAlign: TextAlign.start,
                        softWrap: true,
                        maxLines: roomLines,
                        overflow: TextOverflow.ellipsis,
                        style: roomStyle,
                      );
                      content = Padding(
                        padding: EdgeInsets.fromLTRB(
                          leftPad,
                          verticalPadding,
                          rightPad,
                          verticalPadding,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (titleLines > 0)
                              Flexible(
                                child: Text(
                                  course.name,
                                  textAlign: TextAlign.start,
                                  softWrap: true,
                                  maxLines: titleLines,
                                  overflow: TextOverflow.ellipsis,
                                  style: titleStyle,
                                ),
                              ),
                            if (titleLines > 0 && roomLines > 0)
                              SizedBox(height: spacing),
                            if (roomLines > 0)
                              showRoomIcon
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(top: 1.5),
                                          child: Icon(
                                            Icons.place_outlined,
                                            size: 12,
                                            color: secondaryInk.withValues(
                                              alpha: 0.78,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 3),
                                        Expanded(child: roomWidget),
                                      ],
                                    )
                                  : roomWidget,
                            if (showTimeFooter) ...[
                              const Spacer(),
                              Text(
                                timeRange,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.15,
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: timeInk,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }
                  }

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // Flat crystalline surface wash in light mode (today stays slightly richer).
                      if (!dark)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ColoredBox(
                              color: scheme.surface.withValues(
                                alpha: isToday ? 0.24 : 0.42,
                              ),
                            ),
                          ),
                        ),
                      if (progress case final value?)
                        Align(
                          alignment: Alignment.topCenter,
                          child: FractionallySizedBox(
                            widthFactor: 1,
                            heightFactor: value.clamp(0.0, 1.0).toDouble(),
                            child: ColoredBox(
                              color: dark
                                  ? colors.elapsedFill
                                  : Color.lerp(
                                      colors.elapsedFill,
                                      scheme.surface,
                                      0.22,
                                    )!,
                            ),
                          ),
                        ),
                      // Subtle hairline edge on non-today cards.
                      if (!isToday)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: AppCorners.compact,
                                border: Border.all(
                                  color: colors.accent.withValues(
                                    alpha: dark ? 0.22 : 0.14,
                                  ),
                                  width: 0.75,
                                ),
                              ),
                            ),
                          ),
                        ),
                      content,
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _tintedInk(
  Color baseText,
  Color accent,
  Color background, {
  required bool dark,
}) {
  final target = dark ? 0.24 : 0.62;
  for (final factor in [target, target * 0.65, target * 0.35, 0.0]) {
    final candidate = Color.lerp(baseText, accent, factor)!;
    if (_contrastRatio(candidate, background) >= 5.5) return candidate;
  }
  return baseText;
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

int _fittingLines(TextPainter painter, double width, double height) {
  // Measure every wrapped line before applying a limit and an ellipsis.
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
