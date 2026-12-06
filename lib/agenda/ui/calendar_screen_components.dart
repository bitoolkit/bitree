part of 'calendar_screen.dart';

class _StatusTabPill extends StatelessWidget {
  const _StatusTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Material(
      color: selected
          ? (dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLowest)
          : Colors.transparent,
      elevation: selected && !dark ? 0.5 : 0,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Material(
      color: selected
          ? scheme.primaryContainer
          : (dark ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: selected
              ? scheme.primary.withValues(alpha: 0.35)
              : scheme.outlineVariant.withValues(alpha: 0.72),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _AgendaOverflowMenu extends StatelessWidget {
  const _AgendaOverflowMenu({
    required this.terms,
    required this.currentTerm,
    required this.selectedTerm,
    required this.onTermChanged,
    required this.deletedDeadlineCount,
    required this.deletedDeadlinesEnabled,
    required this.customSyncEnabled,
    required this.onCustomSync,
    required this.onOpenDeletedDeadlines,
    this.buttonStyle,
  });

  final List<String> terms;
  final String? currentTerm;
  final String? selectedTerm;
  final ValueChanged<String?> onTermChanged;
  final int deletedDeadlineCount;
  final bool deletedDeadlinesEnabled;
  final bool customSyncEnabled;
  final VoidCallback onCustomSync;
  final VoidCallback onOpenDeletedDeadlines;
  final ButtonStyle? buttonStyle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final orderedTerms = orderedSemesterTerms(terms, currentTerm: currentTerm);
    final values = <String?>[...orderedTerms, null];

    return AppMenuAnchor(
      menuChildren: [
        AppMenuItemButton(
          leadingIcon: const Icon(Icons.tune_rounded),
          onPressed: customSyncEnabled ? onCustomSync : null,
          child: Text(l10n.customSync),
        ),
        if (deletedDeadlineCount > 0)
          AppMenuItemButton(
            leadingIcon: const Icon(Icons.restore_from_trash_outlined),
            trailingIcon: Text('$deletedDeadlineCount'),
            onPressed: deletedDeadlinesEnabled ? onOpenDeletedDeadlines : null,
            child: Text(l10n.deletedDeadlinesRecycleBin),
          ),
        const Divider(height: 9),
        for (final term in values)
          AppMenuItemButton(
            selected: selectedTerm == term,
            onPressed: () => onTermChanged(term),
            child: Text(
              term == null ? l10n.allSemesters : localizedTerm(l10n, term),
            ),
          ),
      ],
      builder: (context, menu, isOpen) => IconButton(
        style: buttonStyle,
        tooltip: l10n.more,
        onPressed: () => isOpen ? menu.close() : menu.open(),
        icon: const Icon(Icons.more_horiz_rounded),
      ),
    );
  }
}

class _AgendaStatusList extends StatelessWidget {
  const _AgendaStatusList({
    super.key,
    required this.controller,
    required this.entries,
    required this.completed,
    required this.now,
  });

  final AgendaController controller;
  final List<AgendaEntry> entries;
  final bool completed;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final visible =
        entries.where((entry) => entry.isFinished(now) == completed).toList()
          ..sort((a, b) {
            final time = a.scheduledAt.compareTo(b.scheduledAt);
            final order = time == 0 ? a.id.compareTo(b.id) : time;
            return completed ? -order : order;
          });
    final days = <DateTime, List<AgendaEntry>>{};
    final overdueDays = <DateTime, List<AgendaEntry>>{};
    for (final entry in visible) {
      final group = entry.overdue(now) ? overdueDays : days;
      group.putIfAbsent(calendarDate(entry.scheduledAt), () => []).add(entry);
    }

    List<Widget> dayRows(Map<DateTime, List<AgendaEntry>> groups) => [
      for (final day in groups.entries) ...[
        _AgendaDateHeading(
          key: ValueKey(('day', day.key)),
          date: day.key,
          now: now,
        ),
        Padding(
          key: ValueKey(('day-card', day.key)),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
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
                for (var i = 0; i < day.value.length; i++)
                  AgendaListTile(
                    key: ValueKey(day.value[i].id),
                    controller: controller,
                    entry: day.value[i],
                    now: now,
                    showDivider: i < day.value.length - 1,
                  ),
              ],
            ),
          ),
        ),
      ],
    ];

    final overdueCount = overdueDays.values.fold(
      0,
      (count, entries) => count + entries.length,
    );

    return PullToRevealList(
      hiddenLabel: l10n.agendaOverdueHiddenLabel(overdueCount),
      hiddenChildren: dayRows(overdueDays),
      children: [
        if (days.isEmpty && controller.ready)
          Padding(
            key: const ValueKey('empty-state'),
            padding: const EdgeInsets.symmetric(vertical: 64),
            child: Center(
              child: Text(
                completed
                    ? l10n.agendaNoCompleted
                    : overdueCount > 0
                    ? l10n.agendaNoUpcoming
                    : l10n.agendaNoPending,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        ...dayRows(days),
        const SizedBox(key: ValueKey('bottom-spacer'), height: 24),
      ],
    );
  }
}

class _AgendaKindFilter extends StatelessWidget {
  const _AgendaKindFilter({required this.value, required this.onChanged});

  final AgendaKind? value;
  final ValueChanged<AgendaKind?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;

    return AppMenuAnchor(
      menuChildren: [
        for (final kind in [
          null,
          AgendaKind.deadline,
          AgendaKind.event,
          AgendaKind.exam,
        ])
          AppMenuItemButton(
            selected: value == kind,
            onPressed: () => onChanged(kind),
            child: Text(kind?.localizedLabel(l10n) ?? l10n.all),
          ),
      ],
      builder: (context, menu, isOpen) => AppMenuTrigger(
        label: value?.localizedLabel(l10n) ?? l10n.all,
        semanticsLabel: l10n.agendaType,
        isOpen: isOpen,
        foregroundColor: value == null
            ? scheme.onSurfaceVariant
            : scheme.primary,
        onPressed: () => isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

class _AgendaDateHeading extends StatelessWidget {
  const _AgendaDateHeading({super.key, required this.date, required this.now});

  final DateTime date;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final days = date.difference(calendarDate(now)).inDays;
    final label = switch (days) {
      0 => l10n.today,
      1 => l10n.tomorrow,
      -1 => l10n.yesterday,
      _ => localizedWeekday(l10n, date.weekday),
    };
    final dateLabel = date.year == now.year
        ? localizedMonthDay(l10n, date.month, date.day)
        : localizedYearMonthDay(l10n, date.year, date.month, date.day);

    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 20,
                height: 1.1,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: days == 0 ? scheme.primary : scheme.onSurface,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: days == 0 ? scheme.primary : scheme.onSurface,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              dateLabel,
              style: TextStyle(
                fontSize: 12,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
