import 'dart:math' as math;

import 'location_fix.dart';

enum FixRejection { lowAccuracy, outOfOrder, implausibleSpeed }

class FilterDecision {
  const FilterDecision.accepted(this.addedDistanceM) : rejection = null;
  const FilterDecision.rejected(FixRejection this.rejection)
    : addedDistanceM = 0;

  final FixRejection? rejection;

  /// Distance this fix added to the run total (0 if it did not move far
  /// enough from the last counted point, or was rejected).
  final double addedDistanceM;

  bool get accepted => rejection == null;
}

/// Turns raw GPS fixes into a trustworthy running distance.
///
/// GPS is noisy in three ways, each handled separately:
/// 1. **Inaccurate fixes** (under trees, between buildings): rejected when the
///    OS-reported accuracy is worse than [maxAccuracyM].
/// 2. **Jumps** (a fix suddenly 100 m away): rejected when the implied speed
///    from the previous accepted fix exceeds [maxSpeedMps] (10 m/s ≈ 2:47/km,
///    faster than a world-record sprint pace sustained over a second).
///    If many consecutive fixes are rejected as jumps, the *previous* point
///    was probably the bad one, so we re-anchor on the new position.
/// 3. **Jitter while standing still**: the reported position wanders a few
///    metres even when you don't move. Summing that wander would inflate the
///    distance, so distance is only counted once you've moved at least a
///    step threshold away from the last counted point ("anchor"). The
///    threshold equals the accuracy radius (3–12 m): noisier fixes need a
///    bigger move. If the OS reports a near-zero speed we also treat the
///    phone as stationary.
class GpsFilter {
  GpsFilter({
    this.maxAccuracyM = 25,
    this.maxSpeedMps = 10,
    this.minStepM = 3,
    this.maxStepThresholdM = 12,
    this.reanchorAfterRejections = 5,
    this.stationarySpeedMps = 0.3,
  });

  final double stationarySpeedMps;

  final double maxAccuracyM;
  final double maxSpeedMps;
  final double minStepM;
  final double maxStepThresholdM;
  final int reanchorAfterRejections;

  LocationFix? _lastAccepted;
  LocationFix? _anchor;
  int _consecutiveJumps = 0;
  double _totalM = 0;

  double get totalDistanceM => _totalM;
  LocationFix? get lastAccepted => _lastAccepted;

  FilterDecision add(LocationFix fix) {
    if (fix.accuracyM > maxAccuracyM) {
      return const FilterDecision.rejected(FixRejection.lowAccuracy);
    }
    final last = _lastAccepted;
    if (last != null) {
      if (!fix.timestamp.isAfter(last.timestamp)) {
        return const FilterDecision.rejected(FixRejection.outOfOrder);
      }
      final dt = fix.timestamp.difference(last.timestamp).inMilliseconds / 1000;
      final speed = distanceBetween(last, fix) / dt;
      if (speed > maxSpeedMps) {
        _consecutiveJumps++;
        if (_consecutiveJumps < reanchorAfterRejections) {
          return const FilterDecision.rejected(FixRejection.implausibleSpeed);
        }
        // Persistent "jump": trust the new location, but don't count the gap.
        _consecutiveJumps = 0;
        _lastAccepted = fix;
        _anchor = fix;
        return const FilterDecision.accepted(0);
      }
    }
    _consecutiveJumps = 0;
    _lastAccepted = fix;

    final anchor = _anchor;
    if (anchor == null) {
      _anchor = fix;
      return const FilterDecision.accepted(0);
    }
    // The OS's own speed estimate (from the satellites' Doppler shift) is
    // much steadier than position; near zero means "standing still".
    final speed = fix.speedMps;
    if (speed != null && speed >= 0 && speed < stationarySpeedMps) {
      return const FilterDecision.accepted(0);
    }
    final step = distanceBetween(anchor, fix);
    // Position wander is roughly the accuracy radius, so require a move at
    // least that large before counting it. Distance is measured from the
    // anchor, so nothing is lost while running — it's just counted in
    // chunks of a few metres.
    final threshold = math.min(
      maxStepThresholdM,
      math.max(minStepM, math.max(fix.accuracyM, anchor.accuracyM)),
    );
    if (step < threshold) return const FilterDecision.accepted(0);
    _anchor = fix;
    _totalM += step;
    return FilterDecision.accepted(step);
  }

  /// Start a new segment (after a manual pause): the next fix becomes the
  /// anchor, so the distance moved while paused is not counted.
  void breakSegment() {
    _lastAccepted = null;
    _anchor = null;
    _consecutiveJumps = 0;
  }
}
