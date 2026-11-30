// Private fields are set from named constructor parameters for readability.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../core/database/app_database.dart';
import '../../../sensors/audio/announcement_queue.dart';
import '../../../sensors/heart_rate/heart_rate_provider.dart';
import '../../../sensors/location/location_fix.dart';
import '../../../sensors/location/location_source.dart';
import '../../settings/data/settings_repository.dart';
import '../data/run_recorder.dart';
import '../domain/run_tracker.dart';
import '../domain/spoken.dart';
import '../../zone_coach/domain/coach_phrases.dart';
import '../../zone_coach/domain/hr_zones.dart';
import '../../zone_coach/domain/zone_coach.dart';

enum RunPhase { idle, starting, running, paused, finished }

/// Why a run could not start.
enum StartProblem { none, locationServiceOff, locationDenied, locationBlocked }

/// Snapshot of a run for the UI. Immutable; a new one is published on every
/// tick (about once a second) or sensor event.
@immutable
class LiveRunState {
  const LiveRunState({
    this.phase = RunPhase.idle,
    this.runId,
    this.distanceM = 0,
    this.movingTime = Duration.zero,
    this.elapsed = Duration.zero,
    this.currentPace,
    this.avgPace,
    this.hrBpm,
    this.hrStale = true,
    this.hrSource,
    this.sensor = SensorState.idle,
    this.hasSensor = false,
    this.gps = GpsQuality.searching,
    this.gpsAccuracyM,
    this.autoPaused = false,
    this.lastSplit,
    this.targetZone,
    this.currentZone,
    this.zoneStatus = ZoneStatus.unknown,
  });

  final RunPhase phase;
  final String? runId;
  final double distanceM;
  final Duration movingTime;
  final Duration elapsed;
  final double? currentPace;
  final double? avgPace;
  final int? hrBpm;
  final bool hrStale;
  final HrSourceKind? hrSource;
  final SensorState sensor;
  final bool hasSensor;
  final GpsQuality gps;
  final double? gpsAccuracyM;
  final bool autoPaused;
  final Split? lastSplit;

  /// Zone Coach target (1–5), or null when coaching is off.
  final int? targetZone;

  /// Zone of the current (smoothed) heart rate, 0–5, or null if unknown.
  final int? currentZone;
  final ZoneStatus zoneStatus;

  bool get isActive => phase == RunPhase.running || phase == RunPhase.paused;
}

typedef HeartRateFactory = HeartRateProvider? Function(SavedSensor? sensor);
typedef PeriodicTimerFactory = Timer Function(
  Duration period,
  void Function(Timer) callback,
);

/// Runs one recording session from Start to Stop.
///
/// Responsibilities:
/// * wire GPS, heart rate and voice together via [RunTracker];
/// * save samples and totals to the database every [saveEvery] so a crash
///   loses at most a few seconds;
/// * speak splits and honest sensor-status changes;
/// * publish [state] for the UI.
///
/// All device access goes through interfaces, so the whole lifecycle is
/// tested with fakes (see test/features/run_session).
class RunSessionController {
  RunSessionController({
    required LocationSource location,
    required RunRecorder recorder,
    required SettingsRepository settings,
    required VoiceOutput voice,
    required HeartRateFactory heartRateFactory,
    DateTime Function()? clock,
    PeriodicTimerFactory? timerFactory,
    this.saveEvery = 5,
  }) : _location = location,
       _recorder = recorder,
       _settings = settings,
       _voice = voice,
       _hrFactory = heartRateFactory,
       _clock = clock ?? DateTime.now,
       _timerFactory = timerFactory ?? Timer.periodic {
    announcer = AnnouncementQueue(voice, clock: _clock);
  }

  final LocationSource _location;
  final RunRecorder _recorder;
  final SettingsRepository _settings;
  final VoiceOutput _voice;
  final HeartRateFactory _hrFactory;
  final DateTime Function() _clock;
  final PeriodicTimerFactory _timerFactory;

  /// Ticks (seconds) between database saves.
  final int saveEvery;

  final _log = Logger('RunSession');
  late final AnnouncementQueue announcer;
  final state = ValueNotifier(const LiveRunState());

  RunTracker? _tracker;
  HeartRateProvider? _hr;
  HrZones? _zones;
  ZoneCoach? _coach;
  StreamSubscription<LocationFix>? _gpsSub;
  StreamSubscription<HrSample>? _hrSub;
  StreamSubscription<SensorState>? _hrStateSub;
  Timer? _timer;
  int _ticks = 0;

  final _gpsBuffer = <GpsPointsCompanion>[];
  final _hrBuffer = <HrSamplesCompanion>[];
  int _gpsSeq = 0;
  int _hrSeq = 0;
  Future<void> _saving = Future.value();

  // Status-change memory for announcements.
  bool _hrWasLive = false;
  bool _gpsWasGood = false;
  HrSourceKind? _hrSource;

  String? get _runId => state.value.runId;

  // ---------------------------------------------------------------- start

  Future<StartProblem> start() async {
    if (state.value.phase != RunPhase.idle) return StartProblem.none;
    _publish(phase: RunPhase.starting);

    final readiness = await _location.check(request: true);
    if (readiness != LocationReadiness.ready) {
      _publish(phase: RunPhase.idle);
      return switch (readiness) {
        LocationReadiness.serviceDisabled => StartProblem.locationServiceOff,
        LocationReadiness.deniedForever => StartProblem.locationBlocked,
        _ => StartProblem.locationDenied,
      };
    }

    announcer.enabled = await _settings.getVoiceEnabled();
    unawaited(_voice.init());

    final now = _clock();
    final runId = await _recorder.createRun(now);
    _tracker = RunTracker(
      startedAt: now,
      autoPauseEnabled: await _settings.getAutoPause(),
    );
    _ticks = 0;
    _gpsSeq = 0;
    _hrSeq = 0;
    _hrWasLive = false;
    _gpsWasGood = false;
    _hrSource = null;

    final sensor = await _settings.getSensor();
    _hr = _hrFactory(sensor);
    final zoneSettings = await _settings.getZoneSettings();
    _zones = zoneSettings.zones;
    _coach = zoneSettings.coachOn && _hr != null
        ? ZoneCoach(
            zones: _zones!,
            targetZone: zoneSettings.targetZone,
            startedAt: now,
          )
        : null;
    if (_hr != null) {
      _hrSub = _hr!.samples.listen(_onHr);
      _hrStateSub = _hr!.states.listen((_) => _publishFromTracker());
      unawaited(
        _hr!.start().catchError((Object e) => _log.warning('HR start: $e')),
      );
    }

    _gpsSub = _location
        .track(background: true)
        .listen(
          _onFix,
          onError: (Object e) => _log.warning('GPS stream error: $e'),
        );
    _timer = _timerFactory(const Duration(seconds: 1), (_) => tick());

    state.value = LiveRunState(
      phase: RunPhase.running,
      runId: runId,
      hasSensor: _hr != null,
      sensor: _hr?.state ?? SensorState.idle,
      targetZone: _coach?.targetZone,
    );
    announcer.add(
      Announcement.of(
        Spoken.fixed('run_started'),
        priority: AnnouncementPriority.high,
      ),
    );
    if (_hr == null) {
      announcer.add(
        Announcement.of(
          Spoken.fixed('no_sensor'),
          priority: AnnouncementPriority.high,
        ),
      );
    }
    if (_coach != null) {
      announcer.add(
        Announcement.of(
          CoachPhrases.start(_coach!.targetZone),
          priority: AnnouncementPriority.high,
        ),
      );
    }
    _log.info('Run $runId started');
    return StartProblem.none;
  }

  // --------------------------------------------------------------- inputs

  void _onFix(LocationFix fix) {
    final t = _tracker;
    final runId = _runId;
    if (t == null || runId == null || !state.value.isActive) return;
    final (decision, split) = t.addFix(fix);
    _gpsBuffer.add(
      GpsPointsCompanion.insert(
        runId: runId,
        seq: _gpsSeq++,
        timestamp: fix.timestamp,
        latitude: fix.latitude,
        longitude: fix.longitude,
        accuracyM: fix.accuracyM,
        altitudeM: Value(fix.altitudeM),
        speedMps: Value(fix.speedMps),
        distanceM: t.distanceM,
        accepted: decision.accepted,
      ),
    );
    if (split != null) {
      announcer.add(
        Announcement.of(
          Spoken.splitUtterance(
            km: split.index,
            duration: split.duration,
            avgHr: split.avgHr,
          ),
        ),
      );
    }
    _publishFromTracker(lastSplit: split);
  }

  void _onHr(HrSample s) {
    final t = _tracker;
    final runId = _runId;
    if (t == null || runId == null || state.value.phase != RunPhase.running) {
      return;
    }
    _hrSource ??= s.source;
    t.addHr(s);
    _hrBuffer.add(
      HrSamplesCompanion.insert(
        runId: runId,
        seq: _hrSeq++,
        timestamp: s.timestamp,
        bpm: s.bpm,
        source: s.source,
      ),
    );
    final coach = _coach;
    if (coach != null) {
      for (final e in coach.addSample(s.bpm, s.timestamp)) {
        announcer.add(
          Announcement.of(
            CoachPhrases.forEvent(e),
            // Zone cues replace each other while waiting, so the runner
            // never hears an outdated one.
            key: 'zone',
            priority: e is AboveZone
                ? AnnouncementPriority.high
                : AnnouncementPriority.normal,
          ),
        );
      }
    }
  }

  /// Called once a second by the timer (and directly by tests).
  void tick() {
    final t = _tracker;
    if (t == null || !state.value.isActive) return;
    final now = _clock();
    t.tick(now);
    _ticks++;
    _announceStatusChanges(t, now);
    _publishFromTracker();
    if (_ticks % saveEvery == 0) unawaited(_save());
  }

  void _announceStatusChanges(RunTracker t, DateTime now) {
    if (state.value.phase != RunPhase.running) return;
    if (_hr != null) {
      final live = !t.isHrStale(now);
      if (live && !_hrWasLive && t.lastHr != null && _ticks > 1) {
        // Only say "back" if we previously announced it was lost.
        if (_announcedHrLost) {
          announcer.add(Announcement.of(Spoken.fixed('hr_back'), key: 'hr'));
        }
        _announcedHrLost = false;
      } else if (!live && _hrWasLive) {
        announcer.add(
          Announcement.of(
            Spoken.fixed('hr_lost'),
            key: 'hr',
            priority: AnnouncementPriority.high,
          ),
        );
        _announcedHrLost = true;
      }
      _hrWasLive = live;
    }
    final gps = t.gpsQuality(now);
    final good = gps == GpsQuality.good;
    if (good && !_gpsWasGood && _announcedGpsLost) {
      announcer.add(Announcement.of(Spoken.fixed('gps_back'), key: 'gps'));
      _announcedGpsLost = false;
    } else if (gps == GpsQuality.lost && _gpsWasGood) {
      announcer.add(
        Announcement.of(
          Spoken.fixed('gps_lost'),
          key: 'gps',
          priority: AnnouncementPriority.high,
        ),
      );
      _announcedGpsLost = true;
    }
    if (good || gps == GpsQuality.lost) _gpsWasGood = good;
  }

  bool _announcedHrLost = false;
  bool _announcedGpsLost = false;

  // -------------------------------------------------------------- control

  Future<void> pause() async {
    final t = _tracker;
    if (t == null || state.value.phase != RunPhase.running) return;
    t.pause(_clock());
    _publishFromTracker(phase: RunPhase.paused);
    announcer.add(
      Announcement.of(
        Spoken.fixed('paused'),
        priority: AnnouncementPriority.high,
      ),
    );
    await _save();
  }

  void resume() {
    final t = _tracker;
    if (t == null || state.value.phase != RunPhase.paused) return;
    t.resume(_clock());
    _publishFromTracker(phase: RunPhase.running);
    announcer.add(
      Announcement.of(
        Spoken.fixed('resumed'),
        priority: AnnouncementPriority.high,
      ),
    );
  }

  /// Stops recording and saves the run as completed. Returns its id.
  Future<String?> stop() async {
    final t = _tracker;
    final runId = _runId;
    if (t == null || runId == null || !state.value.isActive) return null;
    final now = _clock();
    if (state.value.phase == RunPhase.running) t.tick(now);
    await _teardownStreams();
    await _save();
    await _recorder.complete(runId, now);
    _publishFromTracker(phase: RunPhase.finished);
    announcer.add(
      Announcement.of(
        Spoken.finishUtterance(metres: t.distanceM, moving: t.movingTime),
        priority: AnnouncementPriority.high,
      ),
    );
    _log.info('Run $runId finished: ${t.distanceM.round()} m');
    return runId;
  }

  /// Deletes the run just finished (from the summary screen).
  Future<void> discardFinished() async {
    final runId = _runId;
    if (runId == null || state.value.phase != RunPhase.finished) return;
    await _recorder.delete(runId);
    reset();
  }

  /// Back to idle, ready for the next run.
  void reset() {
    if (state.value.isActive) return;
    _tracker = null;
    state.value = const LiveRunState();
  }

  // ------------------------------------------------------------ internals

  Future<void> _save() {
    final t = _tracker;
    final runId = _runId;
    if (t == null || runId == null) return _saving;
    final gps = List.of(_gpsBuffer);
    final hr = List.of(_hrBuffer);
    _gpsBuffer.clear();
    _hrBuffer.clear();
    final aggregate = RunAggregate(
      distanceM: t.distanceM,
      movingTime: t.movingTime,
      elapsed: t.elapsed,
      avgHr: t.avgHr,
      maxHr: t.maxHr,
      hrSource: _hrSource,
    );
    // Saves run strictly one after another, in order.
    _saving = _saving.then((_) async {
      try {
        await _recorder.save(
          runId: runId,
          gps: gps,
          hr: hr,
          aggregate: aggregate,
        );
      } catch (e, st) {
        _log.severe('Saving run data failed', e, st);
      }
    });
    return _saving;
  }

  Future<void> _teardownStreams() async {
    _timer?.cancel();
    _timer = null;
    await _gpsSub?.cancel();
    await _hrSub?.cancel();
    await _hrStateSub?.cancel();
    _gpsSub = null;
    _hrSub = null;
    _hrStateSub = null;
    final hr = _hr;
    _hr = null;
    if (hr != null) {
      unawaited(
        hr.stop().catchError((Object e) => _log.warning('HR stop: $e')),
      );
    }
  }

  void _publish({required RunPhase phase}) {
    state.value = LiveRunState(phase: phase);
  }

  void _publishFromTracker({RunPhase? phase, Split? lastSplit}) {
    final t = _tracker;
    if (t == null) return;
    final now = _clock();
    final prev = state.value;
    final stale = t.isHrStale(now);
    state.value = LiveRunState(
      phase: phase ?? prev.phase,
      runId: prev.runId,
      distanceM: t.distanceM,
      movingTime: t.movingTime,
      elapsed: t.elapsed,
      currentPace: t.currentPaceSecPerKm,
      avgPace: t.avgPaceSecPerKm,
      hrBpm: t.lastHr?.bpm,
      hrStale: stale,
      hrSource: t.lastHr?.source,
      sensor: _hr?.state ?? prev.sensor,
      hasSensor: prev.hasSensor,
      gps: t.gpsQuality(now),
      gpsAccuracyM: t.lastFix?.accuracyM,
      autoPaused: t.isAutoPaused,
      lastSplit: lastSplit ?? prev.lastSplit,
      targetZone: prev.targetZone,
      currentZone: stale
          ? null
          : (_coach?.currentZone ??
                (t.lastHr == null ? null : _zones?.zoneOf(t.lastHr!.bpm))),
      zoneStatus: stale
          ? ZoneStatus.unknown
          : (_coach?.status ?? ZoneStatus.unknown),
    );
  }

  Future<void> dispose() async {
    await _teardownStreams();
    await _save();
    state.dispose();
  }
}
