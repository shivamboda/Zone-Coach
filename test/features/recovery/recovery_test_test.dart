import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/core/database/tables.dart';
import 'package:zone_coach/features/recovery/domain/recovery_test.dart';

void main() {
  test('drops as a share of the starting heart rate', () {
    expect(dropPercent(151, 41), 27);
    expect(dropPercent(180, 41), 23);
    expect(formatDrop(41), '−41');
    expect(formatDrop(-5), '+5');
  });

  final t0 = DateTime(2026, 12, 1, 18, 40);
  Duration s(int n) => Duration(seconds: n);

  /// Simulated effort peak before the test: rising to 180 bpm.
  List<(DateTime, int)> before() => [
    for (var i = -20; i <= 0; i++) (t0.add(s(i)), 170 + (i + 20) ~/ 2),
  ];

  test('the example from the spec: 180 → 155 → 140 gives 25 and 40', () {
    final t = RecoveryTest(
      startedAt: t0,
      mode: RecoveryMode.passive,
      recentSamples: before(),
    );
    expect(t.startHr, 180);
    for (var i = 1; i <= 125; i++) {
      // Linear-ish fall: 155 at 60 s, 140 at 120 s.
      final bpm = i <= 60
          ? 180 - (25 * i / 60).round()
          : 155 - (15 * (i - 60) / 60).round();
      t.addSample(bpm, t0.add(s(i)));
    }
    expect(t.hr60, 155);
    expect(t.hr120, 140);
    expect(t.drop60, 25);
    expect(t.drop120, 40);
    expect(t.status, RecoveryStatus.complete);
    expect(t.isFinished(t0.add(s(123))), isTrue);
  });

  test('start HR is the peak of the last 10 s, not older readings', () {
    final t = RecoveryTest(
      startedAt: t0,
      mode: RecoveryMode.active,
      recentSamples: [
        (t0.subtract(s(30)), 195), // too old
        (t0.subtract(s(8)), 172),
        (t0.subtract(s(2)), 176),
      ],
    );
    expect(t.startHr, 176);
  });

  test('cannot start without a recent reading', () {
    final t = RecoveryTest(
      startedAt: t0,
      mode: RecoveryMode.passive,
      recentSamples: [(t0.subtract(s(40)), 170)],
    );
    expect(t.canStart, isFalse);
  });

  test('a noisy spike at the mark is ignored (median)', () {
    final t = RecoveryTest(
      startedAt: t0,
      mode: RecoveryMode.passive,
      recentSamples: before(),
    );
    for (var i = 57; i <= 63; i++) {
      t.addSample(i == 60 ? 199 : 150, t0.add(s(i)));
    }
    expect(t.hr60, 150);
  });

  test('missing data stays missing and marks the session incomplete', () {
    final t = RecoveryTest(
      startedAt: t0,
      mode: RecoveryMode.passive,
      recentSamples: before(),
    );
    // Readings until 70 s, then the sensor drops out.
    for (var i = 1; i <= 70; i++) {
      t.addSample(160, t0.add(s(i)));
    }
    expect(t.hr60, 160);
    expect(t.hr120, isNull);
    expect(t.drop120, isNull);
    expect(t.status, RecoveryStatus.incomplete);
  });

  test('stats: bests and averages over complete sessions', () {
    final st = RecoveryStats.of([(20, 35), (28, 41), (24, 38)]);
    expect(st.best60, 28);
    expect(st.best120, 41);
    expect(st.avg60, 24);
    expect(st.count, 3);
    expect(RecoveryStats.of([]).best60, isNull);
  });
}
