import 'dart:async';

import 'package:flutter/material.dart';

import '../../agenda/controller.dart';
import '../../agenda/model.dart';
import '../../agenda/ui/agenda_detail.dart';
import '../../agenda/ui/calendar_screen.dart';
import '../../agenda/ui/timeline_colors.dart';
import '../../campus_card/ui/campus_card_screen.dart';
import '../../core/diagnostics.dart';
import '../../l10n/formats.dart';
import '../../l10n/l10n.dart';
import '../../schedule/ui/home_screen.dart';
import '../../ui/app_notice.dart';
import '../../ui/app_page.dart';
import '../../ui/campus_time_builder.dart';
import '../../ui/design.dart';
import '../../updates/ui/update_check.dart' as updates;
import '../controller.dart';
import 'settings_screen.dart';
import 'tools_screen.dart';

typedef AppUpdateChecker = Future<void> Function(
  BuildContext context, {
  bool silent,
});

class AppScreen extends StatefulWidget {
  const AppScreen({
    super.key,
    required this.controller,
    this.updateChecker = updates.checkForUpdates,
  });

  final AppController controller;
  final AppUpdateChecker updateChecker;

  @override
  State<AppScreen> createState() => _AppScreenState();
}

class _AppScreenState extends State<AppScreen> {
  int _tab = 0;
  final Set<int> _visitedTabs = {0};
  bool _checkingUpdates = false;
  bool _started = false;
  bool _campusCardOpen = false;
  late final StreamSubscription<String> _errors;

  @override
  void initState() {
    super.initState();
    _errors = AppDiagnostics.instance.messages.listen((message) {
      if (mounted) showAppNotice(context, message);
    });
    widget.controller.campusCardPlatform.watchOpenRequests(_openCampusCard);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_openPendingCampusCard());
    });
    widget.controller.addListener(_onReady);
    _onReady();
  }

  @override
  void didUpdateWidget(covariant AppScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller.campusCardPlatform !=
        widget.controller.campusCardPlatform) {
      widget.controller.campusCardPlatform.watchOpenRequests(_openCampusCard);
    }
  }

  Future<void> _openPendingCampusCard() async {
    if (await widget.controller.campusCardPlatform.takePendingOpen()) {
      _openCampusCard();
    }
  }

  void _openCampusCard() {
    if (!mounted || _campusCardOpen) return;
    _campusCardOpen = true;
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute(
            builder: (_) => CampusCardScreen(
              controller: widget.controller.campusCard,
              platform: widget.controller.campusCardPlatform,
              disclaimerAccepted:
                  widget.controller.settings.campusCardDisclaimerAccepted,
              onAcceptDisclaimer:
                  widget.controller.settings.acceptCampusCardDisclaimer,
            ),
          ),
        )
        .whenComplete(() => _campusCardOpen = false);
  }

  void _onReady() {
    if (_started || !widget.controller.ready) return;
    _started = true;
    widget.controller.removeListener(_onReady);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_restoreAccountSilently());
    });
  }

  Future<void> _restoreAccountSilently() async {
    await widget.controller.school.restoreAccount(notifyErrors: false);
    if (mounted) await _checkUpdates(silent: true);
  }

  @override
  void dispose() {
    _errors.cancel();
    widget.controller.removeListener(_onReady);
    super.dispose();
  }

  void _selectTab(int value) {
    if (_tab == value) return;
    setState(() {
      _tab = value;
      _visitedTabs.add(value);
    });
  }

  Future<void> _checkUpdates({bool silent = false}) async {
    if (_checkingUpdates) return;
    setState(() => _checkingUpdates = true);

    try {
      await widget.updateChecker(context, silent: silent);
    } finally {
      if (mounted) setState(() => _checkingUpdates = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      CampusTimeBuilder(active: true, builder: _build);

  Widget _build(BuildContext context, DateTime now) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final useRail = screenWidth >= 900 && screenWidth < 1280;
    final useSidebar = screenWidth >= 1280;
    final body = Stack(
      fit: StackFit.expand,
      children: [
        IndexedStack(
          index: _tab,
          children: [
            HomeScreen(
              controller: widget.controller,
              now: now,
              active: _tab == 0,
            ),
            if (_visitedTabs.contains(1))
              CalendarScreen(
                controller: widget.controller,
                now: now,
                active: _tab == 1,
              )
            else
              const SizedBox.shrink(),
            if (_visitedTabs.contains(2))
              ToolsScreen(
                controller: widget.controller,
                onOpenCampusCard: _openCampusCard,
              )
            else
              const SizedBox.shrink(),
            if (_visitedTabs.contains(3))
              SettingsScreen(
                controller: widget.controller,
                checkingForUpdates: _checkingUpdates,
                onCheckForUpdates: () => _checkUpdates(),
              )
            else
              const SizedBox.shrink(),
          ],
        ),
        ListenableBuilder(
          listenable: Listenable.merge([
            widget.controller.school,
            widget.controller.sync,
          ]),
          builder: (context, _) =>
              widget.controller.school.busy || widget.controller.sync.busy
              ? Positioned(
                  top: MediaQuery.paddingOf(context).top,
                  left: 0,
                  right: 0,
                  child: const LinearProgressIndicator(minHeight: 3),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tab != 0) _selectTab(0);
      },
      child: Scaffold(
        body: useSidebar
            ? Row(
                children: [
                  _DesktopSidebar(
                    controller: widget.controller,
                    now: now,
                    selectedIndex: _tab,
                    onSelect: _selectTab,
                  ),
                  Expanded(child: body),
                ],
              )
            : useRail
            ? Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? scheme.surfaceContainerLowest
                          : scheme.surfaceContainerLow,
                      border: Border(
                        right: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                    child: NavigationRail(
                      minWidth: 76,
                      groupAlignment: -0.9,
                      backgroundColor: Colors.transparent,
                      labelType: NavigationRailLabelType.all,
                      selectedIndex: _tab,
                      onDestinationSelected: _selectTab,
                      leading: Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 16),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset(
                            'assets/brand/bitree.png',
                            width: 30,
                            height: 30,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.eco_rounded,
                              size: 24,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ),
                      destinations: [
                        for (final (i, dest) in _navDestinations(l10n).indexed)
                          NavigationRailDestination(
                            icon: i == 1
                                ? _AgendaNavigationIcon(
                                    agenda: widget.controller.agenda,
                                    now: now,
                                    icon: dest.icon,
                                  )
                                : Icon(dest.icon),
                            selectedIcon: i == 1
                                ? _AgendaNavigationIcon(
                                    agenda: widget.controller.agenda,
                                    now: now,
                                    icon: dest.selectedIcon,
                                  )
                                : Icon(dest.selectedIcon),
                            label: Text(dest.label),
                          ),
                      ],
                    ),
                  ),
                  Expanded(child: body),
                ],
              )
            : body,
        bottomNavigationBar: (useSidebar || useRail)
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? scheme.surfaceContainerLow
                      : scheme.surface,
                  border: Border(
                    top: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.65),
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: NavigationBar(
                        height: appNavigationBarHeight(context),
                        backgroundColor: Colors.transparent,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        selectedIndex: _tab,
                        onDestinationSelected: _selectTab,
                        destinations: [
                          for (final (i, dest) in _navDestinations(
                            l10n,
                          ).indexed)
                            NavigationDestination(
                              icon: i == 1
                                  ? _AgendaNavigationIcon(
                                      agenda: widget.controller.agenda,
                                      now: now,
                                      icon: dest.icon,
                                    )
                                  : Icon(dest.icon),
                              selectedIcon: i == 1
                                  ? _AgendaNavigationIcon(
                                      agenda: widget.controller.agenda,
                                      now: now,
                                      icon: dest.selectedIcon,
                                    )
                                  : Icon(dest.selectedIcon),
                              label: dest.label,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.controller,
    required this.now,
    required this.selectedIndex,
    required this.onSelect,
  });

  final AppController controller;
  final DateTime now;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller.agenda, controller.timetable]),
    builder: (context, _) {
      final l10n = context.l10n;
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final dark = theme.brightness == Brightness.dark;
      final todayPending = controller.agenda.ready
          ? controller.agenda.pendingOn(now, now: now)
          : const <AgendaEntry>[];
      final schedule = controller.timetable.schedule;
      final todayCourses = schedule == null
          ? const []
          : schedule.coursesAt(schedule.weekAt(now), weekday: now.weekday);
      final navItems = [
        for (final (i, dest) in _navDestinations(l10n).indexed)
          (
            label: dest.label,
            icon: dest.icon,
            selectedIcon: dest.selectedIcon,
            badge: i == 1 ? todayPending.length : 0,
          ),
      ];

      return Container(
        width: 196,
        decoration: BoxDecoration(
          color: dark
              ? scheme.surfaceContainerLowest
              : scheme.surfaceContainerLow,
          border: Border(
            right: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.72),
            ),
          ),
        ),
        child: SafeArea(
          right: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 18),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/brand/bitree.png',
                          width: 26,
                          height: 26,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.eco_rounded,
                            size: 22,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'BITree',
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                color: scheme.onSurface,
                              ),
                            ),
                            if (schedule != null)
                              Text(
                                localizedTerm(l10n, schedule.term),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.3,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                for (var i = 0; i < navItems.length; i++) ...[
                  if (i > 0) const SizedBox(height: 2),
                  _SidebarNavTile(
                    label: navItems[i].label,
                    icon: selectedIndex == i
                        ? navItems[i].selectedIcon
                        : navItems[i].icon,
                    selected: selectedIndex == i,
                    badgeCount: navItems[i].badge,
                    onTap: () => onSelect(i),
                  ),
                ],
                const SizedBox(height: 18),
                Divider(
                  height: 1,
                  indent: 8,
                  endIndent: 8,
                  color: scheme.outlineVariant.withValues(alpha: 0.65),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      Text(
                        l10n.today,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${localizedMonthDay(l10n, now.month, now.day)} ${localizedShortWeekday(l10n, now.weekday)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      if (todayPending.isNotEmpty)
                        for (final entry in todayPending.take(4)) ...[
                          _SidebarAgendaCard(
                            entry: entry,
                            now: now,
                            onTap: () => showAgendaEntry(
                              context,
                              controller.agenda,
                              entry,
                            ),
                          ),
                          const SizedBox(height: 6),
                        ]
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          child: Text(
                            todayCourses.isEmpty
                                ? l10n.agendaNoPending
                                : l10n.courseCount(todayCourses.length),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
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

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.badgeCount,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final int badgeCount;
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
      shape: RoundedRectangleBorder(
        borderRadius: AppCorners.control,
        side: selected
            ? BorderSide(
                color: scheme.outlineVariant.withValues(
                  alpha: dark ? 0.45 : 0.7,
                ),
              )
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (badgeCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? scheme.primaryContainer
                        : scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: selected
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarAgendaCard extends StatelessWidget {
  const _SidebarAgendaCard({
    required this.entry,
    required this.now,
    required this.onTap,
  });

  final AgendaEntry entry;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final colors = agendaTimelineColors(context, entry, now);
    final overdue = entry.overdue(now);
    return Material(
      color: dark ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: AppCorners.control,
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: dark ? 0.45 : 0.65),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 3,
                height: 28,
                margin: const EdgeInsets.only(top: 1),
                decoration: BoxDecoration(
                  color: overdue ? scheme.error : colors.accent,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      localizedAgendaTitle(l10n, entry),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      localizedAgendaTime(l10n, entry),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.25,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: overdue ? scheme.error : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgendaNavigationIcon extends StatelessWidget {
  const _AgendaNavigationIcon({
    required this.agenda,
    required this.now,
    required this.icon,
  });
  final AgendaController agenda;
  final DateTime now;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: agenda,
    builder: (context, _) {
      final l10n = context.l10n;
      final count = agenda.ready ? agenda.pendingOn(now, now: now).length : 0;
      final scheme = Theme.of(context).colorScheme;
      return Semantics(
        label: count > 0
            ? '${l10n.today} ${l10n.agendaReminderCount(count)}'
            : null,
        excludeSemantics: true,
        child: Badge.count(
          count: count,
          isLabelVisible: count > 0,
          backgroundColor: scheme.primary,
          textColor: scheme.onPrimary,
          child: Icon(icon),
        ),
      );
    },
  );
}

List<({String label, IconData icon, IconData selectedIcon})> _navDestinations(
  AppLocalizations l10n,
) => [
  (
    label: l10n.navHome,
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  ),
  (
    label: l10n.navAgenda,
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month_rounded,
  ),
  (
    label: l10n.navTools,
    icon: Icons.grid_view_outlined,
    selectedIcon: Icons.grid_view_rounded,
  ),
  (
    label: l10n.navSettings,
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
  ),
];
