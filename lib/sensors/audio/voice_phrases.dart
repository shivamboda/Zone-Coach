/// The pre-recorded voice catalogue.
///
/// Every announcement is built from clips listed here. The same catalogue is
/// exported to `tools/voice_pack/phrases.json` (see
/// `tool/export_voice_phrases.dart`), where a script renders each clip with
/// the Kokoro neural voice. So this file is the single source of truth for
/// both the app and the generator.
///
/// Pure Dart (no Flutter imports) so the export script can run it.
library;

/// Something to say: [text] for the phone's TTS fallback, [clips] for the
/// natural pre-recorded voice. If any clip is missing, the text is spoken.
class Utterance {
  const Utterance(this.text, this.clips);
  final String text;
  final List<String> clips;
}

abstract final class VoicePhrases {
  // ---- ranges covered by clips (outside them, TTS fallback) ----
  static const maxKm = 100;
  static const paceMinutes = (2, 30); // walking pace included
  static const hrRange = (30, 230);
  static const maxDistanceTenths = 600; // 60.0 km
  static const maxHours = 5;

  // ---- fixed sentences ----
  static const fixed = <String, String>{
    'run_started': 'Run started.',
    'workout_started': 'Workout started.',
    'no_sensor': 'No heart rate sensor selected.',
    'coach_off': 'Zone coach is off.',
    'hr_none':
        'No heart rate yet. Check your sensor is on, and sharing heart '
        'rate.',
    'hr_bluetooth_off': 'Bluetooth is off. Turn it on to get your heart rate.',
    'hr_found': 'Heart rate connected.',
    'hr_lost': 'Heart rate signal lost.',
    'hr_back': 'Heart rate signal back.',
    'gps_lost': 'GPS signal lost. Distance paused.',
    'gps_back': 'GPS signal back.',
    'paused': 'Paused.',
    'resumed': 'Resumed.',
    'run_finished': 'Run finished.',
    'workout_finished': 'Workout finished.',
    'sample': 'This is how Zone Coach will sound on your run.',
    // Zone Coach
    'zone_above': 'Above your zone. Ease off, and give it a minute to settle.',
    'zone_still_above':
        'Still above your zone. Slow down and relax your '
        'breathing.',
    'zone_coming_down': 'Heart rate is coming down. Hold this pace.',
    'zone_try_walking': 'Time for a walk break. Walk for a minute and let your heart rate settle.',
    'zone_below': 'Below your zone. Pick it up a little.',
    'zone_still_below': 'Still below your zone. Push a little harder.',
  };

  /// Recovery test phrases (beyond the fixed ones below).
  static const recoveryFixed = <String, String>{
    'rec_start_passive':
        'Recovery test started. Stand still and breathe normally.',
    'rec_start_active': 'Recovery test started. Walk easily.',
    'rec_start_active_easy':
        'Recovery test started. Keep moving, nice and easy.',
    'rec_no_hr':
        'Can\'t start a recovery test. There\'s no recent heart rate reading.',
    'rec_one_minute': 'One minute.',
    'rec_complete': 'Recovery test complete.',
    'rec_incomplete':
        'Recovery test incomplete. The heart rate signal dropped out.',
    'rec_cancelled': 'Recovery test cancelled.',
    'rec_rose':
        'Recovery test not counted. Your heart rate went up instead of '
        'down.',
    'rec_start_after_run':
        'Recovery check. Stand still or walk easy for two minutes.',
    'rec_see_app': 'Recovery test complete. Check the app for your result.',
  };
  static const maxDrop60 = 90;
  static const maxDrop120 = 120;
  static String drop1Key(int n) => 'rec_drop1_$n';
  static String drop2Key(int n) => 'rec_drop2_$n';

  // ---- GhostLap ----
  static const ghostFixed = <String, String>{
    'ghost_level': 'Level with your ghost.',
    'ghost_pick_up': 'Pick it up!',
    'ghost_hr_same': 'Same heart rate as last time.',
    'ghost_racing_best': 'Racing your best time on this route.',
    'ghost_racing_earlier': 'Racing your ghost from an earlier run.',
    'ghost_stopped': 'You\'re on a different route. Ghost race stopped.',
    'ghost_pb': 'New personal best on this route!',
    'ghost_far_ahead': 'You\'re well ahead of your ghost.',
    'ghost_far_behind': 'You\'re well behind your ghost today.',
  };
  static const weekdays = [
    'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', //
    'sunday',
  ];

  /// Exact gaps up to this many seconds ("2 minutes 23 seconds").
  static const maxGhostGapS = 299;

  /// Beyond that, whole minutes ("about 6 minutes") up to this many;
  /// further still, "well ahead / behind".
  static const maxGhostGapMin = 90;
  static const maxGhostHrDiff = 120;
  static String ghostAheadMinKey(int m) => 'ghost_ahead_min_$m';
  static String ghostBehindMinKey(int m) => 'ghost_behind_min_$m';
  static String ghostAheadKey(int s) => 'ghost_ahead_$s';
  static String ghostBehindKey(int s) => 'ghost_behind_$s';
  static String ghostHrLowerKey(int n) => 'ghost_hr_lower_$n';
  static String ghostHrHigherKey(int n) => 'ghost_hr_higher_$n';
  static String ghostRacingDayKey(int weekday) =>
      'ghost_racing_${weekdays[weekday - 1]}';

  static String zoneBackKey(int zone) => 'zone_back_$zone';
  static String zoneTargetKey(int zone) => 'zone_target_$zone';
  static String zoneChangedKey(int zone) => 'zone_changed_$zone';
  static String zoneStreakKey(int minutes) => 'zone_streak_$minutes';

  /// Praise is given every 5 minutes, up to an hour.
  static final streakMinutes = [for (var m = 5; m <= 240; m += 5) m];
  static const zoneStreakLongKey = 'zone_streak_long';

  // ---- keys ----
  static String kmKey(int n) => 'km_$n';
  static String splitKey(int m, int s) => 'split_${m}_$s';
  static String hrKey(int bpm) => 'hr_$bpm';
  static String distanceKey(int tenths) => 'dist_$tenths';
  static String secondsKey(int s) => 'time_s_$s';
  static String minutesKey(int m) => 'time_m_$m';
  static String hoursKey(int h, int m) => 'time_h_${h}_$m';

  /// Every clip key → the exact text the voice model should say.
  static Map<String, String> catalogue() {
    final c = <String, String>{...fixed, ...recoveryFixed, ...ghostFixed};
    c[zoneStreakLongKey] = 'Great work. Still in your target zone.';
    for (var s = 1; s <= maxGhostGapS; s++) {
      final secs = gapWords(s);
      c[ghostAheadKey(s)] = 'You\'re $secs ahead of your ghost.';
      c[ghostBehindKey(s)] = 'You\'re $secs behind your ghost.';
    }
    for (var m = 5; m <= maxGhostGapMin; m++) {
      c[ghostAheadMinKey(m)] =
          'You\'re about ${words(m)} minutes ahead of your ghost.';
      c[ghostBehindMinKey(m)] =
          'You\'re about ${words(m)} minutes behind your ghost.';
    }
    for (var n = 1; n <= maxGhostHrDiff; n++) {
      final beats = '${words(n)} ${n == 1 ? 'beat' : 'beats'}';
      c[ghostHrLowerKey(n)] = 'And your heart rate is $beats lower.';
      c[ghostHrHigherKey(n)] = 'And your heart rate is $beats higher.';
    }
    for (var d = 1; d <= 7; d++) {
      final day = weekdays[d - 1];
      c[ghostRacingDayKey(d)] =
          'Racing your ghost from ${day[0].toUpperCase()}${day.substring(1)}.';
    }
    for (var n = 0; n <= maxDrop60; n++) {
      c[drop1Key(n)] =
          'Your heart rate dropped ${words(n)} '
          '${n == 1 ? 'beat' : 'beats'} in the first minute.';
    }
    for (var n = 0; n <= maxDrop120; n++) {
      c[drop2Key(n)] =
          'And ${words(n)} ${n == 1 ? 'beat' : 'beats'} after two minutes.';
    }
    for (var z = 1; z <= 5; z++) {
      c[zoneBackKey(z)] = 'Back in zone ${words(z)}. Keep it steady.';
      c[zoneTargetKey(z)] = 'Zone coach is on. Target, zone ${words(z)}.';
      c[zoneChangedKey(z)] = 'New target, zone ${words(z)}.';
    }
    for (final m in streakMinutes) {
      c[zoneStreakKey(m)] =
          'Great work. ${_cap(words(m))} minutes in your target zone.';
    }
    for (var n = 1; n <= maxKm; n++) {
      c[kmKey(n)] = '${_cap(words(n))} ${n == 1 ? 'kilometre' : 'kilometres'}.';
    }
    for (var m = paceMinutes.$1; m <= paceMinutes.$2; m++) {
      for (var s = 0; s < 60; s++) {
        c[splitKey(m, s)] = 'Split, ${paceWords(m, s)}.';
      }
    }
    for (var b = hrRange.$1; b <= hrRange.$2; b++) {
      c[hrKey(b)] = 'Heart rate, ${bpmWords(b)}.';
    }
    for (var t = 0; t <= maxDistanceTenths; t++) {
      c[distanceKey(t)] = '${_cap(distanceWords(t))}.';
    }
    for (var s = 1; s < 60; s++) {
      c[secondsKey(s)] = 'Time, ${words(s)} ${s == 1 ? 'second' : 'seconds'}.';
    }
    for (var m = 1; m < 60; m++) {
      c[minutesKey(m)] = 'Time, ${words(m)} ${m == 1 ? 'minute' : 'minutes'}.';
    }
    for (var h = 1; h <= maxHours; h++) {
      for (var m = 0; m < 60; m++) {
        final hours = '${words(h)} ${h == 1 ? 'hour' : 'hours'}';
        c[hoursKey(h, m)] = m == 0
            ? 'Time, $hours.'
            : 'Time, $hours ${words(m)} ${m == 1 ? 'minute' : 'minutes'}.';
      }
    }
    return c;
  }

  // ---- spoken-number helpers (what runners actually say) ----

  /// "forty seconds", "one minute", "two minutes twenty-three seconds".
  static String gapWords(int s) {
    if (s < 60) return '${words(s)} ${s == 1 ? 'second' : 'seconds'}';
    final m = s ~/ 60;
    final r = s % 60;
    final mins = '${words(m)} ${m == 1 ? 'minute' : 'minutes'}';
    if (r == 0) return mins;
    return '$mins ${words(r)} ${r == 1 ? 'second' : 'seconds'}';
  }

  static const _ones = [
    'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
    'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
    'sixteen', 'seventeen', 'eighteen', 'nineteen',
  ];
  static const _tens = [
    '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', //
    'eighty', 'ninety',
  ];

  /// 0–999 in words: 42 → "forty-two", 105 → "one hundred and five".
  static String words(int n) {
    assert(n >= 0 && n < 1000);
    if (n < 20) return _ones[n];
    if (n < 100) {
      final t = _tens[n ~/ 10];
      return n % 10 == 0 ? t : '$t-${_ones[n % 10]}';
    }
    final rest = n % 100;
    final h = '${_ones[n ~/ 100]} hundred';
    return rest == 0 ? h : '$h and ${words(rest)}';
  }

  /// Pace "5:32" → "five thirty-two"; "5:05" → "five oh five";
  /// "5:00" → "five minutes flat".
  static String paceWords(int m, int s) {
    if (s == 0) return '${words(m)} minutes flat';
    if (s < 10) return '${words(m)} oh ${words(s)}';
    return '${words(m)} ${words(s)}';
  }

  /// Heart rate the way runners say it: 152 → "one fifty-two",
  /// 105 → "one oh five", 100 → "one hundred", 98 → "ninety-eight".
  static String bpmWords(int b) {
    if (b < 100) return words(b);
    final h = words(b ~/ 100);
    final r = b % 100;
    if (r == 0) return '$h hundred';
    if (r < 10) return '$h oh ${words(r)}';
    return '$h ${words(r)}';
  }

  /// 56 tenths → "five point six kilometres"; 50 → "five kilometres".
  static String distanceWords(int tenths) {
    final whole = tenths ~/ 10;
    final frac = tenths % 10;
    final unit = tenths == 10 ? 'kilometre' : 'kilometres';
    return frac == 0
        ? '${words(whole)} $unit'
        : '${words(whole)} point ${words(frac)} $unit';
  }

  static String _cap(String s) => s[0].toUpperCase() + s.substring(1);
}
