import '../../../sensors/audio/voice_phrases.dart';
import 'ghost.dart';

/// What GhostLap says, as clips plus fallback text.
abstract final class GhostPhrases {
  static Utterance _f(String key) =>
      Utterance(VoicePhrases.ghostFixed[key]!, [key]);

  static Utterance pb() => _f('ghost_pb');

  /// "Racing your ghost from Tuesday." / "…your best time on this route."
  static Utterance racing({
    required DateTime ghostDate,
    required DateTime now,
    required bool isBest,
  }) {
    if (isBest) return _f('ghost_racing_best');
    if (now.difference(ghostDate).inDays < 7) {
      final key = VoicePhrases.ghostRacingDayKey(ghostDate.weekday);
      final day = VoicePhrases.weekdays[ghostDate.weekday - 1];
      return Utterance(
        'Racing your ghost from ${day[0].toUpperCase()}${day.substring(1)}.',
        [key],
      );
    }
    return _f('ghost_racing_earlier');
  }

  /// The comparison, filtered by what the user wants to hear.
  static Utterance comparison(
    GhostComparison c, {
    bool includeGap = true,
    bool includeHr = true,
  }) {
    final texts = <String>[];
    final clips = <String>[];
    var allClips = true;

    if (includeGap) {
      final s = c.gapSeconds;
      if (s.abs() <= 1) {
        texts.add('Level with your ghost.');
        clips.add('ghost_level');
      } else {
        final n = s.abs();
        final ahead = s > 0;
        texts.add(
          'You\'re $n seconds ${ahead ? 'ahead of' : 'behind'} your ghost.',
        );
        if (n <= VoicePhrases.maxGhostGapS) {
          clips.add(
            ahead
                ? VoicePhrases.ghostAheadKey(n)
                : VoicePhrases.ghostBehindKey(n),
          );
        } else {
          allClips = false;
        }
        if (!ahead && n >= 10) {
          texts.add('Pick it up!');
          clips.add('ghost_pick_up');
        }
      }
    }

    final hr = c.hrDiff;
    if (includeHr && hr != null) {
      if (hr == 0) {
        texts.add('Same heart rate as last time.');
        clips.add('ghost_hr_same');
      } else {
        final n = hr.abs();
        texts.add(
          'And your heart rate is $n beats ${hr < 0 ? 'lower' : 'higher'}.',
        );
        if (n <= VoicePhrases.maxGhostHrDiff) {
          clips.add(
            hr < 0
                ? VoicePhrases.ghostHrLowerKey(n)
                : VoicePhrases.ghostHrHigherKey(n),
          );
        } else {
          allClips = false;
        }
      }
    }
    return Utterance(texts.join(' '), allClips ? clips : const []);
  }
}
