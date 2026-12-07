import 'dart:convert';
import 'dart:math' as math;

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
    'paper_light',
    'forest_light',
    'ocean_light',
    'indigo_light',
    'rose_pine_dawn',
    'latte',
    'nord_light',
    'slate_dark',
    'paper_dark',
    'forest_dark',
    'ocean_dark',
    'indigo_dark',
    'rose_pine',
    'mocha',
    'macchiato',
    'frappe',
    'nord_dark',
  ];

  static Future<CoursePalette> loadBuiltin(String id) async =>
      CoursePalette.parse(
        await rootBundle.loadString('assets/palettes/$id.json'),
      );

  static Future<Map<String, CoursePalette>> loadBuiltins() async {
    final entries = await Future.wait([
      for (final id in builtinIds)
        loadBuiltin(id).then((palette) => MapEntry(id, palette)),
    ]);
    return Map.fromEntries(entries);
  }

  final String name;
  final Brightness brightness;
  final Map<String, int> _colors;

  Color get baseColor => Color(_colors['base']!);
  Color get primaryColor =>
      Color(_colors['primary'] ?? _colors['northTeaching']!);
  List<Color> get previewAccents => [
    primaryColor,
    Color(_colors['wencui']!),
    Color(_colors['southEngineering']!),
  ];

  String _formatColor(int value) =>
      '#${(value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Map<String, Object> toJson() => {
    'name': name,
    'brightness': brightness.name,
    if (_colors['primary'] case final primary?)
      'primary': _formatColor(primary),
    for (final key in colorKeys) key: _formatColor(_colors[key]!),
  };

  BuildingColorValues _blockColors(String key) {
    final dark = brightness == Brightness.dark;
    final base = _toOklab(baseColor);
    final accent = _toOklab(Color(_colors[key]!));
    final Color fill;
    if (dark) {
      final targetL = (base.l + 0.088).clamp(0.245, 0.34).toDouble();
      final (a, b) = _capChroma(
        base.a * 0.60 + accent.a * 0.40,
        base.b * 0.60 + accent.b * 0.40,
        0.068,
      );
      fill = _fromOklab(targetL, a, b);
    } else {
      final targetL = (base.l - 0.052).clamp(0.885, 0.945).toDouble();
      final (a, b) = _capChroma(
        base.a * 0.52 + accent.a * 0.48,
        base.b * 0.52 + accent.b * 0.48,
        0.058,
      );
      fill = _fromOklab(targetL, a, b);
    }
    return (
      fill: fill.toARGB32(),
      text: _colors['text']!,
      accent: _colors[key]!,
    );
  }

  BuildingColorValues colorsFor(CampusArea? area) =>
      _blockColors(area?.name ?? 'neutral');

  BuildingColorValues get agendaColors => _blockColors('agenda');

  /// Full Material 3 ColorScheme derived in Oklab so atmospheric canvases keep
  /// clean hue-preserving surface steps, crisp contrast, and harmonized accents.
  ColorScheme colorScheme() {
    final dark = brightness == Brightness.dark;
    final baseColor = this.baseColor;
    final textColor = Color(_colors['text']!);
    final primary = primaryColor;
    final base = _toOklab(baseColor);
    final text = _toOklab(textColor);
    final accent = _toOklab(primary);

    Color surfaceStep(double deltaL, {double chromaScale = 1.0}) =>
        _fromOklab(base.l + deltaL, base.a * chromaScale, base.b * chromaScale);

    final Color surfaceLowest;
    final Color surfaceLow;
    final Color surfaceMid;
    final Color surfaceHigh;
    final Color surfaceHighest;
    final Color outlineVariant;
    final Color outline;
    final Color primaryContainer;
    final Color onPrimaryContainer;
    final Color secondaryContainer;
    final Color onSurfaceVariant;
    final Color error;
    final Color onError;
    final Color errorContainer;
    final Color onErrorContainer;
    final Color inverseSurface;
    final Color onInverseSurface;
    final Color inversePrimary;

    // Shift error hue subtly with the canvas warmth so it blends naturally.
    final errorAngle =
        (24.0 + (base.b * 220.0).clamp(-6.0, 6.0)) * math.pi / 180.0;
    final errCos = math.cos(errorAngle);
    final errSin = math.sin(errorAngle);

    if (dark) {
      surfaceLowest = surfaceStep(-0.045, chromaScale: 0.90);
      surfaceLow = surfaceStep(0.042, chromaScale: 1.04);
      surfaceMid = surfaceStep(0.072, chromaScale: 1.05);
      surfaceHigh = surfaceStep(0.106, chromaScale: 1.04);
      surfaceHighest = surfaceStep(0.142);
      outlineVariant = surfaceStep(0.155, chromaScale: 0.85);
      outline = surfaceStep(0.34, chromaScale: 0.62);

      final (pcA, pcB) = _capChroma(
        base.a * 0.55 + accent.a * 0.45,
        base.b * 0.55 + accent.b * 0.45,
        0.065,
      );
      primaryContainer = _fromOklab(math.min(0.38, base.l + 0.095), pcA, pcB);
      onPrimaryContainer = _ensureContrast(
        (
          l: math.min(0.96, text.l + 0.02),
          a: text.a * 0.70 + accent.a * 0.30,
          b: text.b * 0.70 + accent.b * 0.30,
        ),
        primaryContainer,
        minRatio: 6.5,
        darkBackground: true,
      );
      secondaryContainer = surfaceStep(0.095, chromaScale: 0.95);
      onSurfaceVariant = _ensureContrast(
        (l: text.l - 0.16, a: text.a * 0.85, b: text.b * 0.85),
        surfaceMid,
        minRatio: 5.0,
        darkBackground: true,
      );
      error = _fromOklab(0.75, errCos * 0.145, errSin * 0.145);
      onError = _fromOklab(0.24, errCos * 0.05, errSin * 0.05);
      errorContainer = _fromOklab(
        math.min(0.34, base.l + 0.08),
        base.a * 0.35 + errCos * 0.065,
        base.b * 0.35 + errSin * 0.065,
      );
      onErrorContainer = _fromOklab(0.92, errCos * 0.04, errSin * 0.04);
      inverseSurface = _fromOklab(0.91, base.a * 0.45, base.b * 0.45);
      onInverseSurface = _fromOklab(0.22, base.a * 0.60, base.b * 0.60);
      inversePrimary = _ensureContrast(
        (l: 0.52, a: accent.a, b: accent.b),
        inverseSurface,
        minRatio: 4.5,
        darkBackground: false,
      );
    } else {
      surfaceLowest = surfaceStep(0.028, chromaScale: 0.45);
      surfaceLow = surfaceStep(-0.022, chromaScale: 1.08);
      surfaceMid = surfaceStep(-0.045, chromaScale: 1.12);
      surfaceHigh = surfaceStep(-0.070, chromaScale: 1.14);
      surfaceHighest = surfaceStep(-0.096, chromaScale: 1.14);
      outlineVariant = surfaceStep(-0.125, chromaScale: 0.85);
      outline = surfaceStep(-0.36, chromaScale: 0.65);

      final (pcA, pcB) = _capChroma(
        base.a * 0.45 + accent.a * 0.55,
        base.b * 0.45 + accent.b * 0.55,
        0.055,
      );
      primaryContainer = _fromOklab(math.max(0.87, base.l - 0.058), pcA, pcB);
      onPrimaryContainer = _ensureContrast(
        (
          l: math.max(0.22, text.l - 0.02),
          a: text.a * 0.60 + accent.a * 0.40,
          b: text.b * 0.60 + accent.b * 0.40,
        ),
        primaryContainer,
        minRatio: 6.5,
        darkBackground: false,
      );
      secondaryContainer = surfaceStep(-0.068, chromaScale: 1.02);
      onSurfaceVariant = _ensureContrast(
        (l: text.l + 0.17, a: text.a * 0.80, b: text.b * 0.80),
        surfaceMid,
        minRatio: 5.0,
        darkBackground: false,
      );
      error = _fromOklab(0.51, errCos * 0.175, errSin * 0.175);
      onError = Colors.white;
      errorContainer = _fromOklab(
        math.max(0.91, base.l - 0.035),
        base.a * 0.35 + errCos * 0.045,
        base.b * 0.35 + errSin * 0.045,
      );
      onErrorContainer = _fromOklab(0.34, errCos * 0.11, errSin * 0.11);
      inverseSurface = _fromOklab(0.24, base.a * 0.70, base.b * 0.70);
      onInverseSurface = _fromOklab(0.94, base.a * 0.35, base.b * 0.35);
      inversePrimary = _ensureContrast(
        (l: 0.78, a: accent.a, b: accent.b),
        inverseSurface,
        minRatio: 4.5,
        darkBackground: true,
      );
    }

    final darkInk = _fromOklab(0.18, base.a * 0.50, base.b * 0.50);
    final lightInk = _fromOklab(0.985, base.a * 0.25, base.b * 0.25);
    final onPrimary =
        _contrastRatio(darkInk, primary) >= _contrastRatio(lightInk, primary)
        ? darkInk
        : lightInk;

    return ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.neutral,
    ).copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: textColor,
      error: error,
      onError: onError,
      errorContainer: errorContainer,
      onErrorContainer: onErrorContainer,
      surface: baseColor,
      onSurface: textColor,
      onSurfaceVariant: onSurfaceVariant,
      surfaceContainerLowest: surfaceLowest,
      surfaceContainerLow: surfaceLow,
      surfaceContainer: surfaceMid,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainerHighest: surfaceHighest,
      outline: outline,
      outlineVariant: outlineVariant,
      inverseSurface: inverseSurface,
      onInverseSurface: onInverseSurface,
      inversePrimary: inversePrimary,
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

typedef _Oklab = ({double l, double a, double b});

double _srgbToLinear(double channel) => channel <= 0.04045
    ? channel / 12.92
    : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();

int _linearToByte(double channel) {
  final clamped = channel.clamp(0.0, 1.0);
  final encoded = clamped <= 0.0031308
      ? 12.92 * clamped
      : 1.055 * math.pow(clamped, 1 / 2.4).toDouble() - 0.055;
  return (encoded * 255.0).round().clamp(0, 255);
}

double _cbrt(double value) => value < 0
    ? -math.pow(-value, 1 / 3).toDouble()
    : math.pow(value, 1 / 3).toDouble();

_Oklab _toOklab(Color color) {
  final r = _srgbToLinear(color.r);
  final g = _srgbToLinear(color.g);
  final b = _srgbToLinear(color.b);
  final l = _cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final m = _cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = _cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return (
    l: 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    a: 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    b: 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  );
}

Color _fromOklab(double lightness, double a, double b) {
  final l = lightness.clamp(0.0, 1.0);
  (double, double, double) linear(double scale) {
    final aa = a * scale;
    final bb = b * scale;
    final l3 = math
        .pow(l + 0.3963377774 * aa + 0.2158037573 * bb, 3)
        .toDouble();
    final m3 = math
        .pow(l - 0.1055613458 * aa - 0.0638541728 * bb, 3)
        .toDouble();
    final s3 = math
        .pow(l - 0.0894841775 * aa - 1.2914855480 * bb, 3)
        .toDouble();
    return (
      4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3,
      -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3,
      -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3,
    );
  }

  var (r, g, bl) = linear(1.0);
  if (r < 0 || g < 0 || bl < 0 || r > 1 || g > 1 || bl > 1) {
    var low = 0.0;
    var high = 1.0;
    for (var step = 0; step < 14; step++) {
      final mid = (low + high) * 0.5;
      final (cr, cg, cb) = linear(mid);
      if (cr >= 0 && cg >= 0 && cb >= 0 && cr <= 1 && cg <= 1 && cb <= 1) {
        low = mid;
      } else {
        high = mid;
      }
    }
    (r, g, bl) = linear(low);
  }
  return Color.fromARGB(
    0xFF,
    _linearToByte(r),
    _linearToByte(g),
    _linearToByte(bl),
  );
}

(double, double) _capChroma(double a, double b, double maxChroma) {
  final chroma = math.sqrt(a * a + b * b);
  if (chroma <= maxChroma || chroma == 0) return (a, b);
  final scale = maxChroma / chroma;
  return (a * scale, b * scale);
}

double _contrastRatio(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

Color _ensureContrast(
  _Oklab foreground,
  Color background, {
  required double minRatio,
  required bool darkBackground,
}) {
  final initial = _fromOklab(foreground.l, foreground.a, foreground.b);
  if (_contrastRatio(initial, background) >= minRatio) return initial;
  final a = foreground.a * 0.75;
  final b = foreground.b * 0.75;
  var low = darkBackground ? foreground.l : 0.08;
  var high = darkBackground ? 0.99 : foreground.l;
  for (var step = 0; step < 16; step++) {
    final mid = (low + high) * 0.5;
    final candidate = _fromOklab(mid, a, b);
    if (_contrastRatio(candidate, background) >= minRatio) {
      if (darkBackground) {
        high = mid;
      } else {
        low = mid;
      }
    } else {
      if (darkBackground) {
        low = mid;
      } else {
        high = mid;
      }
    }
  }
  return _fromOklab(darkBackground ? high : low, a, b);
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
