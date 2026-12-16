import 'dart:math' as math;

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
    this.risingBpm = 2,
    this.restartGrace = const Duration(seconds: 60),
  });

  /// Exponential smoothing time constant for heart rate.
  final Duration smoothing;

  /// Must cross a zone edge by this many bpm before it counts as leaving
  /// (stops flip-flopping when hovering on a boundary).
  final int hysteresisBpm;

  /// A new status must hold this long before the coach speaks.
  final Duration dwell;

  /// While still out of zone, wait this long before the first reminder.
  /// Each further one waits twice as long, up to four times (1, 2, 4, 4 …
  /// minutes): the runner heard it the first time.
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

  /// Below the zone but up by this many bpm over the last minute: heart
  /// rate is on its way, so "pick it up" would be wrong.
  final int risingBpm;

  /// After standing still or a pause, heart rate is low for a reason. No
  /// "pick it up" until this long after moving again.
  final Duration restartGrace;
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
///    above without coming down. Likewise, below the zone but climbing means
///    silence, however long the warm-up takes.
/// 8. **Back off.** Reminders get further apart (see
///    [CoachSettings.reminderEvery]).
/// 9. **Not moving = silence** (see [hold]).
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

  /// Reminders given since leaving the zone.
  int _reminders = 0;
  bool _saidFalling = false;
  DateTime? _graceUntil;

  /// Smoothed HR over the last 20 s, for the trend.
  final _recent = <(DateTime, double)>[];

  /// Smoothed HR over the last minute, for a slow climb.
  final _minute = <(DateTime, double)>[];

  double? get smoothedBpm => _smoothed;
  ZoneStatus get status => _status;

  /// Zone of the smoothed heart rate (0–5), or null before any reading.
  int? get currentZone => _smoothed == null ? null : zones.zoneOf(_smoothed!);

  int get _top => zones.upper(targetZone);
  int get _bottom => zones.lower(targetZone);

  /// The runner isn't running (standing at a light, paused, recovery test):
  /// nothing up to [at] counts. Timers move along with it, so nothing is
  /// said the moment they set off again.
  void hold(DateTime at) {
    final since = _heldTo ?? _lastSampleAt;
    if (since != null && at.isAfter(since)) {
      final gap = at.difference(since);
      _inZoneSince = _inZoneSince?.add(gap);
      _aboveSince = _aboveSince?.add(gap);
    }
    _heldTo = at;
    _candidateSince = at;
    _lastCueAt = at;
    _graceUntil = at.add(settings.restartGrace);
  }

  DateTime? _heldTo;

  /// Feed one reading. Returns the cues to speak now (usually none).
  /// [moving] false keeps the current zone up to date but stays silent
  /// (see [hold]).
  List<CoachEvent> addSample(int bpm, DateTime at, {bool moving = true}) {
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
    _minute.add((at, _smoothed!));
    _minute.removeWhere(
      (r) => at.difference(r.$1) > const Duration(seconds: 60),
    );
    if (!moving) {
      hold(at);
      return const [];
    }
    _heldTo = null;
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

  /// Heart rate is climbing: warming up, or speeding up. Uses the trend
  /// line through the last minute, so a noisy wrist reading can't hide it.
  bool get _isRising {
    final n = _minute.length;
    if (n < 2) return false;
    final t0 = _minute.first.$1;
    double x(DateTime t) => t.difference(t0).inMilliseconds / 60000;
    if (x(_minute.last.$1) < 1 / 3) return false; // under 20 s: can't tell
    final mx = _minute.fold(0.0, (a, r) => a + x(r.$1)) / n;
    final my = _minute.fold(0.0, (a, r) => a + r.$2) / n;
    var num = 0.0, den = 0.0;
    for (final r in _minute) {
      num += (x(r.$1) - mx) * (r.$2 - my);
      den += (x(r.$1) - mx) * (x(r.$1) - mx);
    }
    return den > 0 && num / den >= settings.risingBpm;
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
    final grace = _graceUntil;
    // Heart rate is low for a good reason, or already on its way up.
    final letItRise =
        inWarmUp || (grace != null && now.isBefore(grace)) || _isRising;

    if (settled && _candidate != _status) {
      final previous = _status;
      _status = _candidate;
      _reminders = 0;
      _saidFalling = false;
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
          if (!letItRise) {
            events.add(const BelowZone(repeat: false));
            _announcedOutOfZone = true;
            _lastCueAt = now;
          }
        case ZoneStatus.unknown:
          break;
      }
      return events;
    }

    // Same status as before: reminders and praise. While a change is still
    // settling, say nothing that may be out of date in a few seconds.
    if (_candidate != _status) return events;
    final sinceCue = _lastCueAt == null ? null : now.difference(_lastCueAt!);
    bool waited(int times) =>
        sinceCue == null || sinceCue >= settings.reminderEvery * times;
    final due = waited(1 << math.min(_reminders, 2));
    switch (_status) {
      case ZoneStatus.above:
        final above = _aboveSince == null ? null : now.difference(_aboveSince!);
        final falling = _isFalling(hr);
        // News (it's working; take a walk) comes once without the longer
        // wait. Repeats of it back off like any other reminder.
        if (falling && (due || (!_saidFalling && waited(1)))) {
          _saidFalling = true;
          events.add(const HrFalling());
        } else if (!falling &&
            !_suggestedWalk &&
            above != null &&
            above >= settings.walkAfter &&
            waited(1)) {
          _suggestedWalk = true;
          events.add(const TryWalking());
        } else if (!falling && due) {
          events.add(AboveZone(repeat: _announcedOutOfZone));
        }
      case ZoneStatus.below when due && !letItRise:
        events.add(BelowZone(repeat: _announcedOutOfZone));
      case ZoneStatus.inZone when _inZoneSince != null:
        final minutes = now.difference(_inZoneSince!).inMinutes;
        final every = settings.streakEvery.inMinutes;
        final streaks = minutes ~/ every;
        if (streaks > _streaksAnnounced && minutes > 0) {
          _streaksAnnounced = streaks;
          events.add(InZoneStreak(streaks * every));
          _lastCueAt = now;
        }
      default:
        break;
    }
    if (events.isNotEmpty && _status != ZoneStatus.inZone) {
      // The first "below" may come late (after a warm-up): not a reminder.
      if (_announcedOutOfZone) _reminders++;
      _announcedOutOfZone = true;
      _lastCueAt = now;
    }
    return events;
  }
}
