/// Heart-rate training zones. Pure Dart, unit-tested.
library;

/// Where a heart rate falls relative to the zones.
/// 0 = below zone 1 (resting/very easy), 1–5 = zones.
typedef ZoneNumber = int;

/// Five zones as a percentage of maximum heart rate — the scheme used by
/// most consumer devices (Garmin, Polar, Fitbit):
///
/// | Zone | % of max | Feel                    |
/// |------|----------|-------------------------|
/// | 1    | 50–60 %  | very easy, recovery     |
/// | 2    | 60–70 %  | easy, conversational    |
/// | 3    | 70–80 %  | moderate, tempo         |
/// | 4    | 80–90 %  | hard, threshold         |
/// | 5    | 90–100 % | maximum                 |
class HrZones {
  const HrZones(this.maxHr, {this.estimated = false});

  /// Tanaka et al. (2001): 208 − 0.7 × age. More accurate on average than
  /// "220 − age", but individuals can differ by ±10 bpm or more — so the
  /// UI always labels it "estimated" and invites a measured value.
  factory HrZones.fromAge(int age) =>
      HrZones((208 - 0.7 * age).round(), estimated: true);

  final int maxHr;
  final bool estimated;

  static const _lowerPct = [0.5, 0.6, 0.7, 0.8, 0.9];
  static const names = ['Recovery', 'Easy', 'Tempo', 'Threshold', 'Max'];

  /// Lowest bpm of [zone] (1–5).
  int lower(int zone) => (maxHr * _lowerPct[zone - 1]).round();

  /// Highest bpm of [zone] (1–5): one below the next zone's lower bound.
  int upper(int zone) => zone == 5 ? maxHr : lower(zone + 1) - 1;

  ZoneNumber zoneOf(num bpm) {
    for (var z = 5; z >= 1; z--) {
      if (bpm >= lower(z)) return z;
    }
    return 0;
  }

  /// Sensible bounds for a maximum heart rate the user types in.
  static bool isPlausibleMax(int bpm) => bpm >= 120 && bpm <= 230;
  static bool isPlausibleAge(int age) => age >= 10 && age <= 100;
}

/// Seconds spent in each zone (index 0 = below zone 1), from timestamped
/// samples. Each sample counts until the next one, capped at [maxGap] so a
/// sensor dropout isn't credited to whatever zone came before it.
List<Duration> timeInZones(
  List<(DateTime, int)> samples,
  HrZones zones, {
  Duration maxGap = const Duration(seconds: 10),
}) {
  final out = List<Duration>.filled(6, Duration.zero);
  for (var i = 0; i + 1 < samples.length; i++) {
    var gap = samples[i + 1].$1.difference(samples[i].$1);
    if (gap.isNegative) continue;
    if (gap > maxGap) gap = maxGap;
    final z = zones.zoneOf(samples[i].$2);
    out[z] += gap;
  }
  return out;
}
