import 'package:flutter/material.dart';

/// Design tokens: the single source of truth for colour, spacing and shape.
///
/// Screens never hard-code colours or paddings; they read these tokens (or the
/// [ThemeData] built from them) so light and dark mode stay consistent.
abstract final class AppColors {
  // Brand: an energetic "volt" lime, readable in sunlight. Used sparingly —
  // one bright accent on calm neutrals looks premium; many look noisy.
  static const volt = Color(0xFFC6F432);
  static const onVolt = Color(0xFF0D0F12);
  static const accentDark = volt;

  /// Light mode: volt stays a fill (big buttons, with ink text on it) but is
  /// unreadable as a line or text on a pale background, so marks, icons and
  /// badges use this deeper lime from the same family (4.6:1 on cards).
  static const accentLight = Color(0xFF4A7F00);

  /// Light mode controls (selected segments, switches, links) are ink, not
  /// green: one bright accent on calm neutrals.
  static const ink = Color(0xFF16181B);

  // Neutrals — dark theme.
  static const bgDark = Color(0xFF0D0F12);
  static const surfaceDark = Color(0xFF16191D);
  static const surfaceHighDark = Color(0xFF1F2328);
  static const outlineDark = Color(0xFF2C3137);
  static const textDark = Color(0xFFF2F4F5);
  static const textMutedDark = Color(0xFF9AA3AB);

  // Neutrals — light theme: warm stone with a faint green cast so they sit
  // with volt, never pure white.
  static const bgLight = Color(0xFFEFF0EA);
  static const surfaceLight = Color(0xFFF9F9F6);
  static const surfaceHighLight = Color(0xFFE4E6DE);
  static const outlineLight = Color(0xFFD9DCD2);
  static const textLight = ink;
  static const textMutedLight = Color(0xFF5D6268);

  /// Cardio machines (elliptical, bike) beside running (the accent) in
  /// charts. Validated with the accent for colour-vision deficiency and
  /// contrast on each mode's surface.
  static const machineDark = Color(0xFF7C8CFF);
  static const machineLight = Color(0xFF5B5BD6);

  static const danger = Color(0xFFE5484D);
  static const warning = Color(0xFFF5A524);

  /// Heart-rate zone colours, Z1 → Z5. Chosen to be distinguishable for the
  /// most common colour-vision deficiencies when paired with the zone number
  /// (we never rely on colour alone).
  static const zonesLight = <Color>[
    Color(0xFF8C8F96), // Z1 recovery (neutral, like dark mode)
    Color(0xFF2B78C2), // Z2 endurance
    Color(0xFF1E8F63), // Z3 tempo
    Color(0xFFC47A00), // Z4 threshold
    Color(0xFFD42F5A), // Z5 max
  ];

  static const zones = <Color>[
    Color(0xFF8E9AAF), // Z1 recovery
    Color(0xFF4EA8DE), // Z2 endurance
    Color(0xFF3DBE8B), // Z3 tempo
    Color(0xFFF5A524), // Z4 threshold
    Color(0xFFE5484D), // Z5 max
  ];
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;

  /// Standard horizontal page gutter.
  static const page = EdgeInsets.symmetric(horizontal: md);
}

abstract final class AppRadii {
  static const card = 24.0;
  static const chip = 12.0;
  static const button = 16.0;
}

/// Colours that differ between light and dark beyond the [ColorScheme]:
/// data marks and the zone colours. Read with `AppPalette.of(context)`.
/// Validated with the dataviz palette checks on each mode's card surface.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.data,
    required this.machine,
    required this.zones,
    required this.twoMin,
  });

  /// Running / primary data marks: lines, bars, route shapes, icons.
  final Color data;

  /// Cardio machines beside running.
  final Color machine;

  /// Heart-rate zones Z1 → Z5.
  final List<Color> zones;

  /// The recovery chart's 2-minute series (1-minute uses [data]).
  final Color twoMin;

  static const dark = AppPalette(
    data: AppColors.volt,
    machine: AppColors.machineDark,
    zones: AppColors.zones,
    twoMin: Color(0xFF4EA8DE),
  );

  static const light = AppPalette(
    data: AppColors.accentLight,
    machine: AppColors.machineLight,
    zones: AppColors.zonesLight,
    twoMin: Color(0xFF2B78C2),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? dark;

  Color zone(int z) => zones[z - 1];

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}
