import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/features/run_session/domain/run_analysis.dart';

void main() {
  final t0 = DateTime(2026, 12, 1, 7);

  test('splits interpolate the kilometre crossing time', () {
    // 4 m/s, points every 10 s → 1 km at 250 s, 2 km at 500 s.
    final points = [
      for (var i = 0; i <= 60; i++)
        (t0.add(Duration(seconds: i * 10)), i * 40.0),
    ];
    final s = computeSplits(points);
    // 2.4 km: two full kilometres plus the final 0.4 km.
    expect(s, hasLength(3));
    expect(s[2].isPartial, isTrue);
    expect(s[2].distanceM, closeTo(400, 0.1));
    expect(s[2].secPerKm, closeTo(250, 0.5));
    expect(s[0].index, 1);
    expect(s[0].duration, const Duration(seconds: 250));
    expect(s[1].duration, const Duration(seconds: 250));
  });

  test('no splits for short runs or single points', () {
    expect(computeSplits([(t0, 0)]), isEmpty);
    expect(
      computeSplits([(t0, 0), (t0.add(const Duration(minutes: 3)), 900)]),
      isEmpty,
    );
  });

  test('HR quality: median interval, longest gap, long gaps', () {
    final times = [
      for (var i = 0; i < 60; i++) t0.add(Duration(seconds: i)),
      t0.add(const Duration(seconds: 75)), // 16 s gap
      t0.add(const Duration(seconds: 76)),
    ];
    final q = computeHrQuality(times);
    expect(q.sampleCount, 62);
    expect(q.medianInterval, const Duration(seconds: 1));
    expect(q.longestGap, const Duration(seconds: 16));
    expect(q.gapsOver10s, 1);
  });

  test('HR quality with no data', () {
    final q = computeHrQuality([]);
    expect(q.sampleCount, 0);
    expect(q.medianInterval, isNull);
  });
}
