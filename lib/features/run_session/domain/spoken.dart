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
}
