import 'package:flutter/material.dart';

import 'tokens.dart';

/// Builds the light and dark [ThemeData] from [AppColors] tokens.
///
/// We use the platform's system font (Roboto / San Francisco) rather than a
/// downloaded web font: it renders crisply, costs nothing, and the app never
/// has to contact a font server — consistent with our no-network-by-default
/// privacy stance.
abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentDark : AppColors.accentLight;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final surfaceHigh = isDark
        ? AppColors.surfaceHighDark
        : AppColors.surfaceHighLight;
    final outline = isDark ? AppColors.outlineDark : AppColors.outlineLight;
    final text = isDark ? AppColors.textDark : AppColors.textLight;
    final muted = isDark ? AppColors.textMutedDark : AppColors.textMutedLight;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: isDark ? AppColors.onVolt : Colors.white,
      secondary: accent,
      onSecondary: isDark ? AppColors.bgDark : Colors.white,
      error: AppColors.danger,
      onError: Colors.white,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: muted,
      surfaceContainerLowest: bg,
      surfaceContainerLow: bg,
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainerHighest: surfaceHigh,
      outline: outline,
      outlineVariant: outline,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      visualDensity: VisualDensity.standard,
    );

    final textTheme = _textTheme(base.textTheme, text, muted);

    // Controls: volt-on-dark in dark mode; ink in light mode (volt stays for
    // the big filled buttons, with ink text on it).
    final control = isDark ? AppColors.volt : AppColors.ink;
    final onControl = isDark ? AppColors.onVolt : Colors.white;

    return base.copyWith(
      textTheme: textTheme,
      extensions: [isDark ? AppPalette.dark : AppPalette.light],
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? control : null,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? onControl : text,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? onControl : text,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: outline)),
        ),
      ),
      // On: volt track with a dark knob in both themes (an ink track in
      // light mode looked heavy). Off: pale track, muted knob.
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? AppColors.volt : surfaceHigh,
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (isDark ? AppColors.onVolt : AppColors.ink)
              : muted,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.volt : outline,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? AppColors.volt : AppColors.ink,
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: control),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          // Dark mode: filled cards, no outline (cleaner). Light: hairline.
          side: isDark ? BorderSide.none : BorderSide(color: outline),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: isDark
            ? accent.withValues(alpha: 0.2)
            : AppColors.volt.withValues(alpha: 0.55),
        surfaceTintColor: Colors.transparent,
        height: 68,
        // Light: ink icons (white on the volt pill was hard to see). Dark
        // keeps Material's default.
        iconTheme: isDark
            ? null
            : WidgetStateProperty.resolveWith(
                (st) => IconThemeData(
                  color: st.contains(WidgetState.selected)
                      ? AppColors.ink
                      : muted,
                ),
              ),
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.labelMedium?.copyWith(letterSpacing: 0.2, fontSize: 12),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Main actions are always volt — the brand colour — in both themes.
          backgroundColor: AppColors.volt,
          foregroundColor: AppColors.onVolt,
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
          textStyle: textTheme.titleMedium,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(color: outline, space: 1, thickness: 1),
      listTileTheme: ListTileThemeData(
        iconColor: muted,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      ),
    );
  }

  static TextTheme _textTheme(TextTheme base, Color text, Color muted) {
    // Tabular figures keep numbers from "jumping" sideways as they update
    // during a run (e.g. 9:59 → 10:00).
    const tabular = [FontFeature.tabularFigures()];
    return base
        .copyWith(
          displayLarge: base.displayLarge?.copyWith(
            fontSize: 64,
            fontWeight: FontWeight.w800,
            letterSpacing: -2.5,
            height: 1.0,
            fontFeatures: tabular,
          ),
          displayMedium: base.displayMedium?.copyWith(
            fontSize: 44,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.5,
            height: 1.05,
            fontFeatures: tabular,
          ),
          displaySmall: base.displaySmall?.copyWith(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            fontFeatures: tabular,
          ),
          headlineMedium: base.headlineMedium?.copyWith(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
          titleLarge: base.titleLarge?.copyWith(
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
          titleMedium: base.titleMedium?.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: base.bodyLarge?.copyWith(fontSize: 17, height: 1.4),
          bodyMedium: base.bodyMedium?.copyWith(fontSize: 15, height: 1.4),
          labelLarge: base.labelLarge?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          labelMedium: base.labelMedium?.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        )
        .apply(bodyColor: text, displayColor: text);
  }
}
