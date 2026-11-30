import 'package:flutter/material.dart';

/// Design tokens: the single source of truth for colour, spacing and shape.
///
/// Screens never hard-code colours or paddings; they read these tokens (or the
/// [ThemeData] built from them) so light and dark mode stay consistent.
abstract final class AppColors {
  // Brand accent: a calm, high-contrast green that reads well outdoors.
  static const accentDark = Color(0xFF5EE6A8);
  static const accentLight = Color(0xFF0B8A5A);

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
  static const card = 20.0;
  static const chip = 12.0;
  static const button = 16.0;
}
