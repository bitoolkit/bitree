import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../schedule/building_palette.dart';
import 'system_palette.dart';

/// A theme palette driving both the app's ColorScheme and timetable/agenda blocks.
class CoursePalette {
  CoursePalette._(this.name, this.brightness, Map<String, int> colors)
    : _colors = Map.unmodifiable(colors);

  factory CoursePalette.parse(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException {
      throw const FormatException('配色文件不是有效的 JSON。');
    }
    return CoursePalette.fromJson(json);
  }

  factory CoursePalette.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('配色文件必须是一个 JSON 对象。');
    }
    final name = json['name'];
    if (name is! String || name.trim().isEmpty) {
      throw const FormatException('name 必须是非空名称。');
    }
    final brightness = switch (json['brightness']) {
      'light' => Brightness.light,
      'dark' => Brightness.dark,
      _ => throw const FormatException('brightness 必须是 light 或 dark。'),
    };
    int parseColor(String key, Object? value) {
      if (value is! String ||
          value.length != 7 ||
          !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
        throw FormatException('$key 必须是不透明的 #RRGGBB 颜色。');
      }
      return 0xFF000000 | int.parse(value.substring(1), radix: 16);
    }

    final colors = <String, int>{
      for (final key in colorKeys) key: parseColor(key, json[key]),
    };
    if (json.containsKey('primary') && json['primary'] != null) {
      colors['primary'] = parseColor('primary', json['primary']);
    }
    return CoursePalette._(name.trim(), brightness, colors);
  }

  static const colorKeys = [
    'base',
    'text',
    'northTeaching',
    'wencui',
    'southScience',
    'eastFacilities',
    'southEngineering',
    'neutral',
    'agenda',
  ];
  static const builtinIds = [
    'slate_light',
    'latte',
    'nord_light',
    'rose_pine_dawn',
    'tokyo_night_day',
    'everforest_light',
    'gruvbox_light',
    'solarized_light',
    'slate_dark',
    'mocha',
    'macchiato',
    'frappe',
    'nord_dark',
    'rose_pine',
    'tokyo_night',
    'everforest_dark',
    'gruvbox_dark',
    'solarized_dark',
  ];

  static Future<Map<String, CoursePalette>> loadBuiltins() async => {
    for (final id in builtinIds)
      id: CoursePalette.parse(
        await rootBundle.loadString('assets/palettes/$id.json'),
      ),
  };

  final String name;
  final Brightness brightness;
  final Map<String, int> _colors;

  Color get baseColor => Color(_colors['base']!);
  Color get primaryColor =>
      Color(_colors['primary'] ?? _colors['northTeaching']!);

  String _formatColor(int value) =>
      '#${(value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Map<String, Object> toJson() => {
    'name': name,
    'brightness': brightness.name,
    if (_colors['primary'] case final primary?)
      'primary': _formatColor(primary),
    for (final key in colorKeys) key: _formatColor(_colors[key]!),
  };

  BuildingColorValues _blockColors(String key) => (
    fill: Color.lerp(
      Color(_colors['base']!),
      Color(_colors[key]!),
      0.24,
    )!.toARGB32(),
    text: _colors['text']!,
    accent: _colors[key]!,
  );

  BuildingColorValues colorsFor(CampusArea? area) =>
      _blockColors(area?.name ?? 'neutral');

  BuildingColorValues get agendaColors => _blockColors('agenda');

  /// Full Material 3 ColorScheme derived from this palette's base, text, and accent.
  ColorScheme colorScheme() {
    final dark = brightness == Brightness.dark;
    final base = baseColor;
    final text = Color(_colors['text']!);
    final primary = primaryColor;
    final onPrimary = primary.computeLuminance() > 0.35
        ? const Color(0xFF14171D)
        : Colors.white;
    return ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.neutral,
    ).copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: Color.lerp(base, primary, dark ? 0.24 : 0.14)!,
      onPrimaryContainer: dark ? text : Color.lerp(text, primary, 0.25)!,
      secondaryContainer: Color.lerp(base, text, dark ? 0.14 : 0.09)!,
      onSecondaryContainer: text,
      error: dark ? const Color(0xFFF28B82) : const Color(0xFFC93636),
      onError: dark ? const Color(0xFF4A1210) : Colors.white,
      errorContainer: dark ? const Color(0xFF3A1D1D) : const Color(0xFFFCECEC),
      onErrorContainer: dark
          ? const Color(0xFFFCD5D2)
          : const Color(0xFF7B1E1E),
      surface: base,
      onSurface: text,
      onSurfaceVariant: Color.lerp(text, base, 0.32)!,
      surfaceContainerLowest: dark
          ? Color.lerp(base, Colors.black, 0.35)!
          : Color.lerp(base, Colors.white, 0.65)!,
      surfaceContainerLow: Color.lerp(base, text, dark ? 0.05 : 0.035)!,
      surfaceContainer: Color.lerp(base, text, dark ? 0.09 : 0.07)!,
      surfaceContainerHigh: Color.lerp(base, text, dark ? 0.14 : 0.11)!,
      surfaceContainerHighest: Color.lerp(base, text, dark ? 0.20 : 0.15)!,
      outline: Color.lerp(base, text, 0.48)!,
      outlineVariant: Color.lerp(base, text, dark ? 0.16 : 0.13)!,
      surfaceTint: Colors.transparent,
    );
  }

  /// Final opaque course fills, shared with the native widget renderer.
  Map<String, List<int>> get widgetColors => {
    'surface': [_colors['base']!, _colors['text']!],
    for (final area in <CampusArea?>[...CampusArea.values, null])
      area?.name ?? 'neutral': [colorsFor(area).fill, colorsFor(area).text],
  };
}

BuildingColorValues? agendaPaletteColors(ThemeData theme) {
  if (theme.extension<SystemPaletteTheme>() != null) return null;
  return theme.extension<CoursePaletteTheme>()?.palette?.agendaColors;
}

class CoursePaletteTheme extends ThemeExtension<CoursePaletteTheme> {
  const CoursePaletteTheme(this.palette);

  final CoursePalette? palette;

  @override
  CoursePaletteTheme copyWith({CoursePalette? palette}) =>
      CoursePaletteTheme(palette ?? this.palette);

  @override
  CoursePaletteTheme lerp(CoursePaletteTheme? other, double t) =>
      other == null || t < 0.5 ? this : other;
}
