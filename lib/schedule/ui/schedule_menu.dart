import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/controller.dart';
import '../../app/ui/widget_guide.dart';
import '../../core/diagnostics.dart';
import '../../l10n/l10n.dart';
import '../../sync/ui/sync.dart';
import '../../ui/app_menu_anchor.dart';
import '../../ui/app_notice.dart';
import '../controller.dart';
import '../ics.dart';
import '../model.dart';
import 'week_range_dialog.dart';

class ScheduleMenu extends StatefulWidget {
  const ScheduleMenu({super.key, required this.controller, this.app});

  final TimetableController controller;
  final AppController? app;

  @override
  State<ScheduleMenu> createState() => _ScheduleMenuState();
}

class _ScheduleMenuState extends State<ScheduleMenu> {
  bool _exporting = false;

  Future<void> _export(SemesterSchedule schedule) async {
    if (_exporting) return;
    final skipped = schedule.courses
        .where((course) => !course.isScheduled)
        .length;
    if (skipped == schedule.courses.length) {
      showAppNotice(context, context.l10n.exportScheduleEmpty);
      return;
    }
    setState(() => _exporting = true);
    try {
      final term = schedule.term.replaceAll(
        RegExp(r'[<>:"/\\|?*\x00-\x1f]'),
        '_',
      );
      final saved = await FilePicker.saveFile(
        fileName: 'BITree-$term.ics',
        bytes: Uint8List.fromList(
          utf8.encode(scheduleToIcs(schedule, context.l10n)),
        ),
        mimeType: 'text/calendar',
        dialogTitle: context.l10n.exportSchedule,
      );
      if (!mounted || saved == null) return;
      showAppNotice(
        context,
        skipped == 0
            ? context.l10n.exportScheduleSuccess
            : context.l10n.exportScheduleSkipped(skipped),
      );
    } on Exception catch (failure, stack) {
      AppDiagnostics.instance.report('导出课表', failure, stack);
      if (mounted) {
        showAppNotice(context, context.l10n.exportScheduleFailed);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.controller,
        if (app != null) app.sync,
        if (app != null) app.agenda,
      ]),
      builder: (context, _) => _buildMenu(context),
    );
  }

  Widget _buildMenu(BuildContext context) {
    final l10n = context.l10n;
    final schedule = widget.controller.schedule;
    final enabled = !widget.controller.busy;
    final app = widget.app;
    return AppMenuAnchor(
      menuChildren: [
        if (app != null) ...[
          AppMenuItemButton(
            leadingIcon: const Icon(Icons.tune_rounded),
            onPressed: app.agenda.ready && !app.sync.busy
                ? () => customizeSync(context, app)
                : null,
            child: Text(l10n.customSync),
          ),
          const Divider(height: 9),
        ],
        AppMenuItemButton(
          leadingIcon: const Icon(Icons.date_range_outlined),
          onPressed: schedule == null || !enabled
              ? null
              : () => manageTermWeeks(context, widget.controller),
          child: Text(l10n.weekManagement),
        ),
        if (Platform.isAndroid)
          AppMenuItemButton(
            onPressed: () => showWidgetGuide(context),
            leadingIcon: const Icon(Icons.widgets_outlined),
            child: Text(l10n.desktopAgendaWidget),
          ),
        AppMenuItemButton(
          onPressed: schedule == null || !enabled || _exporting
              ? null
              : () => _export(schedule),
          leadingIcon: const Icon(Icons.file_download_outlined),
          child: Text(l10n.exportIcs),
        ),
      ],
      builder: (context, menu, isOpen) => IconButton(
        tooltip: l10n.more,
        onPressed: _exporting
            ? null
            : () => isOpen ? menu.close() : menu.open(),
        icon: const Icon(Icons.more_horiz_rounded),
      ),
    );
  }
}
