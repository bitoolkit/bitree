import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/diagnostics.dart';
import '../../l10n/l10n.dart';
import '../../ui/app_menu_anchor.dart';
import '../../ui/app_menu_trigger.dart';
import '../../ui/app_notice.dart';
import '../../ui/theme.dart';
import '../settings_controller.dart';

class PaletteSettings extends StatefulWidget {
  const PaletteSettings({super.key, required this.settings});

  final AppSettingsController settings;

  @override
  State<PaletteSettings> createState() => _PaletteSettingsState();
}

class _PaletteSettingsState extends State<PaletteSettings> {
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    unawaited(widget.settings.loadCoursePalettes());
  }

  Future<void> _import() async {
    final l10n = context.l10n;
    setState(() => _importing = true);
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: l10n.importPalette,
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null || !mounted) return;
      final source = utf8.decode(await file.readAsBytes());
      if (!mounted) return;
      await widget.settings.importCoursePalette(source);
      if (mounted) showAppNotice(context, l10n.paletteImported);
    } catch (failure, stack) {
      AppDiagnostics.instance.report('导入调色板', failure, stack);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  List<Color> _defaultAccents(Brightness brightness, ColorScheme scheme) => [
    scheme.primary,
    brightness == Brightness.dark
        ? const Color(0xFF72C79A)
        : const Color(0xFF287556),
    brightness == Brightness.dark
        ? const Color(0xFF8CB9F2)
        : const Color(0xFF2E5D94),
  ];

  Widget _selection(Brightness brightness) {
    final l10n = context.l10n;
    final settings = widget.settings;
    final selected = settings.paletteIdFor(brightness);
    final defaultScheme = bitreeTheme(brightness).colorScheme;
    final defaultAccents = _defaultAccents(brightness, defaultScheme);
    final palettes = settings.palettesFor(brightness);
    final choices = <(String?, String, Color, List<Color>)>[
      (null, l10n.defaultPalette, defaultScheme.surface, defaultAccents),
      for (final entry in palettes.entries)
        (
          entry.key,
          entry.value.name,
          entry.value.baseColor,
          entry.value.previewAccents,
        ),
    ];
    final active = settings.paletteFor(brightness);
    return LayoutBuilder(
      builder: (context, constraints) => AppMenuAnchor(
        menuWidth: constraints.maxWidth,
        menuChildren: [
          for (final (id, name, base, accents) in choices)
            AppMenuItemButton(
              leadingIcon: _PaletteSwatch(base: base, accents: accents),
              selected: selected == id,
              onPressed: () => settings.setCoursePalette(brightness, id),
              child: Text(name),
            ),
        ],
        builder: (context, menu, isOpen) => ListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 2),
          leading: const Icon(Icons.palette_outlined),
          title: Text(
            brightness == Brightness.dark
                ? l10n.darkModePalette
                : l10n.lightModePalette,
          ),
          subtitle: Text(active?.name ?? l10n.defaultPalette),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PaletteSwatch(
                base: active?.baseColor ?? defaultScheme.surface,
                accents: active?.previewAccents ?? defaultAccents,
              ),
              const SizedBox(width: 8),
              AppMenuArrow(isOpen: isOpen),
            ],
          ),
          onTap: () => isOpen ? menu.close() : menu.open(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _selection(Brightness.light),
      _selection(Brightness.dark),
      ListTile(
        contentPadding: const EdgeInsets.symmetric(vertical: 2),
        leading: const Icon(Icons.file_open_outlined),
        title: Text(context.l10n.importPalette),
        enabled: !_importing,
        onTap: _importing ? null : _import,
      ),
      for (final entry in widget.settings.customPalettes.entries)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 2),
          leading: _PaletteSwatch(
            base: entry.value.baseColor,
            accents: entry.value.previewAccents,
          ),
          title: Text(entry.value.name),
          subtitle: Text(
            entry.value.brightness == Brightness.dark
                ? context.l10n.themeDark
                : context.l10n.themeLight,
          ),
          onTap: () => widget.settings.setCoursePalette(
            entry.value.brightness,
            entry.key,
          ),
          trailing: IconButton(
            tooltip: context.l10n.deletePalette(entry.value.name),
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => widget.settings.deleteCoursePalette(entry.key),
          ),
        ),
    ],
  );
}

class _PaletteSwatch extends StatelessWidget {
  const _PaletteSwatch({required this.base, required this.accents});

  final Color base;
  final List<Color> accents;

  @override
  Widget build(BuildContext context) {
    final border = Theme.of(context).colorScheme.outlineVariant
        .withValues(alpha: 0.9);
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < accents.length; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: accents[i],
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
