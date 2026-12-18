import '../../../core/database/tables.dart';
import '../../../sensors/audio/voice_phrases.dart';

/// What the Recovery Tracker says, as clips plus fallback text.
abstract final class RecoveryPhrases {
  static Utterance _f(String key) =>
      Utterance(VoicePhrases.recoveryFixed[key]!, [key]);

  /// [walking]: active recovery means walking (outdoors, treadmill); on an
  /// elliptical or bike it means moving easily on the machine.
  static Utterance started(RecoveryMode mode, {bool walking = true}) =>
      _f(switch (mode) {
        RecoveryMode.passive => 'rec_start_passive',
        RecoveryMode.afterRun => 'rec_start_after_run',
        RecoveryMode.active =>
          walking ? 'rec_start_active' : 'rec_start_active_easy',
      });
  static Utterance rose() => _f('rec_rose');
  static Utterance noHeartRate() => _f('rec_no_hr');
  static Utterance cancelled() => _f('rec_cancelled');
  static Utterance incomplete() => _f('rec_incomplete');

  static Utterance oneMinute(int? hr) {
    final (lo, hi) = VoicePhrases.hrRange;
    if (hr == null) return _f('rec_one_minute');
    return Utterance('One minute. Heart rate $hr.', [
      'rec_one_minute',
      if (hr >= lo && hr <= hi) VoicePhrases.hrKey(hr),
    ]);
  }

  static Utterance result(int drop60, int drop120) {
    final text =
        'Recovery test complete. Your heart rate dropped $drop60 beats in '
        'the first minute. And $drop120 beats after two minutes.';
    final ok =
        drop60 >= 0 &&
        drop60 <= VoicePhrases.maxDrop60 &&
        drop120 >= 0 &&
        drop120 <= VoicePhrases.maxDrop120;
    return Utterance(
      text,
      ok
          ? [
              'rec_complete',
              VoicePhrases.drop1Key(drop60),
              VoicePhrases.drop2Key(drop120),
            ]
          : ['rec_see_app'],
    );
  }
}
