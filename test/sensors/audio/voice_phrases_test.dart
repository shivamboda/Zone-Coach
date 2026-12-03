import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/features/run_session/domain/spoken.dart';
import 'package:zone_coach/sensors/audio/voice_phrases.dart';

void main() {
  final catalogue = VoicePhrases.catalogue();

  group('spoken numbers', () {
    test('words', () {
      expect(VoicePhrases.words(0), 'zero');
      expect(VoicePhrases.words(42), 'forty-two');
      expect(VoicePhrases.words(60), 'sixty');
      expect(VoicePhrases.words(105), 'one hundred and five');
    });
    test('pace', () {
      expect(VoicePhrases.paceWords(5, 32), 'five thirty-two');
      expect(VoicePhrases.paceWords(5, 5), 'five oh five');
      expect(VoicePhrases.paceWords(6, 0), 'six minutes flat');
    });
    test('heart rate like a runner says it', () {
      expect(VoicePhrases.bpmWords(152), 'one fifty-two');
      expect(VoicePhrases.bpmWords(105), 'one oh five');
      expect(VoicePhrases.bpmWords(100), 'one hundred');
      expect(VoicePhrases.bpmWords(98), 'ninety-eight');
    });
    test('distance', () {
      expect(VoicePhrases.distanceWords(56), 'five point six kilometres');
      expect(VoicePhrases.distanceWords(10), 'one kilometre');
      expect(VoicePhrases.distanceWords(3), 'zero point three kilometres');
    });
  });

  test('catalogue size stays reasonable (app download size)', () {
    // ~4,400 clips ≈ 27 MB (walking paces, long ghost gaps, big heart-rate
    // differences). Raise deliberately if new features need more.
    expect(catalogue.length, inInclusiveRange(2000, 5000));
  });

  group('every clip an announcement asks for exists', () {
    test('fixed phrases', () {
      for (final key in VoicePhrases.fixed.keys) {
        expect(catalogue, contains(key));
      }
    });

    test('splits across realistic ranges', () {
      for (var km = 1; km <= 42; km++) {
        for (final secs in [130, 240, 332, 360, 599, 905, 1199]) {
          for (final hr in [null, 95, 152, 188]) {
            final u = Spoken.splitUtterance(
              km: km,
              duration: Duration(seconds: secs),
              avgHr: hr,
            );
            expect(u.clips, isNotEmpty, reason: u.text);
            for (final c in u.clips) {
              expect(catalogue, contains(c), reason: '$c for "${u.text}"');
            }
          }
        }
      }
    });

    test('finish announcements', () {
      for (final metres in [40.0, 950.0, 5023.0, 21097.0, 42195.0]) {
        for (final d in [
          const Duration(seconds: 45),
          const Duration(minutes: 25, seconds: 3),
          const Duration(hours: 1, minutes: 2),
          const Duration(hours: 3, minutes: 59, seconds: 59),
        ]) {
          final u = Spoken.finishUtterance(metres: metres, moving: d);
          expect(u.clips, hasLength(3), reason: u.text);
          for (final c in u.clips) {
            expect(catalogue, contains(c), reason: '$c for "${u.text}"');
          }
        }
      }
    });

    test('an out-of-range part is left out, never read by another voice', () {
      // 1:30/km pace is outside the recorded range: only the km is said.
      final u = Spoken.splitUtterance(
        km: 1,
        duration: const Duration(seconds: 90),
      );
      expect(u.clips, ['km_1']);
    });
  });
}
