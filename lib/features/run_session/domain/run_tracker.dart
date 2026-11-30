import '../../../sensors/heart_rate/heart_rate_provider.dart';
import '../../../sensors/location/gps_filter.dart';
import '../../../sensors/location/location_fix.dart';

/// A completed kilometre.
class Split {
  const Split({required this.index, required this.duration, this.avgHr});

  /// 1-based kilometre number.
  final int index;
  final Duration duration;
  final int? avgHr;
}

enum GpsQuality { searching, good, weak, lost }

/// Pure, clock-driven bookkeeping for one run. No timers, no plugins:
/// the caller feeds it GPS fixes, heart-rate samples and `tick`s, which
/// makes every rule here unit-testable with made-up timestamps.
class RunTracker {
  RunTracker({
    required this.startedAt,
    GpsFilter? filter,
    this.autoPauseEnabled = false,
    this.autoPauseAfter = const Duration(seconds: 30),
    this.stoppedAfter = const Duration(seconds: 10),
    this.paceWindow = const Duration(seconds: 30),
    this.hrStaleAfter = const Duration(seconds: 10),
    this.gpsLostAfter = const Duration(seconds: 20),
    this.movingSpeedMps = 0.5,
  }) : filter = filter ?? GpsFilter(),
       _lastTick = startedAt,
       _lastMovementAt = startedAt;

  final DateTime startedAt;
  final GpsFilter filter;

  /// Off by default: the clock keeps running through short stops (traffic
  /// lights, shoelaces). When on, moving time stops after [autoPauseAfter]
  /// standing still.
  final bool autoPauseEnabled;
  final Duration autoPauseAfter;

  /// Standing still this long hides the current pace (it would be
  /// meaningless), whether or not auto-pause is on.
  final Duration stoppedAfter;
  final Duration paceWindow;
  final Duration hrStaleAfter;
  final Duration gpsLostAfter;

  /// OS-reported speed at or above this means "moving" (≈1.8 km/h).
  final double movingSpeedMps;

  DateTime _lastTick;
  DateTime _lastMovementAt;
  Duration _moving = Duration.zero;
  Duration _elapsed = Duration.zero;
  bool _manuallyPaused = false;

  // (timestamp, total distance) of recent distance increments, for pace.
  final _paceHistory = <(DateTime, double)>[];

  LocationFix? _lastFix;
  DateTime? _lastAcceptedAt;

  HrSample? _lastHr;
  int _hrSum = 0;
  int _hrCount = 0;
  int? _maxHr;
  int _splitHrSum = 0;
  int _splitHrCount = 0;

  final List<Split> splits = [];
  Duration _movingAtLastSplit = Duration.zero;

  // ---- read-only metrics ----
  double get distanceM => filter.totalDistanceM;
  Duration get movingTime => _moving;
  Duration get elapsed => _elapsed;
  bool get isManuallyPaused => _manuallyPaused;
  bool get isAutoPaused =>
      autoPauseEnabled &&
      !_manuallyPaused &&
      _lastTick.difference(_lastMovementAt) > autoPauseAfter;
  bool get isStopped => _lastTick.difference(_lastMovementAt) > stoppedAfter;
  int? get avgHr => _hrCount == 0 ? null : (_hrSum / _hrCount).round();
  int? get maxHr => _maxHr;
  HrSample? get lastHr => _lastHr;
  LocationFix? get lastFix => _lastFix;

  /// Average pace (s/km) over moving time.
  double? get avgPaceSecPerKm => distanceM < 50
      ? null
      : _moving.inMilliseconds / 1000 / (distanceM / 1000);

  /// Pace over the last [paceWindow], or null when not enough movement.
  double? get currentPaceSecPerKm {
    if (_paceHistory.length < 2 || isStopped || _manuallyPaused) {
      return null;
    }
    final first = _paceHistory.first;
    final last = _paceHistory.last;
    final dd = last.$2 - first.$2;
    final dt = last.$1.difference(first.$1).inMilliseconds / 1000;
    if (dd < 20 || dt <= 0) return null;
    return dt / (dd / 1000);
  }

  /// True if the latest HR sample is too old to trust.
  bool isHrStale(DateTime now) =>
      _lastHr == null || now.difference(_lastHr!.timestamp) > hrStaleAfter;

  GpsQuality gpsQuality(DateTime now) {
    if (_lastFix == null) return GpsQuality.searching;
    final acceptedAt = _lastAcceptedAt;
    if (acceptedAt == null || now.difference(acceptedAt) > gpsLostAfter) {
      return GpsQuality.lost;
    }
    return _lastFix!.accuracyM > filter.maxAccuracyM
        ? GpsQuality.weak
        : GpsQuality.good;
  }

  // ---- inputs ----

  /// Advances the clocks. Call about once a second.
  void tick(DateTime now) {
    if (!now.isAfter(_lastTick)) return;
    final delta = now.difference(_lastTick);
    _lastTick = now;
    _elapsed = now.difference(startedAt);
    if (!_manuallyPaused && !isAutoPaused) _moving += delta;
  }

  /// Feeds a GPS fix. Returns the filter decision and any split completed.
  (FilterDecision, Split?) addFix(LocationFix fix) {
    _lastFix = fix;
    if (_manuallyPaused) {
      return (const FilterDecision.rejected(FixRejection.outOfOrder), null);
    }
    final before = distanceM;
    final decision = filter.add(fix);
    if (!decision.accepted) return (decision, null);
    _lastAcceptedAt = fix.timestamp;

    // "Am I moving?" uses the OS speed (from satellite Doppler — reliable
    // even when position only advances in multi-metre chunks) as well as
    // counted distance. Found on a real walk: relying on distance alone
    // auto-paused a slow walker because distance updated only every ~20 s.
    final speed = fix.speedMps;
    if (speed != null && speed >= movingSpeedMps) {
      _lastMovementAt = fix.timestamp;
    }

    if (decision.addedDistanceM > 0) {
      _lastMovementAt = fix.timestamp;
      _paceHistory.add((fix.timestamp, distanceM));
      final cutoff = fix.timestamp.subtract(paceWindow);
      while (_paceHistory.length > 2 &&
          _paceHistory.first.$1.isBefore(cutoff)) {
        _paceHistory.removeAt(0);
      }
    }

    Split? split;
    final kmBefore = before ~/ 1000;
    final kmAfter = distanceM ~/ 1000;
    if (kmAfter > kmBefore) {
      // Make sure moving time is current before measuring the split.
      tick(fix.timestamp);
      split = Split(
        index: kmAfter,
        duration: _moving - _movingAtLastSplit,
        avgHr: _splitHrCount == 0
            ? null
            : (_splitHrSum / _splitHrCount).round(),
      );
      splits.add(split);
      _movingAtLastSplit = _moving;
      _splitHrSum = 0;
      _splitHrCount = 0;
    }
    return (decision, split);
  }

  void addHr(HrSample sample) {
    _lastHr = sample;
    if (_manuallyPaused) return;
    _hrSum += sample.bpm;
    _hrCount++;
    _splitHrSum += sample.bpm;
    _splitHrCount++;
    if (_maxHr == null || sample.bpm > _maxHr!) _maxHr = sample.bpm;
  }

  void pause(DateTime now) {
    tick(now);
    _manuallyPaused = true;
  }

  void resume(DateTime now) {
    _lastTick = now; // paused time is not moving time
    _lastMovementAt = now;
    _manuallyPaused = false;
    _paceHistory.clear();
    filter.breakSegment();
  }
}
