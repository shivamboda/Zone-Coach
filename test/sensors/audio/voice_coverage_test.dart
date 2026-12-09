import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/core/database/tables.dart';
import 'package:zone_coach/features/ghostlap/domain/ghost.dart';
import 'package:zone_coach/features/ghostlap/domain/ghost_phrases.dart';
import 'package:zone_coach/features/recovery/domain/recovery_phrases.dart';
import 'package:zone_coach/features/run_session/domain/spoken.dart';
import 'package:zone_coach/features/zone_coach/domain/coach_phrases.dart';
import 'package:zone_coach/features/zone_coach/domain/zone_coach.dart';
import 'package:zone_coach/sensors/audio/voice_phrases.dart';

/// The app has one voice: the natural clips. These tests sweep every phrase
/// builder over far wider ranges than real runs produce and check that each
/// result is made only of clips in the catalogue (which
/// natural_voice_assets_test checks are bundled). If one fails, a number
/// would be skipped on a run: add clips in VoicePhrases.
void main() {
  final catalogue = VoicePhrases.catalogue().keys.toSet();

  void covered(Utterance u) {
    expect(u.clips, isNotEmpty, reason: 'nothing to say for "${u.text}"');
    final missing = u.clips.where((c) => !catalogue.contains(c)).toList();
    expect(missing, isEmpty, reason: '"${u.text}" needs $missing');
  }

  test('ghost comparisons: any gap and heart-rate difference', () {
    for (var gap = -7200; gap <= 7200; gap += 7) {
      for (final hr in [null, -200, -121, -120, -46, -1, 0, 1, 46, 120, 200]) {
        covered(
          GhostPhrases.comparison(
            GhostComparison(
              atDistanceM: 750,
              gapSeconds: gap,
              gapMetres: 0,
              hrDiff: hr,
            ),
          ),
        );
      }
    }
  });

  test('ghost wording is human, and only pushes when catchable', () {
    String say(int gap) => GhostPhrases.comparison(
      GhostComparison(atDistanceM: 250, gapSeconds: gap, gapMetres: 0),
    ).text;
    expect(say(-45), contains('Pick it up!')); // catchable: push
    expect(say(-143), isNot(contains('Pick it up!'))); // minutes back: don't
    expect(
      say(-143),
      "You're two minutes twenty-three seconds behind your ghost.",
    );
    expect(say(-400), "You're about 7 minutes behind your ghost.");
    expect(say(-9000), "You're well behind your ghost today.");
    expect(say(45), "You're forty-five seconds ahead of your ghost.");
    expect(VoicePhrases.gapWords(143), 'two minutes twenty-three seconds');
  });

  test('splits: any km, pace (walking included) and heart rate', () {
    for (var km = 1; km <= 100; km += 3) {
      for (var secs = 60; secs <= 4000; secs += 37) {
        for (final hr in [null, 20, 30, 150, 230, 250]) {
          covered(
            Spoken.splitUtterance(
              km: km,
              duration: Duration(seconds: secs),
              avgHr: hr,
            ),
          );
        }
      }
    }
  });

  test('finish: outdoor and treadmill, short to ultra', () {
    for (final m in [0.0, 50, 800, 5000, 42195, 59999, 80000]) {
      for (final s in [5, 59, 600, 3599, 7200, 18000, 30000]) {
        for (final indoor in [false, true]) {
          for (final workout in [false, true]) {
            covered(
              Spoken.finishUtterance(
                metres: m.toDouble(),
                moving: Duration(seconds: s),
                withDistance: !indoor,
                workout: workout,
              ),
            );
          }
        }
      }
    }
  });

  test('recovery: any drops and heart rate', () {
    for (var d1 = -20; d1 <= 150; d1 += 3) {
      for (var d2 = -20; d2 <= 200; d2 += 7) {
        covered(RecoveryPhrases.result(d1, d2));
      }
    }
    for (final hr in [null, 10, 30, 160, 230, 260]) {
      covered(RecoveryPhrases.oneMinute(hr));
    }
  });

  test('zone coach: every event, streaks up to 6 hours', () {
    final events = <CoachEvent>[
      const AboveZone(repeat: false),
      const AboveZone(repeat: true),
      const BelowZone(repeat: false),
      const BelowZone(repeat: true),
      const HrFalling(),
      const TryWalking(),
      for (var z = 1; z <= 5; z++) BackInZone(z),
      for (var m = 5; m <= 360; m += 5) InZoneStreak(m),
    ];
    for (final e in events) {
      covered(CoachPhrases.forEvent(e));
    }
    for (var z = 1; z <= 5; z++) {
      covered(CoachPhrases.start(z));
    }
  });

  test('ghost race intros for every day', () {
    final now = DateTime(2026, 12, 3);
    for (var d = 0; d < 30; d++) {
      for (final best in [false, true]) {
        covered(
          GhostPhrases.racing(
            ghostDate: now.subtract(Duration(days: d)),
            now: now,
            isBest: best,
          ),
        );
      }
    }
  });

  test('recovery mode phrases', () {
    for (final m in RecoveryMode.values) {
      covered(RecoveryPhrases.started(m));
      covered(RecoveryPhrases.started(m, walking: false));
    }
  });
}
