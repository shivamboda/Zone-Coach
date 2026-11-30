import 'package:flutter/material.dart' show ThemeMode;

import '../../../core/database/app_database.dart';

/// Persists user preferences in the local database.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  static const _themeKey = 'theme_mode';

  Stream<ThemeMode> watchThemeMode() {
    final q = _db.select(_db.appSettings)
      ..where((s) => s.key.equals(_themeKey));
    return q.watchSingleOrNull().map((row) => _parseTheme(row?.value));
  }

  Future<void> setThemeMode(ThemeMode mode) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(AppSetting(key: _themeKey, value: mode.name));

  static ThemeMode _parseTheme(String? value) => ThemeMode.values.firstWhere(
    (m) => m.name == value,
    orElse: () => ThemeMode.system,
  );
}
