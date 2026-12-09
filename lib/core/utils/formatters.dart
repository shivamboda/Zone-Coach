/// Pure formatting helpers for run metrics. Kept free of Flutter imports so
/// they are trivially unit-testable.
abstract final class Fmt {
  /// Metres → kilometres with two decimals, e.g. 12403 → "12.40".
  static String km(double metres) => (metres / 1000).toStringAsFixed(2);

  /// Milliseconds → "m:ss" or "h:mm:ss".
  static String duration(int ms) {
    final total = (ms / 1000).floor();
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    final ss = s.toString().padLeft(2, '0');
    if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$ss';
    return '$m:$ss';
  }

  /// Pace in seconds per km → "m:ss". Returns "--:--" when pace is unknown
  /// or meaningless (stationary / slower than 30 min/km).
  static String pace(double? secondsPerKm) {
    if (secondsPerKm == null ||
        secondsPerKm.isNaN ||
        secondsPerKm <= 0 ||
        secondsPerKm > 1800) {
      return '--:--';
    }
    final rounded = secondsPerKm.round();
    final m = rounded ~/ 60;
    final s = (rounded % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  /// Average pace (s/km) from distance and moving time; null if undefined.
  static double? paceFrom({required double metres, required int movingMs}) {
    if (metres < 10 || movingMs <= 0) return null;
    return (movingMs / 1000) / (metres / 1000);
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  /// "Morning run", "Evening elliptical workout"… from the start time and
  /// what kind of session it was ([noun], see RunActivity.noun).
  static String runTitle(DateTime start, {String noun = 'run'}) {
    final h = start.hour;
    final part = h >= 5 && h < 12
        ? 'Morning'
        : h >= 12 && h < 17
        ? 'Afternoon'
        : h >= 17 && h < 21
        ? 'Evening'
        : 'Night';
    return '$part $noun';
  }

  /// e.g. "Tue 3 Dec".
  static String shortDate(DateTime d) =>
      '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
}
