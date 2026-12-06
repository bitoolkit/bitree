part of 'timetable_grid.dart';

class _TimetableBackground extends CustomPainter {
  const _TimetableBackground({
    required this.rowHeight,
    required this.brightness,
    required this.stripeColor,
    required this.dividerColor,
    required this.todayColumn,
    required this.todayBackground,
  });

  final double rowHeight;
  final Brightness brightness;
  final Color stripeColor;
  final Color dividerColor;
  final int? todayColumn;
  final Color todayBackground;

  @override
  void paint(Canvas canvas, Size size) {
    final columnWidth = size.width / 7;
    final paint = Paint();

    final dark = brightness == Brightness.dark;

    // Gentle alternating horizontal bands anchor each period row across all 7 days.
    paint.color = stripeColor.withValues(alpha: dark ? 0.032 : 0.028);
    for (var section = 1; section < sectionTimes.length; section += 2) {
      canvas.drawRect(
        Rect.fromLTWH(0, section * rowHeight, size.width, rowHeight),
        paint,
      );
    }

    if (todayColumn != null) {
      final column = Rect.fromLTWH(
        todayColumn! * columnWidth,
        0,
        columnWidth,
        size.height,
      );
      canvas.drawRect(column, paint..color = todayBackground);
    }

    // Low-contrast horizontal guides (no vertical cage) keep period alignment clear.
    final rowLine = Paint()
      ..color = dividerColor.withValues(alpha: dark ? 0.28 : 0.38)
      ..strokeWidth = 0.75;
    final breakLine = Paint()
      ..color = dividerColor.withValues(alpha: dark ? 0.52 : 0.62)
      ..strokeWidth = 1;
    for (var section = 1; section < sectionTimes.length; section++) {
      final y = section * rowHeight;
      final isMajorBreak = section == 5 || section == 10;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        isMajorBreak ? breakLine : rowLine,
      );
    }
  }

  @override
  bool shouldRepaint(_TimetableBackground oldDelegate) =>
      rowHeight != oldDelegate.rowHeight ||
      brightness != oldDelegate.brightness ||
      stripeColor != oldDelegate.stripeColor ||
      dividerColor != oldDelegate.dividerColor ||
      todayColumn != oldDelegate.todayColumn ||
      todayBackground != oldDelegate.todayBackground;
}

class _PeriodLabel extends StatelessWidget {
  const _PeriodLabel({required this.section});

  final int section;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final time = sectionTimes[section - 1];
    return Semantics(
      label: l10n.sectionSemantics(section, time.$1, time.$2),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            if (constraints.maxHeight < 44 * scale) {
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$section\n${time.$1}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$section',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${time.$1}\n${time.$2}',
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
