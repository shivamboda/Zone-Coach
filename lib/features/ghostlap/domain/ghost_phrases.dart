import '../../../sensors/audio/voice_phrases.dart';
import 'ghost.dart';

/// What GhostLap says, as clips plus fallback text.
abstract final class GhostPhrases {
  static Utterance _f(String key) =>
      Utterance(VoicePhrases.ghostFixed[key]!, [key]);

  static Utterance pb() => _f('ghost_pb');

  /// The runner left the ghost's course.
  static Utterance stopped() => _f('ghost_stopped');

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

  /// The comparison, filtered by what the user wants to hear. Always made
  /// of natural-voice clips: exact up to 5 minutes, then whole minutes, then
  /// "well ahead/behind". Heart-rate differences beyond the recorded range
  /// are left out rather than spoken another way.
  static Utterance comparison(
    GhostComparison c, {
    bool includeGap = true,
    bool includeHr = true,
  }) {
    final texts = <String>[];
    final clips = <String>[];

    if (includeGap) {
      final s = c.gapSeconds;
      final n = s.abs();
      final ahead = s > 0;
      if (n <= 1) {
        texts.add('Level with your ghost.');
        clips.add('ghost_level');
      } else if (n <= VoicePhrases.maxGhostGapS) {
        texts.add(
          'You\'re ${VoicePhrases.gapWords(n)} '
          '${ahead ? 'ahead of' : 'behind'} your ghost.',
        );
        clips.add(
          ahead
              ? VoicePhrases.ghostAheadKey(n)
              : VoicePhrases.ghostBehindKey(n),
        );
      } else {
        final m = (n / 60).round();
        if (m <= VoicePhrases.maxGhostGapMin) {
          texts.add(
            'You\'re about $m minutes ${ahead ? 'ahead of' : 'behind'} '
            'your ghost.',
          );
          clips.add(
            ahead
                ? VoicePhrases.ghostAheadMinKey(m)
                : VoicePhrases.ghostBehindMinKey(m),
          );
        } else {
          final key = ahead ? 'ghost_far_ahead' : 'ghost_far_behind';
          texts.add(VoicePhrases.ghostFixed[key]!);
          clips.add(key);
        }
      }
      // Only push when the ghost is catchable; minutes behind, it just nags.
      if (!ahead && n >= 10 && n <= 120) {
        texts.add('Pick it up!');
        clips.add('ghost_pick_up');
      }
    }

    final hr = c.hrDiff;
    if (includeHr && hr != null) {
      final n = hr.abs();
      if (hr == 0) {
        texts.add('Same heart rate as last time.');
        clips.add('ghost_hr_same');
      } else if (n <= VoicePhrases.maxGhostHrDiff) {
        texts.add(
          'And your heart rate is $n beats ${hr < 0 ? 'lower' : 'higher'}.',
        );
        clips.add(
          hr < 0
              ? VoicePhrases.ghostHrLowerKey(n)
              : VoicePhrases.ghostHrHigherKey(n),
        );
      }
    }
    return Utterance(texts.join(' '), clips);
  }
}
