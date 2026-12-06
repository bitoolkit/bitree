part of 'classroom_screen.dart';

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.icon,
    required this.label,
    required this.semanticsLabel,
    required this.menuChildren,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final String semanticsLabel;
  final List<Widget> menuChildren;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = active ? scheme.onPrimaryContainer : scheme.onSurface;
    return AppMenuAnchor(
      menuChildren: menuChildren,
      builder: (context, menu, isOpen) => Semantics(
        button: true,
        label: '$semanticsLabel: $label',
        child: Material(
          color: active ? scheme.primaryContainer : scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: AppCorners.control,
            side: BorderSide(
              color: active
                  ? scheme.primary.withValues(alpha: 0.35)
                  : scheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => isOpen ? menu.close() : menu.open(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: active ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color: foreground,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  IconTheme(data: IconThemeData(color: foreground), child: AppMenuArrow(isOpen: isOpen)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QueryState extends StatelessWidget {
  const _QueryState({
    required this.message,
    required this.action,
    required this.onPressed,
  });

  final String message;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message),
        const SizedBox(height: 8),
        TextButton(onPressed: onPressed, child: Text(action)),
      ],
    ),
  );
}

Future<void> _showRoom(
  BuildContext context,
  TimetableController timetable,
  SchoolBuilding building,
  ClassroomOccupancy room,
  DateTime date,
) => showAppSheet<void>(
  context: context,
  builder: (sheetContext) {
    final l10n = sheetContext.l10n;
    return SheetLayout(
      header: SheetHeader(
        title: Text('${building.name} ${room.name}'),
        actions: const [SheetCloseButton()],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${dateText(date)} '
            '${localizedShortWeekday(l10n, date.weekday)}',
            style: Theme.of(sheetContext).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          for (final block in room.periods)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(block.period.localizedTime(l10n)),
              subtitle: Text(block.period.localizedSection(l10n)),
              trailing: Text(
                block.busy ? l10n.busyStatus : l10n.freeStatus,
                style: TextStyle(
                  color: block.busy
                      ? Theme.of(sheetContext).colorScheme.onSurfaceVariant
                      : Theme.of(sheetContext).colorScheme.primary,
                ),
              ),
            ),
        ],
      ),
      actions: WencuiPlace.parse('${building.name} ${room.name}') == null
          ? null
          : SheetActionBar.actions(
              children: [
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => WencuiMapScreen(
                          timetable: timetable,
                          initialRoom: '${building.name} ${room.name}',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: Text(l10n.wencuiMap),
                ),
              ],
            ),
    );
  },
);
