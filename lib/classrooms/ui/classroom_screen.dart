import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/time.dart';
import '../../l10n/formats.dart';
import '../../l10n/l10n.dart';
import '../../schedule/controller.dart';
import '../../school/controller.dart';
import '../../school/ui/school_screen.dart';
import '../../school/ui/school_verification_dialog.dart';
import '../../ui/app_menu_anchor.dart';
import '../../ui/app_menu_trigger.dart';
import '../../ui/app_page.dart';
import '../../ui/app_pickers.dart';
import '../../ui/campus_time_builder.dart';
import '../../ui/design.dart';
import '../../ui/section_label.dart';
import '../../ui/sheet_layout.dart';
import '../../wencui/place.dart';
import '../../wencui/ui/wencui_map_screen.dart';
import '../controller.dart';
import '../model.dart';
import '../repository.dart';
import 'classroom_time_field.dart';

part 'classroom_screen_components.dart';

enum _DateChoice { today, tomorrow, other }

class ClassroomScreen extends StatefulWidget {
  const ClassroomScreen({
    super.key,
    required this.repository,
    required this.school,
    required this.timetable,
  });

  final ClassroomRepository repository;
  final SchoolController school;
  final TimetableController timetable;

  @override
  State<ClassroomScreen> createState() => _ClassroomScreenState();
}

class _ClassroomScreenState extends State<ClassroomScreen> {
  late final _queryState = ClassroomController(
    repository: widget.repository,
    school: widget.school,
    verify: (request) => verifySchoolLogin(context, request),
    signIn: () async =>
        mounted && await openSchoolLogin(context, widget.school) == true,
    date: campusNow(),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_queryState.load());
    });
  }

  @override
  void dispose() {
    _queryState.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showAppDatePicker(
      context: context,
      initialDate: _queryState.date,
      firstDate: DateTime(_queryState.date.year - 1),
      lastDate: DateTime(_queryState.date.year + 1, 12, 31),
    );
    if (date != null && mounted) _queryState.selectDate(date);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _queryState,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) => CampusTimeBuilder(
    active: true,
    builder: (context, now) => AppRoutePage(
      title: context.l10n.emptyClassroomQuery,
      maxWidth: 960,
      actions: [
        IconButton(
          tooltip: context.l10n.refresh,
          onPressed: () => _queryState.load(refresh: true),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: _buildQuery(now),
            ),
          ),
          ..._buildResults(now),
        ],
      ),
    ),
  );

  Widget _buildQuery(DateTime now) {
    final directory = _queryState.directory;
    if (directory == null) {
      return _queryState.busy
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          : OutlinedButton.icon(
              onPressed: () => _queryState.load(refresh: true),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.l10n.loadBuildings),
            );
    }
    if (directory.campuses.isEmpty) {
      return _QueryState(
        message: context.l10n.noQueryableCampuses,
        action: context.l10n.reloadAction,
        onPressed: () => _queryState.load(refresh: true),
      );
    }

    final today = calendarDate(now);
    final tomorrow = today.add(const Duration(days: 1));
    final dateChoice = _queryState.date == today
        ? _DateChoice.today
        : _queryState.date == tomorrow
        ? _DateChoice.tomorrow
        : _DateChoice.other;
    final l10n = context.l10n;
    final campusName = directory.campuses
        .firstWhere(
          (c) => c.code == _queryState.campusCode,
          orElse: () => directory.campuses.first,
        )
        .name;
    final dateLabel = switch (dateChoice) {
      _DateChoice.today => l10n.todayDate('${today.month}/${today.day}'),
      _DateChoice.tomorrow => l10n.tomorrowDate(
        '${tomorrow.month}/${tomorrow.day}',
      ),
      _DateChoice.other =>
        _queryState.date.year == now.year
            ? '${_queryState.date.month}/${_queryState.date.day} '
                  '${localizedShortWeekday(l10n, _queryState.date.weekday)}'
            : dateText(_queryState.date),
    };
    final buildingLabel = _queryState.buildingFilter == null
        ? l10n.allBuildings
        : _queryState.buildingFilter == wenCuiBuildingFilter
        ? l10n.wencuiBuildingAll
        : _queryState.buildings
                  .where(
                    (b) => buildingFilterKey(b) == _queryState.buildingFilter,
                  )
                  .firstOrNull
                  ?.name ??
              l10n.allBuildings;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _FilterPill(
          icon: Icons.location_on_outlined,
          label: campusName,
          semanticsLabel: l10n.campus,
          menuChildren: [
            for (final campus in directory.campuses)
              AppMenuItemButton(
                selected: campus.code == _queryState.campusCode,
                onPressed: () => _queryState.selectCampus(campus.code),
                child: Text(campus.name),
              ),
          ],
        ),
        _FilterPill(
          icon: Icons.calendar_today_outlined,
          label: dateLabel,
          semanticsLabel: l10n.date,
          active: dateChoice != _DateChoice.today,
          menuChildren: [
            AppMenuItemButton(
              selected: dateChoice == _DateChoice.today,
              onPressed: () => _queryState.selectDate(today),
              child: Text(l10n.todayDate('${today.month}/${today.day}')),
            ),
            AppMenuItemButton(
              selected: dateChoice == _DateChoice.tomorrow,
              onPressed: () => _queryState.selectDate(tomorrow),
              child: Text(
                l10n.tomorrowDate('${tomorrow.month}/${tomorrow.day}'),
              ),
            ),
            AppMenuItemButton(
              selected: dateChoice == _DateChoice.other,
              onPressed: () => unawaited(_pickDate()),
              child: Text(l10n.otherDate),
            ),
          ],
        ),
        _FilterPill(
          icon: Icons.apartment_outlined,
          label: buildingLabel,
          semanticsLabel: l10n.building,
          active: _queryState.buildingFilter != null,
          menuChildren: [
            AppMenuItemButton(
              selected: _queryState.buildingFilter == null,
              onPressed: () => _queryState.selectBuilding(null),
              child: Text(l10n.allBuildings),
            ),
            if (_queryState.buildings.any((building) => building.isWenCui))
              AppMenuItemButton(
                selected: _queryState.buildingFilter == wenCuiBuildingFilter,
                onPressed: () =>
                    _queryState.selectBuilding(wenCuiBuildingFilter),
                child: Text(l10n.wencuiBuildingAll),
              ),
            for (final building in _queryState.buildings)
              AppMenuItemButton(
                selected:
                    _queryState.buildingFilter == buildingFilterKey(building),
                onPressed: () =>
                    _queryState.selectBuilding(buildingFilterKey(building)),
                child: Text(building.name),
              ),
          ],
        ),
        ClassroomTimeField(
          value: _queryState.period,
          date: _queryState.date,
          now: now,
          onChanged: (value) => _queryState.selectPeriod(value),
        ),
      ],
    );
  }

  List<Widget> _buildResults(DateTime now) {
    if (_queryState.directory == null ||
        _queryState.directory!.campuses.isEmpty) {
      return const [];
    }
    final period = _queryState.period;
    final groups = _queryState.results;
    final count = groups.fold(0, (total, group) => total + group.rooms.length);
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final current = _queryState.date == calendarDate(now)
        ? currentClassroomSection(now)
        : null;

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      period == null
                          ? l10n.classroomFreeTime
                          : l10n.roomsMatchingPeriod,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _queryState.busy
                          ? l10n.querying
                          : !_queryState.hasResult
                          ? ''
                          : l10n.roomCount(count),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              if (period != null) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.freeThroughoutPeriod(period.localizedTime(l10n)),
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (_queryState.busy) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(minHeight: appProgressHeight),
              ],
              if (!_queryState.busy && !_queryState.hasResult)
                _QueryState(
                  message: widget.school.username == null
                      ? l10n.loginToQuery
                      : l10n.queryIncomplete,
                  action: l10n.queryAgain,
                  onPressed: _queryState.query,
                )
              else if (!_queryState.busy && groups.isEmpty)
                _QueryState(
                  message: _queryState.buildings.isEmpty
                      ? l10n.noBuildingInfo
                      : period != null
                      ? l10n.noFreeClassrooms
                      : l10n.noFreePeriods,
                  action: _queryState.buildings.isEmpty
                      ? l10n.reloadBuildings
                      : period != null
                      ? l10n.viewAnyPeriod
                      : _queryState.buildingFilter != null
                      ? l10n.viewAllBuildings
                      : l10n.changeDate,
                  onPressed: () {
                    if (_queryState.buildings.isEmpty) {
                      unawaited(_queryState.load(refresh: true));
                    } else if (period != null) {
                      _queryState.selectPeriod(null);
                    } else if (_queryState.buildingFilter != null) {
                      _queryState.selectBuilding(null);
                    } else {
                      unawaited(_pickDate());
                    }
                  },
                ),
            ],
          ),
        ),
      ),
      for (final group in groups) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AppSectionHeader(group.building.name),
          ),
        ),
        SliverList.separated(
          itemCount: group.rooms.length,
          separatorBuilder: (_, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Divider(
              height: 1,
              thickness: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          itemBuilder: (context, index) {
            final room = group.rooms[index];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4,
                ),
                title: Text(
                  room.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final free in room.freePeriods)
                        Builder(
                          builder: (context) {
                            final highlighted = period != null
                                ? free.includes(period)
                                : current != null && free.contains(current);
                            final text = Text(
                              free.localizedTime(l10n),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 12.5,
                                fontWeight: highlighted
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: highlighted
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            );
                            if (!highlighted) return text;
                            return DecoratedBox(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer
                                    .withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                child: text,
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                onTap: () => _showRoom(
                  context,
                  widget.timetable,
                  group.building,
                  room,
                  _queryState.date,
                ),
              ),
            );
          },
        ),
      ],
      if (groups.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Text(
              context.l10n.freeMeansNoClass,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ),
    ];
  }
}
