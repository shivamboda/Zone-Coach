import 'package:flutter/material.dart' show ThemeMode;

import '../../../core/database/app_database.dart';

/// The heart-rate sensor the user picked.
class SavedSensor {
  const SavedSensor({required this.id, required this.name});

  /// Id used for the developer-only simulated sensor.
  static const simulatedId = 'simulated';

  final String id;
  final String name;
  bool get isSimulated => id == simulatedId;
}

/// Saved text-to-speech choices. Null fields mean "pick automatically".
class VoicePrefs {
  const VoicePrefs({
    this.engine,
    this.voiceName,
    this.voiceLocale,
    this.rate = defaultRate,
  });

  /// flutter_tts scale: 0.5 is the platform's normal speaking speed.
  static const defaultRate = 0.5;

  final String? engine;
  final String? voiceName;
  final String? voiceLocale;
  final double rate;
}

/// Persists user preferences in the local database (key/value table).
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  static const _themeKey = 'theme_mode';
  static const _sensorIdKey = 'hr_sensor_id';
  static const _sensorNameKey = 'hr_sensor_name';
  static const _voiceKey = 'voice_enabled';
  static const _autoPauseKey = 'auto_pause_enabled';
  static const _ttsEngineKey = 'tts_engine';
  static const _ttsVoiceKey = 'tts_voice_name';
  static const _ttsLocaleKey = 'tts_voice_locale';
  static const _ttsRateKey = 'tts_rate';

  // ---- generic helpers ----
  Stream<String?> _watch(String key) {
    final q = _db.select(_db.appSettings)..where((s) => s.key.equals(key));
    return q.watchSingleOrNull().map((row) => row?.value);
  }

  Future<String?> _get(String key) async {
    final q = _db.select(_db.appSettings)..where((s) => s.key.equals(key));
    return (await q.getSingleOrNull())?.value;
  }

  Future<void> _set(String key, String value) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(AppSetting(key: key, value: value));

  Future<void> _remove(String key) =>
      (_db.delete(_db.appSettings)..where((s) => s.key.equals(key))).go();

  // ---- theme ----
  Stream<ThemeMode> watchThemeMode() => _watch(_themeKey).map(_parseTheme);

  Future<void> setThemeMode(ThemeMode mode) => _set(_themeKey, mode.name);

  static ThemeMode _parseTheme(String? value) => ThemeMode.values.firstWhere(
    (m) => m.name == value,
    orElse: () => ThemeMode.system,
  );

  // ---- heart-rate sensor ----
  Stream<SavedSensor?> watchSensor() => _watch(_sensorIdKey).asyncMap(
    (id) async => id == null
        ? null
        : SavedSensor(id: id, name: await _get(_sensorNameKey) ?? 'Sensor'),
  );

  Future<SavedSensor?> getSensor() async {
    final id = await _get(_sensorIdKey);
    if (id == null) return null;
    return SavedSensor(id: id, name: await _get(_sensorNameKey) ?? 'Sensor');
  }

  Future<void> setSensor(SavedSensor? sensor) => _db.transaction(() async {
    if (sensor == null) {
      await _remove(_sensorIdKey);
      await _remove(_sensorNameKey);
    } else {
      await _set(_sensorNameKey, sensor.name);
      await _set(_sensorIdKey, sensor.id);
    }
  });

  // ---- voice ----
  Stream<bool> watchVoiceEnabled() =>
      _watch(_voiceKey).map((v) => v != 'false');
  Future<bool> getVoiceEnabled() async => await _get(_voiceKey) != 'false';
  Future<void> setVoiceEnabled(bool on) => _set(_voiceKey, '$on');

  // ---- natural (pre-recorded) voice; on unless turned off ----
  static const _naturalVoiceKey = 'natural_voice';
  Stream<bool> watchNaturalVoice() =>
      _watch(_naturalVoiceKey).map((v) => v != 'false');
  Future<void> setNaturalVoice(bool on) => _set(_naturalVoiceKey, '$on');

  // ---- auto-pause (off unless the user turns it on) ----
  Stream<bool> watchAutoPause() =>
      _watch(_autoPauseKey).map((v) => v == 'true');
  Future<bool> getAutoPause() async => await _get(_autoPauseKey) == 'true';
  Future<void> setAutoPause(bool on) => _set(_autoPauseKey, '$on');

  // ---- text-to-speech voice ----
  Future<VoicePrefs> getVoicePrefs() async => VoicePrefs(
    engine: await _get(_ttsEngineKey),
    voiceName: await _get(_ttsVoiceKey),
    voiceLocale: await _get(_ttsLocaleKey),
    rate:
        double.tryParse(await _get(_ttsRateKey) ?? '') ??
        VoicePrefs.defaultRate,
  );

  /// Updates only the fields given. Changing engine clears the voice.
  Future<void> setVoicePrefs({
    String? engine,
    String? voiceName,
    String? voiceLocale,
    double? rate,
  }) => _db.transaction(() async {
    if (engine != null) {
      await _set(_ttsEngineKey, engine);
      if (voiceName == null) {
        await _remove(_ttsVoiceKey);
        await _remove(_ttsLocaleKey);
      }
    }
    if (voiceName != null) await _set(_ttsVoiceKey, voiceName);
    if (voiceLocale != null) await _set(_ttsLocaleKey, voiceLocale);
    if (rate != null) await _set(_ttsRateKey, '$rate');
  });
}
