import 'hr_zones.dart';

/// Where the runner is relative to their target zone.
enum ZoneStatus { unknown, below, inZone, above }

/// Something the coach wants to say.
sealed class CoachEvent {
  const CoachEvent();
}

class AboveZone extends CoachEvent {
  const AboveZone({required this.repeat});

  /// True for a reminder while still above, false for the first cue.
  final bool repeat;
}

class BelowZone extends CoachEvent {
  const BelowZone({required this.repeat});
  final bool repeat;
}

class BackInZone extends CoachEvent {
  const BackInZone(this.zone);
  final int zone;
}

/// Still above, but heart rate has dropped since the last cue: slowing
/// down is working, so say "hold this pace" instead of nagging.
class HrFalling extends CoachEvent {
  const HrFalling();
}

/// Above the zone for a while and not coming down: suggest a walk break.
class TryWalking extends CoachEvent {
  const TryWalking();
}

class InZoneStreak extends CoachEvent {
  const InZoneStreak(this.minutes);
  final int minutes;
}

/// Tuning knobs, all with defaults chosen to coach without nagging.
class CoachSettings {
  const CoachSettings({
    this.smoothing = const Duration(seconds: 5),
    this.hysteresisBpm = 3,
    this.dwell = const Duration(seconds: 15),
    this.reminderEvery = const Duration(seconds: 60),
    this.warmUp = const Duration(minutes: 3),
    this.streakEvery = const Duration(minutes: 5),
    this.staleAfter = const Duration(seconds: 10),
    this.walkAfter = const Duration(minutes: 2),
    this.fallingBpm = 3,
  });

  /// Exponential smoothing time constant for heart rate.
  final Duration smoothing;

  /// Must cross a zone edge by this many bpm before it counts as leaving
  /// (stops flip-flopping when hovering on a boundary).
  final int hysteresisBpm;

  /// A new status must hold this long before the coach speaks.
  final Duration dwell;

  /// While still out of zone, remind at most this often.
  final Duration reminderEvery;

  /// Heart rate takes a few minutes to rise at the start of a run, so no
  /// "pick it up" cues during warm-up ("slow down" is still allowed).
  final Duration warmUp;

  /// Praise every N minutes continuously in zone.
  final Duration streakEvery;

  /// Readings older than this are ignored and the coach goes quiet.
  final Duration staleAfter;

  /// Above the zone this long without coming down: suggest walking (once
  /// per spell above the zone).
  final Duration walkAfter;

  /// Smoothed HR must be this much lower than at the last cue (and still
  /// trending down) to count as "coming down".
  final int fallingBpm;
}

/// Zone Coach's brain: turns a stream of heart-rate readings into a few
/// well-timed cues. Pure logic — the clock is whatever timestamps it is fed,
/// so every rule is unit-tested.
///
/// The rules, in order:
/// 1. **Smooth** readings (exponential moving average) so one noisy value
///    from a wrist sensor can't trigger a cue.
/// 2. **Hysteresis**: to count as above the target, smoothed HR must exceed
///    the zone's top by [CoachSettings.hysteresisBpm]; likewise below. Inside
///    that band the previous status is kept.
/// 3. **Dwell**: a changed status must persist for [CoachSettings.dwell]
///    before anything is said.
/// 4. **Reminders** while still out of zone at most every
///    [CoachSettings.reminderEvery].
/// 5. **No "speed up"** during warm-up.
/// 6. **Stale data = silence.** Never coach on old readings.
/// 7. **Heart rate lags effort** by 30 s to 2 min. While above the zone, a
///    reminder becomes "coming down, hold this pace" when HR has dropped
///    since the last cue, and "try walking" after [CoachSettings.walkAfter]
///    above without coming down.
class ZoneCoach {
  ZoneCoach({
    required this.zones,
    required this.targetZone,
    required this.startedAt,
    this.settings = const CoachSettings(),
  }) : assert(targetZone >= 1 && targetZone <= 5);

  final HrZones zones;
  final int targetZone;
  final DateTime startedAt;
  final CoachSettings settings;

  double? _smoothed;
  DateTime? _lastSampleAt;

  ZoneStatus _status = ZoneStatus.unknown; // last status we announced/settled
  ZoneStatus _candidate = ZoneStatus.unknown;
  DateTime? _candidateSince;
  DateTime? _lastCueAt;
  DateTime? _inZoneSince;
  int _streaksAnnounced = 0;
  bool _announcedOutOfZone = false;
  DateTime? _aboveSince;
  double? _hrAtLastCue;
  bool _suggestedWalk = false;

  /// Smoothed HR over the last 20 s, for the trend.
  final _recent = <(DateTime, double)>[];

  double? get smoothedBpm => _smoothed;
  ZoneStatus get status => _status;

  /// Zone of the smoothed heart rate (0–5), or null before any reading.
  int? get currentZone => _smoothed == null ? null : zones.zoneOf(_smoothed!);

  int get _top => zones.upper(targetZone);
  int get _bottom => zones.lower(targetZone);

  /// Feed one reading. Returns the cues to speak now (usually none).
  List<CoachEvent> addSample(int bpm, DateTime at) {
    final last = _lastSampleAt;
    if (last != null && !at.isAfter(last)) return const [];
    // Exponential moving average weighted by time since the last reading.
    if (_smoothed == null ||
        last == null ||
        at.difference(last) > settings.staleAfter) {
      _smoothed = bpm.toDouble();
    } else {
      final dt = at.difference(last).inMilliseconds;
      final alpha = dt / (dt + settings.smoothing.inMilliseconds);
      _smoothed = _smoothed! + alpha * (bpm - _smoothed!);
    }
    _lastSampleAt = at;
    _recent.add((at, _smoothed!));
    _recent.removeWhere(
      (r) => at.difference(r.$1) > const Duration(seconds: 20),
    );
    final events = _evaluate(at);
    if (events.isNotEmpty) _hrAtLastCue = _smoothed;
    return events;
  }

  /// True when the latest reading is too old to coach on.
  bool isStale(DateTime now) =>
      _lastSampleAt == null ||
      now.difference(_lastSampleAt!) > settings.staleAfter;

  /// Lower than at the last cue and not climbing again. A plateau on the
  /// way down counts: heart rate often levels off for a while just above the
  /// zone before it drops in (4 Dec treadmill run: 159 → 155, flat for 20 s,
  /// back in zone 20 s later), and "try walking" there is the wrong cue.
  bool _isFalling(double hr) {
    final atCue = _hrAtLastCue;
    if (atCue == null || _recent.length < 2) return false;
    return hr <= atCue - settings.fallingBpm && hr <= _recent.first.$2 + 0.5;
  }

  ZoneStatus _rawStatus(double hr) {
    final h = settings.hysteresisBpm;
    final above = hr > _top + h;
    final below = hr < _bottom - h;
    if (above) return ZoneStatus.above;
    if (below) return ZoneStatus.below;
    // Inside the zone proper → in zone. In the hysteresis band → keep the
    // current status (so hovering on the edge doesn't flip-flop).
    if (hr >= _bottom && hr <= _top) return ZoneStatus.inZone;
    return _status == ZoneStatus.unknown ? ZoneStatus.inZone : _status;
  }

  List<CoachEvent> _evaluate(DateTime now) {
    final hr = _smoothed!;
    final raw = _rawStatus(hr);

    if (raw != _candidate) {
      _candidate = raw;
      _candidateSince = now;
    }
    final settled =
        _candidateSince != null &&
        now.difference(_candidateSince!) >= settings.dwell;

    final events = <CoachEvent>[];
    final inWarmUp = now.difference(startedAt) < settings.warmUp;

    if (settled && _candidate != _status) {
      final previous = _status;
      _status = _candidate;
      switch (_status) {
        case ZoneStatus.inZone:
          _inZoneSince = now;
          _streaksAnnounced = 0;
          // Only say "back in zone" if we had told them they were out.
          if (_announcedOutOfZone && previous != ZoneStatus.unknown) {
            events.add(BackInZone(targetZone));
            _lastCueAt = now;
          }
          _announcedOutOfZone = false;
        case ZoneStatus.above:
          _inZoneSince = null;
          _aboveSince = now;
          _suggestedWalk = false;
          events.add(const AboveZone(repeat: false));
          _announcedOutOfZone = true;
          _lastCueAt = now;
        case ZoneStatus.below:
          _inZoneSince = null;
          if (!inWarmUp) {
            events.add(const BelowZone(repeat: false));
            _announcedOutOfZone = true;
            _lastCueAt = now;
          }
        case ZoneStatus.unknown:
          break;
      }
      return events;
    }

    // Same status as before: reminders and praise.
    final sinceCue = _lastCueAt == null ? null : now.difference(_lastCueAt!);
    final canRemind = sinceCue == null || sinceCue >= settings.reminderEvery;
    switch (_status) {
      case ZoneStatus.above when canRemind:
        final above = _aboveSince == null ? null : now.difference(_aboveSince!);
        if (_isFalling(hr)) {
          events.add(const HrFalling());
        } else if (!_suggestedWalk &&
            above != null &&
            above >= settings.walkAfter) {
          _suggestedWalk = true;
          events.add(const TryWalking());
        } else {
          events.add(AboveZone(repeat: _announcedOutOfZone));
        }
        _announcedOutOfZone = true;
        _lastCueAt = now;
      case ZoneStatus.below when canRemind && !inWarmUp:
        events.add(BelowZone(repeat: _announcedOutOfZone));
        _announcedOutOfZone = true;
        _lastCueAt = now;
      case ZoneStatus.inZone when _inZoneSince != null:
        final minutes = now.difference(_inZoneSince!).inMinutes;
        final every = settings.streakEvery.inMinutes;
        final due = minutes ~/ every;
        if (due > _streaksAnnounced && minutes > 0) {
          _streaksAnnounced = due;
          events.add(InZoneStreak(due * every));
          _lastCueAt = now;
        }
      default:
        break;
    }
    return events;
  }
}
