import '../../../sensors/audio/voice_phrases.dart';

/// Turns numbers into short phrases that sound natural through earbuds.
/// Text-to-speech reads "5:32" inconsistently, so we spell durations out.
abstract final class Spoken {
  /// e.g. 332 s/km → "5 32"; 300 → "5 minutes flat".
  static String pace(double secPerKm) {
    final s = secPerKm.round();
    final m = s ~/ 60;
    final r = s % 60;
    if (r == 0) return '$m minutes flat';
    return '$m ${r.toString().padLeft(2, '0')}';
  }

  /// e.g. 1h 2m 5s → "1 hour 2 minutes"; 5m 32s → "5 minutes 32".
  static String duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    final parts = <String>[];
    if (h > 0) parts.add('$h ${h == 1 ? 'hour' : 'hours'}');
    if (m > 0 || h > 0) parts.add('$m ${m == 1 ? 'minute' : 'minutes'}');
    if (h == 0) {
      parts.add(m == 0 ? '$s seconds' : '$s');
    }
    return parts.join(' ');
  }

  /// e.g. 5023 m → "5 kilometres"; 5600 → "5.6 kilometres".
  static String distance(double metres) {
    final km = metres / 1000;
    final rounded = (km * 10).floor() / 10;
    final text = rounded == rounded.roundToDouble()
        ? rounded.toStringAsFixed(0)
        : rounded.toStringAsFixed(1);
    return '$text ${text == '1' ? 'kilometre' : 'kilometres'}';
  }

  static String split({
    required int km,
    required Duration duration,
    int? avgHr,
  }) {
    final b = StringBuffer(
      '$km ${km == 1 ? 'kilometre' : 'kilometres'}. '
      'Split ${pace(duration.inMilliseconds / 1000)}.',
    );
    if (avgHr != null) b.write(' Heart rate $avgHr.');
    return b.toString();
  }

  // ---- utterances: text + matching pre-recorded clips ----

  static Utterance fixed(String key) =>
      Utterance(VoicePhrases.fixed[key]!, [key]);

  /// "2 kilometres. Split 5 32. Heart rate 152."
  static Utterance splitUtterance({
    required int km,
    required Duration duration,
    int? avgHr,
  }) {
    final text = split(km: km, duration: duration, avgHr: avgHr);
    final secs = (duration.inMilliseconds / 1000).round();
    final m = secs ~/ 60;
    final s = secs % 60;
    final (minM, maxM) = VoicePhrases.paceMinutes;
    final (minHr, maxHr) = VoicePhrases.hrRange;
    final ok =
        km >= 1 &&
        km <= VoicePhrases.maxKm &&
        m >= minM &&
        m <= maxM &&
        (avgHr == null || (avgHr >= minHr && avgHr <= maxHr));
    return Utterance(
      text,
      ok
          ? [
              VoicePhrases.kmKey(km),
              VoicePhrases.splitKey(m, s),
              if (avgHr != null) VoicePhrases.hrKey(avgHr),
            ]
          : const [],
    );
  }

  /// "Run finished. 5.6 kilometres. Time 25 minutes." Time is rounded down
  /// to whole minutes (seconds only under a minute) — enough when spoken.
  static Utterance finishUtterance({
    required double metres,
    required Duration moving,
    bool withDistance = true,
  }) {
    final tenths = (metres / 100).floor();
    final h = moving.inHours;
    final m = moving.inMinutes % 60;
    final s = moving.inSeconds;
    final String timeText;
    final String? timeKey;
    if (moving.inMinutes == 0) {
      timeText = '$s ${s == 1 ? 'second' : 'seconds'}';
      timeKey = s >= 1 ? VoicePhrases.secondsKey(s) : null;
    } else if (h == 0) {
      timeText = '$m ${m == 1 ? 'minute' : 'minutes'}';
      timeKey = VoicePhrases.minutesKey(m);
    } else {
      timeText =
          '$h ${h == 1 ? 'hour' : 'hours'}'
          '${m == 0 ? '' : ' $m ${m == 1 ? 'minute' : 'minutes'}'}';
      timeKey = h <= VoicePhrases.maxHours ? VoicePhrases.hoursKey(h, m) : null;
    }
    if (!withDistance) {
      return Utterance('Run finished. Time $timeText.', [
        if (timeKey != null) ...['run_finished', timeKey],
      ]);
    }
    final text = 'Run finished. ${distance(metres)}. Time $timeText.';
    final ok = tenths <= VoicePhrases.maxDistanceTenths && timeKey != null;
    return Utterance(
      text,
      ok
          ? ['run_finished', VoicePhrases.distanceKey(tenths), timeKey]
          : const [],
    );
  }
}
