import '../../../sensors/audio/voice_phrases.dart';
import 'zone_coach.dart';

/// What Zone Coach says, as natural-voice clips plus fallback text.
abstract final class CoachPhrases {
  static Utterance _fixed(String key) =>
      Utterance(VoicePhrases.fixed[key]!, [key]);

  static Utterance start(int targetZone) => Utterance(
    'Zone coach is on. Target, zone $targetZone.',
    [VoicePhrases.zoneTargetKey(targetZone)],
  );

  /// Said when the runner changes the target zone mid-run.
  static Utterance changed(int targetZone) => Utterance(
    'New target, zone $targetZone.',
    [VoicePhrases.zoneChangedKey(targetZone)],
  );

  static Utterance forEvent(CoachEvent e) => switch (e) {
    AboveZone(repeat: false) => _fixed('zone_above'),
    AboveZone(repeat: true) => _fixed('zone_still_above'),
    HrFalling() => _fixed('zone_coming_down'),
    TryWalking() => _fixed('zone_try_walking'),
    BelowZone(repeat: false) => _fixed('zone_below'),
    BelowZone(repeat: true) => _fixed('zone_still_below'),
    BackInZone(:final zone) => Utterance(
      'Back in zone $zone. Keep it steady.',
      [VoicePhrases.zoneBackKey(zone)],
    ),
    InZoneStreak(:final minutes) =>
      VoicePhrases.streakMinutes.contains(minutes)
          ? Utterance('Great work. $minutes minutes in your target zone.', [
              VoicePhrases.zoneStreakKey(minutes),
            ])
          : Utterance('Great work. Still in your target zone.', [
              VoicePhrases.zoneStreakLongKey,
            ]),
  };
}
