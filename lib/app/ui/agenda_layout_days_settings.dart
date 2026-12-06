import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../agenda/model.dart';
import '../../l10n/l10n.dart';
import '../../ui/app_page.dart';
import '../../ui/selection_controls.dart';
import '../../ui/sheet_layout.dart';
import '../settings_controller.dart';

Future<void> showAgendaLayoutDaysSheet(
  BuildContext context,
  AppSettingsController settings,
) => showAppSheet<void>(
  context: context,
  builder: (sheetContext) => SheetLayout(
    header: SheetHeader(
      title: Text(sheetContext.l10n.settingsAgendaLayoutDays),
      actions: const [SheetCloseButton()],
    ),
    content: _AgendaLayoutDaysEditor(settings: settings),
  ),
);

class AgendaLayoutDaysSettingsTile extends StatelessWidget {
  const AgendaLayoutDaysSettingsTile({super.key, required this.settings});

  final AppSettingsController settings;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings.agendaLayoutDays,
    builder: (context, days, _) => ListTile(
      key: const ValueKey('agenda-layout-days-settings'),
      contentPadding: const EdgeInsets.symmetric(vertical: 2),
      leading: const Icon(Icons.view_week_outlined),
      title: Text(context.l10n.settingsAgendaLayoutDays),
      subtitle: Text(context.l10n.agendaTailDaysValue(days)),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: () => showAgendaLayoutDaysSheet(context, settings),
    ),
  );
}

class AgendaLayoutDaysScreen extends StatelessWidget {
  const AgendaLayoutDaysScreen({super.key, required this.settings});

  final AppSettingsController settings;

  @override
  Widget build(BuildContext context) => AppRoutePage(
    title: context.l10n.settingsAgendaLayoutDays,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [_AgendaLayoutDaysEditor(settings: settings)],
    ),
  );
}

class _AgendaLayoutDaysEditor extends StatefulWidget {
  const _AgendaLayoutDaysEditor({required this.settings});

  final AppSettingsController settings;

  @override
  State<_AgendaLayoutDaysEditor> createState() =>
      _AgendaLayoutDaysEditorState();
}

class _AgendaLayoutDaysEditorState extends State<_AgendaLayoutDaysEditor> {
  static const _presets = [1, 3, 5, 7, 14];
  late final _days = TextEditingController(
    text: widget.settings.agendaLayoutDays.value.toString(),
  );
  bool _invalid = false;

  @override
  void initState() {
    super.initState();
    widget.settings.agendaLayoutDays.addListener(_syncValue);
  }

  void _syncValue() {
    if (!mounted) return;
    setState(() {
      _days.text = widget.settings.agendaLayoutDays.value.toString();
      _invalid = false;
    });
  }

  Future<void> _saveText(String text) async {
    final value = int.tryParse(text);
    if (value == null ||
        value < AgendaEntry.minTailDays ||
        value > AgendaEntry.maxTailDays) {
      setState(() => _invalid = true);
      return;
    }
    await widget.settings.setAgendaLayoutDays(value);
    _syncValue();
  }

  @override
  void didUpdateWidget(covariant _AgendaLayoutDaysEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings) {
      oldWidget.settings.agendaLayoutDays.removeListener(_syncValue);
      widget.settings.agendaLayoutDays.addListener(_syncValue);
      _syncValue();
    }
  }

  @override
  void dispose() {
    widget.settings.agendaLayoutDays.removeListener(_syncValue);
    _days.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.settings.agendaLayoutDays,
    builder: (context, days, _) {
      final l10n = context.l10n;
      final theme = Theme.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.agendaLayoutDaysDescription,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in _presets)
                AppSelectionButton.compact(
                  selected: days == preset,
                  onPressed: () => widget.settings.setAgendaLayoutDays(preset),
                  child: Text(l10n.agendaTailDaysValue(preset)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Semantics(
            label: l10n.settingsAgendaLayoutDays,
            child: Slider(
              key: const ValueKey('agenda-layout-days-slider'),
              min: AgendaEntry.minTailDays.toDouble(),
              max: AgendaEntry.maxTailDays.toDouble(),
              divisions: AgendaEntry.maxTailDays - AgendaEntry.minTailDays,
              value: days.toDouble(),
              label: l10n.agendaTailDaysValue(days),
              semanticFormatterCallback: (value) =>
                  l10n.agendaTailDaysValue(value.round()),
              onChanged: (value) =>
                  widget.settings.setAgendaLayoutDays(value.round()),
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: const ValueKey('agenda-layout-days-input'),
            controller: _days,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: l10n.settingsAgendaLayoutDays,
              suffixText: l10n.agendaLayoutDaysUnit,
              helperText: l10n.agendaLayoutDaysRange,
              errorText: _invalid ? l10n.agendaLayoutDaysRange : null,
            ),
            onFieldSubmitted: _saveText,
          ),
        ],
      );
    },
  );
}
