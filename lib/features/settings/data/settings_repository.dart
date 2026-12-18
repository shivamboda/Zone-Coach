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
  static const _afterRunKey = 'recovery_after_run';
  static const _indoorKey = 'run_indoor';
  static const _machineKey = 'indoor_machine';
  static const _setupHiddenKey = 'setup_hidden';
  static const _welcomeSeenKey = 'welcome_seen';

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

  // ---- outdoor / treadmill (remembered between runs) ----
  Stream<bool> watchIndoor() => _watch(_indoorKey).map((v) => v == 'true');
  Future<bool> getIndoor() async => await _get(_indoorKey) == 'true';
  Future<void> setIndoor(bool on) => _set(_indoorKey, '$on');

  // ---- indoor machine (remembered between sessions) ----
  Stream<IndoorMachine> watchMachine() => _watch(_machineKey).map(_machine);
  Future<IndoorMachine> getMachine() async => _machine(await _get(_machineKey));
  Future<void> setMachine(IndoorMachine m) => _set(_machineKey, m.name);
  static IndoorMachine _machine(String? v) => IndoorMachine.values.firstWhere(
    (m) => m.name == v,
    orElse: () => IndoorMachine.treadmill,
  );

  // ---- theme ----
  Stream<ThemeMode> watchThemeMode() => _watch(_themeKey).map(_parseTheme);

  Future<void> setThemeMode(ThemeMode mode) => _set(_themeKey, mode.name);

  static ThemeMode _parseTheme(String? value) => ThemeMode.values.firstWhere(
    (m) => m.name == value,
    orElse: () => ThemeMode.system,
  );

  // ---- first launch ----
  /// True once the user tapped "Get started" on the welcome screen.
  Stream<bool> watchWelcomeSeen() =>
      _watch(_welcomeSeenKey).map((v) => v == 'true');
  Future<bool> getWelcomeSeen() async => await _get(_welcomeSeenKey) == 'true';
  Future<void> setWelcomeSeen() => _set(_welcomeSeenKey, 'true');

  // ---- first-run checklist ----
  /// True once the user closed the "Get set up" card on Home.
  Stream<bool> watchSetupHidden() =>
      _watch(_setupHiddenKey).map((v) => v == 'true');
  Future<bool> getSetupHidden() async => await _get(_setupHiddenKey) == 'true';
  Future<void> setSetupHidden(bool hidden) => _set(_setupHiddenKey, '$hidden');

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

  /// The automatic recovery check after finishing. On unless turned off.
  Stream<bool> watchRecoveryAfterRun() =>
      _watch(_afterRunKey).map((v) => v != 'false');
  Future<bool> getRecoveryAfterRun() async =>
      await _get(_afterRunKey) != 'false';
  Future<void> setRecoveryAfterRun(bool on) => _set(_afterRunKey, '$on');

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

  // ---- GhostLap ----
  static const _ghostOnKey = 'ghost_enabled';
  static const _ghostChoiceKey = 'ghost_choice';
  static const _ghostIntervalKey = 'ghost_interval_m';
  static const _ghostGapKey = 'ghost_say_gap';
  static const _ghostHrKey = 'ghost_say_hr';
  static const _ghostNextRunKey = 'ghost_next_run';

  Future<GhostSettings> _readGhost() async => GhostSettings(
    enabled: await _get(_ghostOnKey) != 'false',
    raceBest: await _get(_ghostChoiceKey) != 'last',
    intervalM: int.tryParse(await _get(_ghostIntervalKey) ?? '') ?? 500,
    sayGap: await _get(_ghostGapKey) != 'false',
    sayHr: await _get(_ghostHrKey) != 'false',
    nextRunId: await _get(_ghostNextRunKey),
  );

  Future<GhostSettings> getGhostSettings() => _readGhost();
  Stream<GhostSettings> watchGhostSettings() =>
      _db.select(_db.appSettings).watch().asyncMap((_) => _readGhost());

  Future<void> setGhostEnabled(bool on) => _set(_ghostOnKey, '$on');
  Future<void> setGhostRaceBest(bool best) =>
      _set(_ghostChoiceKey, best ? 'best' : 'last');
  Future<void> setGhostInterval(int m) => _set(_ghostIntervalKey, '$m');
  Future<void> setGhostSayGap(bool on) => _set(_ghostGapKey, '$on');
  Future<void> setGhostSayHr(bool on) => _set(_ghostHrKey, '$on');

  /// Race this specific run next time (cleared once a run starts).
  Future<void> setGhostNextRun(String? runId) =>
      runId == null ? _remove(_ghostNextRunKey) : _set(_ghostNextRunKey, runId);
}

/// GhostLap preferences.
class GhostSettings {
  const GhostSettings({
    this.enabled = true,
    this.raceBest = true,
    this.intervalM = 500,
    this.sayGap = true,
    this.sayHr = true,
    this.nextRunId,
  });

  final bool enabled;

  /// Race the fastest previous run (true) or the most recent (false).
  final bool raceBest;
  final int intervalM;
  final bool sayGap;
  final bool sayHr;

  /// A specific run the user picked to race next.
  final String? nextRunId;
}
