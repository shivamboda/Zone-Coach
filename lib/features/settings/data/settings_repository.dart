import 'package:flutter/material.dart' show ThemeMode;

import '../../../core/database/app_database.dart';
import '../../zone_coach/domain/hr_zones.dart';

/// The heart-rate sensor the user picked.
class SavedSensor {
  const SavedSensor({required this.id, required this.name});

  /// Id used for the developer-only simulated sensor.
  static const simulatedId = 'simulated';

  final String id;
  final String name;
  bool get isSimulated => id == simulatedId;
}

/// Zone Coach setup.
class ZoneSettings {
  const ZoneSettings({this.age, this.measuredMaxHr, this.targetZone = 2});

  final int? age;

  /// A max HR the user measured (or knows); beats the age estimate.
  final int? measuredMaxHr;

  /// 1–5, or 0 when Zone Coach is off.
  final int targetZone;

  /// Zones to use, or null until age or max HR is known.
  HrZones? get zones => measuredMaxHr != null
      ? HrZones(measuredMaxHr!)
      : (age != null ? HrZones.fromAge(age!) : null);

  bool get coachOn => targetZone >= 1 && zones != null;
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

  // ---- auto-pause (off unless the user turns it on) ----
  Stream<bool> watchAutoPause() =>
      _watch(_autoPauseKey).map((v) => v == 'true');
  Future<bool> getAutoPause() async => await _get(_autoPauseKey) == 'true';
  Future<void> setAutoPause(bool on) => _set(_autoPauseKey, '$on');

  // ---- Zone Coach ----
  static const _ageKey = 'zone_age';
  static const _maxHrKey = 'zone_max_hr';
  static const _targetZoneKey = 'zone_target';

  Future<ZoneSettings> _readZones() async => ZoneSettings(
    age: int.tryParse(await _get(_ageKey) ?? ''),
    measuredMaxHr: int.tryParse(await _get(_maxHrKey) ?? ''),
    targetZone: int.tryParse(await _get(_targetZoneKey) ?? '') ?? 2,
  );

  Future<ZoneSettings> getZoneSettings() => _readZones();

  /// Re-reads all zone keys whenever any setting changes.
  Stream<ZoneSettings> watchZoneSettings() =>
      _db.select(_db.appSettings).watch().asyncMap((_) => _readZones());

  Future<void> setAge(int? age) =>
      age == null ? _remove(_ageKey) : _set(_ageKey, '$age');
  Future<void> setMeasuredMaxHr(int? bpm) =>
      bpm == null ? _remove(_maxHrKey) : _set(_maxHrKey, '$bpm');

  /// 0 turns Zone Coach off.
  Future<void> setTargetZone(int zone) => _set(_targetZoneKey, '$zone');
}
