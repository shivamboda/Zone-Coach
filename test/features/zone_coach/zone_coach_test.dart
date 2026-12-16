import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/features/zone_coach/domain/hr_zones.dart';
import 'package:zone_coach/features/zone_coach/domain/zone_coach.dart';

void main() {
  final t0 = DateTime(2026, 12, 1, 18, 30);
  Duration s(int n) => Duration(seconds: n);

  group('HrZones', () {
    const z = HrZones(190);

    test('boundaries as % of max', () {
      expect(z.lower(1), 95);
      expect(z.lower(2), 114);
      expect(z.upper(2), 132);
      expect(z.lower(3), 133);
      expect(z.lower(5), 171);
      expect(z.upper(5), 190);
    });

    test('zoneOf', () {
      expect(z.zoneOf(80), 0);
      expect(z.zoneOf(120), 2);
      expect(z.zoneOf(162), 4);
      expect(z.zoneOf(179), 5);
    });

    test('Tanaka estimate from age is labelled estimated', () {
      final e = HrZones.fromAge(30);
      expect(e.maxHr, 187);
      expect(e.estimated, isTrue);
    });

    test('time in zones credits each sample until the next, capped', () {
      final samples = [
        (t0, 120), // zone 2 for 10 s
        (t0.add(s(10)), 150), // zone 3, 60 s gap capped to 10 s
        (t0.add(s(70)), 150),
      ];
      final t = timeInZones(samples, z);
      expect(t[2], s(10));
      expect(t[3], s(10));
    });
  });

  group('ZoneCoach (target zone 2 = 114–132 bpm, max 190)', () {
    late ZoneCoach coach;
    late List<CoachEvent> said;

    setUp(() {
      coach = ZoneCoach(
        zones: const HrZones(190),
        targetZone: 2,
        startedAt: t0,
        settings: const CoachSettings(warmUp: Duration(minutes: 3)),
      );
      said = [];
    });

    /// Feeds one reading per second at [bpm] from second [from] to [to].
    void feed(int from, int to, int bpm) {
      for (var i = from; i <= to; i++) {
        said.addAll(coach.addSample(bpm, t0.add(s(i))));
      }
    }

    test('steady in zone: silent apart from 5-minute praise', () {
      feed(0, 299, 125);
      expect(said, isEmpty);
      feed(300, 320, 125);
      expect(said.single, isA<InZoneStreak>());
      expect((said.single as InZoneStreak).minutes, 5);
    });

    test('rising above the zone → one "ease off" after the dwell time', () {
      feed(0, 59, 125);
      feed(60, 74, 150); // 15 s above (smoothing delays crossing a little)
      expect(said, isEmpty, reason: 'dwell not yet complete');
      feed(75, 90, 150);
      expect(said.whereType<AboveZone>(), hasLength(1));
      expect((said.first as AboveZone).repeat, isFalse);
    });

    test('a single spike does not trigger anything', () {
      feed(0, 59, 125);
      feed(60, 60, 185); // one bad reading (cadence lock, motion)
      feed(61, 120, 125);
      expect(said, isEmpty);
    });

    test('hovering on the boundary does not flip-flop', () {
      feed(0, 59, 125);
      // Alternate 131/135 — around the 132 top edge, within hysteresis.
      for (var i = 60; i < 240; i++) {
        said.addAll(coach.addSample(i.isEven ? 131 : 135, t0.add(s(i))));
      }
      expect(said, isEmpty);
    });

    test('reminders while still above, at most once a minute', () {
      feed(0, 59, 125);
      feed(60, 239, 155); // 3 minutes above, not coming down
      final cues = said.whereType<AboveZone>().toList();
      expect(cues.first.repeat, isFalse);
      expect(cues.skip(1).every((c) => c.repeat), isTrue);
      // One reminder is replaced by the walk suggestion (after 2 minutes).
      expect(said.whereType<TryWalking>(), hasLength(1));
      expect(said.length, inInclusiveRange(3, 4));
      expect(said.whereType<HrFalling>(), isEmpty);
    });

    test('above but heart rate falling → "coming down", no walk cue', () {
      feed(0, 59, 125);
      feed(60, 100, 160); // above: first cue
      expect(said.whereType<AboveZone>(), hasLength(1));
      said.clear();
      // Runner slows: HR drifts down 160 → 140, still above the 132 top.
      for (var i = 101; i <= 220; i++) {
        said.addAll(coach.addSample(160 - (i - 100) ~/ 6, t0.add(s(i))));
      }
      expect(said.whereType<HrFalling>(), isNotEmpty);
      expect(said.whereType<TryWalking>(), isEmpty);
      expect(said.whereType<AboveZone>(), isEmpty);
    });

    test('a plateau on the way down is "coming down", not "try walking"', () {
      feed(0, 59, 125);
      feed(60, 150, 160); // above: first cue, then a reminder at 160
      said.clear();
      feed(151, 220, 154); // eased off: down 6 and level, still above
      expect(said.whereType<HrFalling>(), isNotEmpty);
      expect(said.whereType<TryWalking>(), isEmpty);
    });

    test('walk suggestion comes once per spell above the zone', () {
      feed(0, 59, 125);
      feed(60, 420, 158); // 6 minutes above
      expect(said.whereType<TryWalking>(), hasLength(1));
      feed(421, 520, 125); // back in zone
      feed(521, 700, 158); // above again for 3 minutes
      expect(said.whereType<TryWalking>(), hasLength(2));
    });

    test('coming back → "back in zone 2"', () {
      feed(0, 59, 125);
      feed(60, 120, 155);
      said.clear();
      feed(121, 200, 125);
      expect(said.whereType<BackInZone>().single.zone, 2);
    });

    test('no "speed up" during the first 3 minutes (warm-up)', () {
      feed(0, 179, 100); // below zone during warm-up
      expect(said.whereType<BelowZone>(), isEmpty);
      feed(180, 200, 100);
      expect(said.whereType<BelowZone>(), hasLength(1));
    });

    test('"slow down" is allowed during warm-up', () {
      feed(0, 60, 160);
      expect(said.whereType<AboveZone>(), isNotEmpty);
    });

    test('reminders get further apart: 14 minutes above is a few cues', () {
      feed(0, 59, 125);
      feed(60, 900, 140); // a long drift just above the zone
      // First cue, reminder, walk, then every 4 minutes at most.
      expect(said.length, inInclusiveRange(4, 7), reason: '$said');
    });

    test('12 minutes below the zone is a few cues, not 12', () {
      feed(0, 900, 100);
      expect(said.length, inInclusiveRange(3, 5), reason: '$said');
      expect((said.first as BelowZone).repeat, isFalse);
      expect((said[1] as BelowZone).repeat, isTrue);
    });

    test('a slow warm-up that is still climbing is left alone', () {
      // 85 to 115 over 8 minutes with ±3 bpm of sensor noise.
      final noise = math.Random(7);
      for (var i = 0; i <= 480; i++) {
        final hr = 85 + i / 16 + noise.nextInt(7) - 3;
        said.addAll(coach.addSample(hr.round(), t0.add(s(i))));
      }
      expect(said.whereType<BelowZone>(), isEmpty);
      // But settling too low is mentioned.
      feed(481, 560, 100);
      expect(said.whereType<BelowZone>().first.repeat, isFalse);
    });

    test('standing still: silent, and no nagging on setting off again', () {
      feed(0, 299, 120);
      said.clear();
      for (var i = 300; i < 360; i++) {
        said.addAll(coach.addSample(98, t0.add(s(i)), moving: false));
      }
      expect(said, isEmpty);
      expect(coach.currentZone, 1, reason: 'the zone shown stays current');
      feed(360, 415, 98); // moving again, heart rate takes a while
      expect(said, isEmpty);
      feed(416, 440, 98); // still low a minute later
      expect(said.whereType<BelowZone>(), hasLength(1));
    });

    test('after a pause nothing is said straight away', () {
      feed(0, 59, 125);
      feed(60, 115, 155); // above: cue at about 1:17
      said.clear();
      coach.hold(t0.add(s(400)));
      feed(401, 455, 155);
      expect(said, isEmpty);
      feed(456, 465, 155);
      expect(said, hasLength(1));
    });

    test('stale readings: after a dropout, smoothing restarts fresh', () {
      feed(0, 59, 125);
      expect(coach.isStale(t0.add(s(75))), isTrue);
      // After 30 s silence a new reading isn't blended with old data.
      coach.addSample(160, t0.add(s(90)));
      expect(coach.smoothedBpm, 160);
    });

    test('out-of-order readings are ignored', () {
      feed(0, 10, 125);
      expect(coach.addSample(180, t0.add(s(5))), isEmpty);
      expect(coach.smoothedBpm, closeTo(125, 0.01));
    });
  });
}
