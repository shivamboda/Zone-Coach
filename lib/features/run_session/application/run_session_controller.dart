// Private fields are set from named constructor parameters for readability.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/activity.dart';
import '../../../sensors/audio/announcement_queue.dart';
import '../../../sensors/audio/cue_log.dart';
import '../../../sensors/heart_rate/heart_rate_provider.dart';
import '../../../sensors/location/location_fix.dart';
import '../../../sensors/location/location_source.dart';
import '../../settings/data/settings_repository.dart';
import '../data/run_recorder.dart';
import '../domain/run_tracker.dart';
import '../domain/spoken.dart';
import '../../recovery/domain/recovery_phrases.dart';
import '../../recovery/domain/recovery_test.dart';
import '../../zone_coach/domain/coach_phrases.dart';
import '../../zone_coach/domain/hr_zones.dart';
import '../../zone_coach/domain/zone_coach.dart';
import '../../ghostlap/data/route_repository.dart';
import '../../ghostlap/domain/ghost.dart';
import '../../ghostlap/domain/ghost_phrases.dart';
import '../../ghostlap/domain/route_geometry.dart';
import '../../../core/utils/formatters.dart';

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
    this.zones,
    this.recovery,
    this.ghost,
    this.indoor = false,
    this.machine,
  });

  final RunPhase phase;

  /// Indoor session: no GPS, distance is entered at the end.
  final bool indoor;

  /// The indoor machine (null outdoors).
  final IndoorMachine? machine;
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

  /// The runner's zones (for showing bpm ranges), or null if not set up.
  final HrZones? zones;

  /// The recovery test in progress, if any.
  final RecoveryLive? recovery;

  /// The ghost being raced, if any.
  final GhostLive? ghost;

  bool get isActive => phase == RunPhase.running || phase == RunPhase.paused;
}

/// Live view of a running recovery test.
@immutable
class RecoveryLive {
  const RecoveryLive({
    required this.mode,
    required this.elapsed,
    required this.startHr,
    this.currentHr,
    this.hr60,
  });

  final RecoveryMode mode;
  final Duration elapsed;
  final int startHr;
  final int? currentHr;
  final int? hr60;
}

/// Live view of the GhostLap race.
@immutable
class GhostLive {
  const GhostLive({required this.label, this.gapSeconds, this.gapMetres});

  /// e.g. "Tue 24 Nov".
  final String label;

  /// Positive = ahead of the ghost.
  final int? gapSeconds;
  final int? gapMetres;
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
    RouteRepository? routes,
    DateTime Function()? clock,
    PeriodicTimerFactory? timerFactory,
    this.saveEvery = 5,
    this.keepCueLog = false,
  }) : _location = location,
       _recorder = recorder,
       _settings = settings,
       _voice = voice,
       _hrFactory = heartRateFactory,
       _routes = routes,
       _clock = clock ?? DateTime.now,
       _timerFactory = timerFactory ?? Timer.periodic {
    announcer = AnnouncementQueue(voice, clock: _clock);
  }

  final LocationSource _location;
  final RunRecorder _recorder;
  final SettingsRepository _settings;
  final VoiceOutput _voice;
  final HeartRateFactory _hrFactory;
  final RouteRepository? _routes;
  final DateTime Function() _clock;
  final PeriodicTimerFactory _timerFactory;

  /// Ticks (seconds) between database saves.
  final int saveEvery;

  /// Write a [CueLog] for each run (off in tests: it needs real storage).
  final bool keepCueLog;
  CueLog? _cueLog;
  DateTime? _startedAt;

  final _log = Logger('RunSession');
  late final AnnouncementQueue announcer;
  final state = ValueNotifier(const LiveRunState());

  RunTracker? _tracker;
  HeartRateProvider? _hr;
  HrZones? _zones;
  ZoneCoach? _coach;
  RecoveryTest? _recovery;

  // GhostLap
  GhostSettings _ghostSettings = const GhostSettings();
  GhostRacer? _racer;
  String? _ghostLabel;

  /// Distance at which to look for a known route next (null = stop looking).
  double? _ghostDetectAtM;
  bool _ghostDetecting = false;

  /// The course of the ghost being raced and the route it belongs to.
  List<LatLon> _ghostPath = const [];
  String? _ghostRouteId;

  /// Routes the runner turned out not to be on.
  final _ghostRejected = <String>{};
  double _ghostCheckedAtM = 0;
  final _path = <LatLon>[];
  int _intervalHrSum = 0;
  int _intervalHrCount = 0;
  bool _saidOneMinute = false;

  /// The last 30 s of heart-rate readings (recovery test start HR).
  final _recentHr = <(DateTime, int)>[];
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
  bool _indoor = false;
  IndoorMachine? _machine;

  /// An elliptical or bike session: say "workout", not "run".
  bool get _isWorkout => !(_machine?.isRunning ?? true);

  // ---------------------------------------------------------------- start

  /// [askNotifications] is run once location is sorted out. Android shows
  /// one permission dialog at a time and cancels a second request made while
  /// the first is open, so the two must never overlap (on a fresh install
  /// that left Start waiting forever).
  Future<StartProblem> start({
    Future<void> Function()? askNotifications,
  }) async {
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

    if (askNotifications != null) {
      try {
        await askNotifications();
      } catch (e) {
        // Not fatal: recording works without the visible notification.
        _log.warning('Notification permission: $e');
      }
    }

    announcer.enabled = await _settings.getVoiceEnabled();
    unawaited(_voice.init());

    _indoor = await _settings.getIndoor();
    _machine = _indoor ? await _settings.getMachine() : null;
    final now = _clock();
    final runId = await _recorder.createRun(
      now,
      indoor: _indoor,
      machine: _machine,
    );
    _startedAt = now;
    _cueLog = keepCueLog ? await CueLog.open(runId) : null;
    announcer.onLog = _cueLog == null ? null : _cue;
    _cue(
      'start     ${_machine?.name ?? 'outdoor'}'
      '${announcer.enabled ? '' : ', voice off'}',
    );
    _tracker = RunTracker(
      startedAt: now,
      // On a treadmill you don't move across the ground: never auto-pause.
      autoPauseEnabled: !_indoor && await _settings.getAutoPause(),
    );
    _ticks = 0;
    _gpsSeq = 0;
    _hrSeq = 0;
    _hrWasLive = false;
    _gpsWasGood = false;
    _announcedHrNone = false;
    _announcedHrLost = false;
    _announcedGpsLost = false;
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

    _gpsSub = _indoor
        ? _location.keepAlive().listen(
            (_) {},
            onError: (Object e) => _log.warning('Keep-alive error: $e'),
          )
        : _location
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
      indoor: _indoor,
      machine: _machine,
    );
    announcer.add(
      Announcement.of(
        Spoken.fixed(_isWorkout ? 'workout_started' : 'run_started'),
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
    // GhostLap: a run picked by the user is raced from the start; otherwise
    // the route is auto-detected after 300 m.
    _ghostSettings = await _settings.getGhostSettings();
    _racer = null;
    _ghostLabel = null;
    _ghostDetectAtM = ghostFirstLookM;
    _ghostDetecting = false;
    _ghostPath = const [];
    _ghostRouteId = null;
    _ghostRejected.clear();
    _ghostCheckedAtM = 0;
    _path.clear();
    _intervalHrSum = 0;
    _intervalHrCount = 0;
    final picked = _ghostSettings.nextRunId;
    // No route on a treadmill: keep a picked ghost for the next outdoor run.
    if (picked != null && !_indoor) {
      await _settings.setGhostNextRun(null);
      if (_ghostSettings.enabled) {
        _ghostDetectAtM = null;
        unawaited(_loadGhostRun(picked, isBest: false));
      }
    }
    _log.info('Run $runId started');
    return StartProblem.none;
  }

  // --------------------------------------------------------------- inputs

  void _onFix(LocationFix fix) {
    if (_checkingAfterRun) {
      _trackCheckMovement(fix);
      return;
    }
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
    if (decision.accepted && state.value.phase == RunPhase.running) {
      _path.add((fix.latitude, fix.longitude));
      _updateGhost(t, fix.timestamp);
    }
    _publishFromTracker(lastSplit: split);
  }

  // -------------------------------------------------------------- GhostLap

  void _updateGhost(RunTracker t, DateTime at) {
    final g = _ghostSettings;
    if (!g.enabled || _routes == null) return;
    final racer = _racer;
    if (racer == null) {
      final lookAt = _ghostDetectAtM;
      if (lookAt != null && !_ghostDetecting && t.distanceM >= lookAt) {
        unawaited(_autoDetectGhost(t.distanceM));
      }
      return;
    }
    if (_leftGhostRoute(t, racer)) {
      _stopGhost(t);
      return;
    }
    final elapsed = at.difference(t.startedAt);
    final c = racer.update(
      distanceM: t.distanceM,
      elapsed: elapsed,
      avgHrLastInterval: _intervalHrCount == 0
          ? null
          : (_intervalHrSum / _intervalHrCount).round(),
    );
    if (c != null) {
      _intervalHrSum = 0;
      _intervalHrCount = 0;
      if (g.sayGap || g.sayHr) {
        announcer.add(
          Announcement.of(
            GhostPhrases.comparison(
              c,
              includeGap: g.sayGap,
              includeHr: g.sayHr,
            ),
            key: 'ghost',
          ),
        );
      }
    }
    if (racer.checkBeatGhost(distanceM: t.distanceM, elapsed: elapsed)) {
      announcer.add(
        Announcement.of(GhostPhrases.pb(), priority: AnnouncementPriority.high),
      );
    }
  }

  /// The first look for a known route, and how often to look again while
  /// several still fit (routes from your front door often start the same).
  static const ghostFirstLookM = 300.0;
  static const ghostLookEveryM = 200.0;

  /// Still several after this: race the most recently run one. If that turns
  /// out wrong, [_leftGhostRoute] stops it.
  static const ghostDecideByM = 1100.0;

  Future<void> _autoDetectGhost(double distanceM) async {
    final routes = _routes;
    if (routes == null) return;
    _ghostDetecting = true;
    final runId = _runId;
    try {
      final fits = await routes.matchingRoutes(
        List.of(_path),
        except: _ghostRejected,
      );
      if (_racer != null || !state.value.isActive || _runId != runId) return;
      if (fits.length > 1 && distanceM < ghostDecideByM) {
        _ghostDetectAtM = distanceM + ghostLookEveryM;
        return;
      }
      _ghostDetectAtM = null;
      if (fits.isEmpty) return;
      final choice = _ghostSettings.raceBest
          ? GhostChoice.best
          : GhostChoice.last;
      final run = await routes.ghostRun(fits.first, choice);
      if (run == null || run.id == _runId) return;
      await _loadGhostRun(run.id, isBest: _ghostSettings.raceBest);
    } catch (e, st) {
      _ghostDetectAtM = null;
      _log.warning('Ghost auto-detect failed', e, st);
    } finally {
      _ghostDetecting = false;
    }
  }

  /// True once the last 300 m were almost entirely off the ghost's course.
  /// A short detour or a cut corner doesn't count.
  bool _leftGhostRoute(RunTracker t, GhostRacer racer) {
    if (_ghostPath.length < 2 ||
        t.distanceM < ghostFirstLookM ||
        t.distanceM - _ghostCheckedAtM < 100 ||
        // Past the ghost's finish there is no course left to follow.
        t.distanceM >= racer.ghost.totalDistanceM) {
      return false;
    }
    _ghostCheckedAtM = t.distanceM;
    return overlapFraction(tailOf(_path, 300), _ghostPath) < 0.2;
  }

  /// Stops the race and looks for the route the runner is really on.
  void _stopGhost(RunTracker t) {
    final route = _ghostRouteId;
    if (route != null) _ghostRejected.add(route);
    _racer = null;
    _ghostLabel = null;
    _ghostPath = const [];
    _ghostRouteId = null;
    _ghostDetectAtM = t.distanceM;
    _cue('ghost     stopped: different route');
    announcer.add(
      Announcement.of(
        GhostPhrases.stopped(),
        key: 'ghost',
        priority: AnnouncementPriority.high,
      ),
    );
    _publishFromTracker();
  }

  Future<void> _loadGhostRun(String runId, {required bool isBest}) async {
    final routes = _routes;
    if (routes == null) return;
    final ghost = await routes.loadGhost(runId);
    final run = await routes.getRun(runId);
    final path = await routes.runPath(runId);
    if (ghost == null || run == null || !state.value.isActive) return;
    _racer = GhostRacer(
      ghost: ghost,
      intervalM: _ghostSettings.intervalM.toDouble(),
      // Joined partway: the first update is at the next mark, not a past one.
      startedAtM: _tracker?.distanceM ?? 0,
    );
    _ghostPath = path;
    _ghostRouteId = run.routeId;
    _ghostLabel = Fmt.shortDate(run.startedAt);
    announcer.add(
      Announcement.of(
        GhostPhrases.racing(
          ghostDate: run.startedAt,
          now: _clock(),
          isBest: isBest,
        ),
        priority: AnnouncementPriority.high,
      ),
    );
    _publishFromTracker();
  }

  void _onHr(HrSample s) {
    final t = _tracker;
    final runId = _runId;
    if (t == null || runId == null) return;
    if (_checkingAfterRun) {
      // Recovery check after Finish: kept with the run's readings (for the
      // test's chart), but not in the run's totals.
      t.addHr(s);
      _recovery?.addSample(s.bpm, s.timestamp);
      _hrBuffer.add(
        HrSamplesCompanion.insert(
          runId: runId,
          seq: _hrSeq++,
          timestamp: s.timestamp,
          bpm: s.bpm,
          source: s.source,
        ),
      );
      return;
    }
    if (state.value.phase != RunPhase.running) return;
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
    _intervalHrSum += s.bpm;
    _intervalHrCount++;
    _recentHr.add((s.timestamp, s.bpm));
    final cutoff = s.timestamp.subtract(const Duration(seconds: 30));
    _recentHr.removeWhere((r) => r.$1.isBefore(cutoff));
    _recovery?.addSample(s.bpm, s.timestamp);

    final coach = _coach;
    if (coach != null) {
      final events = coach.addSample(
        s.bpm,
        s.timestamp,
        // Heart rate is *meant* to fall during a recovery test or while
        // standing at a light: no zone cues.
        moving: _recovery == null && !_isStandingStill(t),
      );
      for (final e in events) {
        _cue(
          'coach     ${CoachPhrases.forEvent(e).text} '
          '(smoothed ${coach.smoothedBpm?.round()})',
        );
        announcer.add(
          Announcement.of(
            CoachPhrases.forEvent(e),
            // Zone cues replace each other while waiting, so the runner
            // never hears an outdated one.
            key: 'zone',
            priority: e is AboveZone || e is TryWalking
                ? AnnouncementPriority.high
                : AnnouncementPriority.normal,
          ),
        );
      }
    }
  }

  /// Only when GPS is good enough to know: indoors there is none, and a
  /// runner in a tunnel is still running.
  bool _isStandingStill(RunTracker t) =>
      !_indoor && t.isStopped && t.gpsQuality(_clock()) == GpsQuality.good;

  /// Called once a second by the timer (and directly by tests).
  void tick() {
    final t = _tracker;
    if (t == null) return;
    if (_checkingAfterRun) {
      _advanceRecovery(_clock());
      _publishFromTracker();
      return;
    }
    if (!state.value.isActive) return;
    final now = _clock();
    t.tick(now);
    _ticks++;
    _announceStatusChanges(t, now);
    _advanceRecovery(now);
    _publishFromTracker();
    if (_ticks % saveEvery == 0) unawaited(_save());
  }

  // ------------------------------------------------------ recovery test

  /// Starts a heart-rate recovery test (see [RecoveryTest] for the method).
  /// Returns false if there's no recent heart-rate reading to start from.
  bool startRecovery(RecoveryMode mode) {
    if (state.value.phase != RunPhase.running || _recovery != null) {
      return false;
    }
    final test = RecoveryTest(
      startedAt: _clock(),
      mode: mode,
      recentSamples: List.of(_recentHr),
    );
    if (!test.canStart) {
      announcer.add(
        Announcement.of(
          RecoveryPhrases.noHeartRate(),
          priority: AnnouncementPriority.high,
        ),
      );
      return false;
    }
    _recovery = test;
    _saidOneMinute = false;
    // Standing or walking to recover is not part of the run: hold the run
    // clock (moving time, distance, average HR) for the test. Heart rate is
    // still recorded. When the test ends the run is left paused.
    _tracker?.pause(_clock());
    _cue('recovery  started (${mode.name}), run clock held');
    announcer.add(
      Announcement.of(
        RecoveryPhrases.started(mode, walking: !_isWorkout),
        priority: AnnouncementPriority.high,
      ),
    );
    _publishFromTracker();
    return true;
  }

  /// Whether the target zone can be changed now: a sensor and zones are
  /// known and no recovery test is running.
  bool get canChangeZone =>
      state.value.isActive &&
      _hr != null &&
      _zones != null &&
      _recovery == null;

  /// Changes the target zone mid-run (0 turns the coach off). Applies to
  /// this run only; the default zone in Settings is left as it is.
  void changeTargetZone(int zone) {
    if (!canChangeZone || zone < 0 || zone > 5) return;
    if (zone == (_coach?.targetZone ?? 0)) return;
    _coach = zone == 0
        ? null
        : ZoneCoach(
            zones: _zones!,
            targetZone: zone,
            // Keep the original start, so warm-up isn't restarted.
            startedAt: _startedAt ?? _clock(),
          );
    _cue('zone      target changed to ${zone == 0 ? 'off' : 'zone $zone'}');
    announcer.add(
      Announcement.of(
        zone == 0 ? Spoken.fixed('coach_off') : CoachPhrases.changed(zone),
        key: 'zone',
        priority: AnnouncementPriority.high,
      ),
    );
    _publishFromTracker();
  }

  void cancelRecovery({bool announce = true}) {
    if (_recovery == null) return;
    _recovery = null;
    if (_checkingAfterRun) unawaited(_endAfterRunCheck());
    // Back to the run: the clock runs again.
    if (state.value.phase == RunPhase.running) _tracker?.resume(_clock());
    _cue('recovery  cancelled');
    if (announce) {
      announcer.add(
        Announcement.of(
          RecoveryPhrases.cancelled(),
          priority: AnnouncementPriority.high,
        ),
      );
    }
    _publishFromTracker();
  }

  void _advanceRecovery(DateTime now) {
    final test = _recovery;
    if (test == null) return;
    if (!_saidOneMinute && test.isMarkDue(RecoveryTest.firstMark, now)) {
      _saidOneMinute = true;
      announcer.add(
        Announcement.of(
          RecoveryPhrases.oneMinute(test.hr60),
          priority: AnnouncementPriority.high,
        ),
      );
    }
    if (!test.isFinished(now)) return;
    _recovery = null;
    if (_checkingAfterRun) {
      unawaited(_endAfterRunCheck());
    } else {
      // The test usually ends the run: stay paused (the clock was held for
      // the test) so the runner can Finish, or Resume to keep going.
      _publishFromTracker(phase: RunPhase.paused);
    }
    _cue('recovery  ${test.status.name}');
    final complete = test.status == RecoveryStatus.complete;
    unawaited(
      _recorder
          .saveRecovery(
            runId: _runId,
            startedAt: test.startedAt,
            mode: test.mode,
            status: test.status,
            startHr: test.startHr!,
            startZone: _zones?.zoneOf(test.startHr!),
            // Only outdoors: indoors the phone may sit on the machine.
            walked: test.mode == RecoveryMode.afterRun && !_indoor
                ? _checkMovedM >= walkedAwayM
                : null,
            hr60: test.hr60,
            hr120: test.hr120,
            source: _hrSource ?? HrSourceKind.ble,
          )
          .catchError((Object e) => _log.severe('Saving recovery: $e')),
    );
    announcer.add(
      Announcement.of(
        complete
            ? RecoveryPhrases.result(test.drop60!, test.drop120!)
            : test.rose
            ? RecoveryPhrases.rose()
            : RecoveryPhrases.incomplete(),
        priority: AnnouncementPriority.high,
      ),
    );
  }

  void _announceStatusChanges(RunTracker t, DateTime now) {
    if (state.value.phase != RunPhase.running) return;
    if (_hr != null) {
      _announceNoHeartRate(t, now);
      final live = !t.isHrStale(now);
      if (live && !_hrWasLive && t.lastHr != null && _ticks > 1) {
        // Only say "back" if we previously announced it was lost.
        if (_announcedHrLost) {
          announcer.add(Announcement.of(Spoken.fixed('hr_back'), key: 'hr'));
        } else if (_announcedHrNone) {
          announcer.add(Announcement.of(Spoken.fixed('hr_found'), key: 'hr'));
        }
        _announcedHrLost = false;
        _announcedHrNone = false;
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
    if (_indoor) return;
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

  /// Says so when a session never gets a heart rate. Without this the
  /// runner hears "Zone coach is on" and then nothing at all.
  void _announceNoHeartRate(RunTracker t, DateTime now) {
    if (_announcedHrNone || t.lastHr != null) return;
    final bluetoothOff = _hr?.state.problem == SensorProblem.bluetoothOff;
    // Connecting normally takes up to half a minute. Bluetooth being off
    // won't fix itself, so that is said early.
    if (now.difference(t.startedAt) <
        (bluetoothOff ? const Duration(seconds: 5) : noHrAfter)) {
      return;
    }
    _announcedHrNone = true;
    announcer.add(
      Announcement.of(
        Spoken.fixed(bluetoothOff ? 'hr_bluetooth_off' : 'hr_none'),
        key: 'hr',
        priority: AnnouncementPriority.high,
      ),
    );
  }

  /// No reading this long after the start: tell the runner.
  static const noHrAfter = Duration(seconds: 45);

  bool _announcedHrNone = false;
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
    _coach?.hold(_clock());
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
    // A recovery test cut short by finishing the run isn't saved.
    cancelRecovery(announce: false);
    final check = await _afterRunCheck(t, now);
    if (check == null) await _teardownStreams();
    await _save();
    await _recorder.complete(runId, now);
    // Group the run with earlier runs on the same course (for GhostLap).
    final routes = _routes;
    if (routes != null) {
      unawaited(
        routes.assignRoute(runId).catchError((Object e) {
          _log.warning('Route matching failed: $e');
          return null;
        }),
      );
    }
    _publishFromTracker(phase: RunPhase.finished);
    announcer.add(
      Announcement.of(
        Spoken.finishUtterance(
          metres: t.distanceM,
          moving: t.movingTime,
          withDistance: !_indoor,
          workout: _isWorkout,
        ),
        priority: AnnouncementPriority.high,
      ),
    );
    if (check != null) {
      // Heart rate keeps coming in; the run's totals are already final.
      t.pause(now);
      _checkingAfterRun = true;
      _recovery = check;
      _checkAnchor = null;
      _checkMovedM = 0;
      _saidOneMinute = false;
      _cue('recovery  check after finishing');
      announcer.add(
        Announcement.of(
          RecoveryPhrases.started(RecoveryMode.afterRun),
          priority: AnnouncementPriority.high,
        ),
      );
      _publishFromTracker();
    }
    _log.info('Run $runId finished: ${t.distanceM.round()} m');
    return runId;
  }

  /// True from Finish until the after-run recovery check ends.
  bool _checkingAfterRun = false;

  /// Where the runner was at the first good fix of the check, and the
  /// furthest they've been from it since (outdoors only).
  LocationFix? _checkAnchor;
  double _checkMovedM = 0;

  /// Further than this from the start of the check means they walked.
  /// Walking for 2 minutes covers ~150 m; standing GPS rarely drifts this far
  /// with a good fix.
  static const walkedAwayM = 40.0;

  /// Fixes less accurate than this are ignored for the walk check.
  static const checkFixAccuracyM = 20.0;

  void _trackCheckMovement(LocationFix fix) {
    final test = _recovery;
    if (test == null || fix.accuracyM > checkFixAccuracyM) return;
    if (fix.timestamp.difference(test.startedAt) > RecoveryTest.secondMark) {
      return;
    }
    final a = _checkAnchor;
    if (a == null) {
      _checkAnchor = fix;
      return;
    }
    final d = haversineM(a.latitude, a.longitude, fix.latitude, fix.longitude);
    if (d > _checkMovedM) _checkMovedM = d;
  }

  /// The recovery check to run after finishing, or null: only after a real
  /// effort (heart rate in zone 3 or above), with a live sensor, and if the
  /// runner hasn't turned it off.
  Future<RecoveryTest?> _afterRunCheck(RunTracker t, DateTime now) async {
    final zones = _zones;
    if (_hr == null || zones == null || t.isHrStale(now)) return null;
    if (t.movingTime < afterRunMinMoving) return null;
    if (!await _settings.getRecoveryAfterRun()) return null;
    final test = RecoveryTest(
      startedAt: now,
      mode: RecoveryMode.afterRun,
      recentSamples: List.of(_recentHr),
    );
    if (!test.canStart || zones.zoneOf(test.startHr!) < 3) return null;
    return test;
  }

  /// Sessions shorter than this get no recovery check.
  static const afterRunMinMoving = Duration(minutes: 3);

  Future<void> _endAfterRunCheck() async {
    if (!_checkingAfterRun) return;
    _checkingAfterRun = false;
    await _teardownStreams();
    final runId = _runId;
    final hr = List.of(_hrBuffer);
    _hrBuffer.clear();
    if (runId != null && hr.isNotEmpty) {
      try {
        await _recorder.appendHr(hr);
      } catch (e, st) {
        _log.severe('Saving recovery check readings failed', e, st);
      }
    }
    _publishFromTracker();
  }

  /// Deletes the run just finished (from the summary screen).
  Future<void> discardFinished() async {
    final runId = _runId;
    if (runId == null || state.value.phase != RunPhase.finished) return;
    cancelRecovery(announce: false);
    await _recorder.delete(runId);
    reset();
  }

  /// Back to idle, ready for the next run.
  void reset() {
    if (state.value.isActive) return;
    // Leaving the summary before the check is done: it's cancelled.
    if (_checkingAfterRun) cancelRecovery();
    _tracker = null;
    state.value = const LiveRunState();
  }

  // ------------------------------------------------------------ internals

  /// One line in the run's cue log: run time, latest heart rate, event.
  void _cue(String line) {
    final log = _cueLog;
    final start = _startedAt;
    if (log == null || start == null) return;
    final t = _clock().difference(start).inSeconds;
    final mmss =
        '${(t ~/ 60).toString().padLeft(2, '0')}:'
        '${(t % 60).toString().padLeft(2, '0')}';
    final hr = _tracker?.lastHr?.bpm;
    log.write('$mmss  hr ${hr?.toString().padLeft(3) ?? '  -'}  $line');
  }

  Future<void> _save() {
    final t = _tracker;
    final runId = _runId;
    // Once finished, the row is final (a treadmill distance may have been
    // typed in since): never overwrite it with tracker totals.
    if (t == null || runId == null || state.value.phase == RunPhase.finished) {
      return _saving;
    }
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
      targetZone: _coach?.targetZone,
      currentZone: stale
          ? null
          : (_coach?.currentZone ??
                (t.lastHr == null ? null : _zones?.zoneOf(t.lastHr!.bpm))),
      zoneStatus: stale
          ? ZoneStatus.unknown
          : (_coach?.status ?? ZoneStatus.unknown),
      zones: _zones,
      indoor: prev.indoor,
      machine: prev.machine,
      ghost: _ghostLabel == null
          ? null
          : GhostLive(
              label: _ghostLabel!,
              gapSeconds: _racer?.latest?.gapSeconds,
              gapMetres: _racer?.latest?.gapMetres,
            ),
      recovery: _recovery == null
          ? null
          : RecoveryLive(
              mode: _recovery!.mode,
              elapsed: _recovery!.elapsed(now),
              startHr: _recovery!.startHr!,
              currentHr: stale ? null : _recovery!.latestBpm,
              hr60: _recovery!.hr60,
            ),
    );
  }

  Future<void> dispose() async {
    await _teardownStreams();
    await _save();
    state.dispose();
  }
}
