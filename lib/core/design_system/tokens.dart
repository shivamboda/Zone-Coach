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
  // Volt is unreadable as text on white, so light mode uses a deep green.
  static const accentLight = Color(0xFF3F7300);

  // Neutrals — dark theme.
  static const bgDark = Color(0xFF0D0F12);
  static const surfaceDark = Color(0xFF16191D);
  static const surfaceHighDark = Color(0xFF1F2328);
  static const outlineDark = Color(0xFF2C3137);
  static const textDark = Color(0xFFF2F4F5);
  static const textMutedDark = Color(0xFF9AA3AB);

  // Neutrals — light theme.
  static const bgLight = Color(0xFFF7F8F9);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceHighLight = Color(0xFFEEF0F2);
  static const outlineLight = Color(0xFFDDE1E5);
  static const textLight = Color(0xFF111417);
  static const textMutedLight = Color(0xFF5D6670);

  /// Cardio machines (elliptical, bike) beside running (the accent) in
  /// charts. Validated with the accent for colour-vision deficiency and
  /// contrast on each mode's surface.
  static const machineDark = Color(0xFF7C8CFF);
  static const machineLight = Color(0xFF6E6AE8);

  static const danger = Color(0xFFE5484D);
  static const warning = Color(0xFFF5A524);

  /// Heart-rate zone colours, Z1 → Z5. Chosen to be distinguishable for the
  /// most common colour-vision deficiencies when paired with the zone number
  /// (we never rely on colour alone).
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
