import 'package:flutter/material.dart';

import '../../app/controller.dart';
import '../../core/time.dart';
import '../../l10n/formats.dart';
import '../../l10n/l10n.dart';
import '../../schedule/model.dart';
import '../../sync/ui/sync.dart';
import '../../sync/ui/sync_button.dart';
import '../../ui/app_menu_anchor.dart';
import '../../ui/app_menu_trigger.dart';
import '../../ui/app_page.dart';
import '../../ui/design.dart';
import '../../ui/pull_to_reveal_list.dart';
import '../../ui/semester_dropdown.dart';
import '../controller.dart';
import '../model.dart';
import '../period.dart';
import '../view_mode.dart';
import 'agenda_editor.dart';
import 'agenda_list_tile.dart';
import 'agenda_timeline.dart';
import 'deleted_deadlines.dart';

part 'calendar_screen_components.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.controller,
    required this.now,
    this.active = true,
  });

  final AppController controller;
  final DateTime now;
  final bool active;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  AgendaKind? _kind;
  int _status = 0;
  String? _term;
  bool _termInitialized = false;

  void _setStatus(int index) {
    if (_status != index) setState(() => _status = index);
  }

  void _setTerm(String? term) {
    if (_termInitialized && _term == term) return;
    setState(() {
      _termInitialized = true;
      _term = term;
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.controller.agenda,
      widget.controller.school,
      widget.controller.timetable,
      widget.controller.settings.agendaViewMode,
    ]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final controller = widget.controller;
    final now = widget.now;
    final schedules = controller.timetable.schedules.toList();
    final allEntries = controller.agenda.entries;
    final terms = <String>{
      for (final schedule in schedules) schedule.term,
      for (final entry in allEntries)
        if (entry.term?.trim() case final term? when term.isNotEmpty) term,
    }.toList();
    final currentTerm = semesterAt(schedules, now)?.term;
    final orderedTerms = orderedSemesterTerms(terms, currentTerm: currentTerm);
    final defaultTerm =
        currentTerm ??
        controller.timetable.schedule?.term ??
        orderedTerms.firstOrNull;
    final selectedTerm = !_termInitialized
        ? defaultTerm
        : _term == null || terms.contains(_term)
        ? _term
        : null;
    final entries = filterAgendaByTerm(
      allEntries,
      selectedTerm,
      schedules,
    ).where((entry) => _kind == null || entry.kind == _kind).toList();
    final doneCount = entries.where((entry) => entry.isFinished(now)).length;
    final pendingCount = entries.length - doneCount;
    final deletedDeadlineCount = controller.agenda.deletedDeadlines.length;
    final timeline =
        controller.settings.agendaViewMode.value == AgendaViewMode.timeline;

    Widget loadStatus() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!controller.agenda.ready && controller.agenda.busy)
          const LinearProgressIndicator(minHeight: 3),
        if (!controller.agenda.ready && !controller.agenda.busy)
          TextButton.icon(
            onPressed: controller.agenda.load,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(l10n.agendaReload),
          ),
      ],
    );

    Widget listHeader() => LayoutBuilder(
      builder: (context, constraints) {
        final showKindPills = constraints.maxWidth >= 560;
        final statusToggle = DecoratedBox(
          decoration: BoxDecoration(
            color: dark ? scheme.surfaceContainerLow : scheme.surfaceContainer,
            borderRadius: AppCorners.control,
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _StatusTabPill(
                  label: l10n.agendaPendingTab(pendingCount),
                  selected: _status == 0,
                  onTap: () => _setStatus(0),
                ),
                const SizedBox(width: 2),
                _StatusTabPill(
                  label: l10n.agendaCompletedTab(doneCount),
                  selected: _status == 1,
                  onTap: () => _setStatus(1),
                ),
              ],
            ),
          ),
        );
        final kindPills = Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final kind in [
              null,
              AgendaKind.deadline,
              AgendaKind.event,
              AgendaKind.exam,
            ])
              _FilterChipPill(
                label: kind?.localizedLabel(l10n) ?? l10n.all,
                selected: _kind == kind,
                onTap: () => setState(() => _kind = kind),
              ),
          ],
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: showKindPills
                  ? Row(
                      children: [
                        statusToggle,
                        const Spacer(),
                        kindPills,
                      ],
                    )
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: statusToggle,
                      ),
                    ),
            ),
            loadStatus(),
          ],
        );
      },
    );

    final showingNonDefaultTerm =
        currentTerm != null && selectedTerm != currentTerm;

    Widget termBanner() {
      if (!showingNonDefaultTerm) return const SizedBox.shrink();
      final label = selectedTerm == null
          ? l10n.allSemesters
          : localizedTerm(l10n, selectedTerm);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Row(
          children: [
            Icon(
              Icons.filter_alt_outlined,
              size: 16,
              color: scheme.primary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _setTerm(currentTerm),
              child: Text(localizedTerm(l10n, currentTerm)),
            ),
          ],
        ),
      );
    }

    final compactActions = MediaQuery.sizeOf(context).width < 440;
    final actionStyle = compactActions
        ? IconButton.styleFrom(
            minimumSize: const Size(40, 40),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          )
        : null;
    return AppPage(
      maxWidth: double.infinity,
      backgroundColor: timeline
          ? scheme.surface
          : (dark ? scheme.surface : scheme.surfaceContainerLow),
      title: Row(
        children: [
          Text(l10n.agendaTitle),
          const SizedBox(width: 6),
          Flexible(
            child: _AgendaKindFilter(
              value: _kind,
              onChanged: (kind) => setState(() => _kind = kind),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          style: actionStyle,
          tooltip: timeline
              ? l10n.agendaSwitchToList
              : l10n.agendaSwitchToTimeline,
          onPressed: () => controller.settings.setAgendaViewMode(
            timeline ? AgendaViewMode.list : AgendaViewMode.timeline,
          ),
          icon: Icon(
            timeline ? Icons.view_list_rounded : Icons.view_timeline_outlined,
          ),
        ),
        IconButton(
          style: actionStyle,
          tooltip: l10n.add,
          onPressed: controller.agenda.ready && !controller.agenda.busy
              ? () => editAgenda(
                  context,
                  controller.agenda,
                  kind: _kind == AgendaKind.deadline
                      ? AgendaKind.deadline
                      : AgendaKind.event,
                  term: controller.timetable.schedule?.term,
                )
              : null,
          icon: const Icon(Icons.add_rounded),
        ),
        SyncButton(controller: controller),
        _AgendaOverflowMenu(
          terms: orderedTerms,
          currentTerm: currentTerm,
          selectedTerm: selectedTerm,
          onTermChanged: _setTerm,
          deletedDeadlineCount: deletedDeadlineCount,
          deletedDeadlinesEnabled:
              !controller.agenda.busy && controller.agenda.ready,
          customSyncEnabled: controller.agenda.ready && !controller.sync.busy,
          onCustomSync: () => customizeSync(context, controller),
          onOpenDeletedDeadlines: () =>
              showDeletedDeadlines(context, controller.agenda),
          buttonStyle: actionStyle,
        ),
      ],
      child: IndexedStack(
        index: timeline ? 1 : 0,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  termBanner(),
                  listHeader(),
                  Expanded(
                    child: IndexedStack(
                      index: _status,
                      children: [
                        for (var index = 0; index < 2; index++)
                          _AgendaStatusList(
                            key: ValueKey((_kind, selectedTerm, index)),
                            controller: controller.agenda,
                            entries: entries,
                            completed: index == 1,
                            now: now,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              termBanner(),
              loadStatus(),
              Expanded(
                child: AgendaTimeline(
                  controller: controller,
                  entries: entries,
                  now: now,
                  filter: (kind: _kind, term: selectedTerm),
                  active: widget.active,
                  visible: timeline,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
