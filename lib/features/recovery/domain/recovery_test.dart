import '../../../core/database/tables.dart';

/// One heart-rate recovery measurement, taken during a run.
///
/// Method (fixed, so sessions are comparable):
/// * **Start HR** = the highest heart rate in the 10 s before the runner taps
///   "Recovery test" (their effort peak).
/// * **HR at 60 s / 120 s** = the median of readings within ±3 s of each
///   mark. Median, not a single reading, so one noisy value can't skew it.
/// * If fewer than [minSamplesPerMark] readings fall in a window, that value
///   is **missing** — never interpolated or guessed — and the session is
///   marked incomplete (excluded from trends and personal bests).
/// * Recovery = start − later value (bigger drop = faster recovery).
/// * **Active** (walking) and **passive** (standing) tests are stored
///   separately and never mixed in trends.
///
/// This is a training indicator, not a medical measurement.
class RecoveryTest {
  RecoveryTest({
    required this.startedAt,
    required this.mode,
    required List<(DateTime, int)> recentSamples,
    this.minSamplesPerMark = 2,
  }) {
    final from = startedAt.subtract(const Duration(seconds: 10));
    final peak = recentSamples
        .where((s) => !s.$1.isBefore(from) && !s.$1.isAfter(startedAt))
        .map((s) => s.$2)
        .fold<int?>(null, (m, v) => m == null || v > m ? v : m);
    startHr = peak;
  }

  static const window = Duration(seconds: 3);
  static const firstMark = Duration(seconds: 60);
  static const secondMark = Duration(seconds: 120);

  final DateTime startedAt;
  final RecoveryMode mode;
  final int minSamplesPerMark;

  /// Null if there was no reading in the 10 s before starting — then the
  /// test cannot run at all.
  late final int? startHr;

  final _samples = <(DateTime, int)>[];

  bool get canStart => startHr != null;

  void addSample(int bpm, DateTime at) {
    if (at.isBefore(startedAt)) return;
    _samples.add((at, bpm));
  }

  Duration elapsed(DateTime now) => now.difference(startedAt);

  /// True once enough time has passed to read the value at [mark].
  bool isMarkDue(Duration mark, DateTime now) =>
      now.difference(startedAt) >= mark + window;

  bool isFinished(DateTime now) => isMarkDue(secondMark, now);

  /// Median of readings within ±3 s of [mark], or null if too few.
  int? valueAt(Duration mark) {
    final centre = startedAt.add(mark);
    final inWindow =
        _samples
            .where((s) => s.$1.difference(centre).abs() <= window)
            .map((s) => s.$2)
            .toList()
          ..sort();
    if (inWindow.length < minSamplesPerMark) return null;
    final mid = inWindow.length ~/ 2;
    return inWindow.length.isOdd
        ? inWindow[mid]
        : ((inWindow[mid - 1] + inWindow[mid]) / 2).round();
  }

  int? get hr60 => valueAt(firstMark);
  int? get hr120 => valueAt(secondMark);
  int? get drop60 => startHr == null || hr60 == null ? null : startHr! - hr60!;
  int? get drop120 =>
      startHr == null || hr120 == null ? null : startHr! - hr120!;

  /// Heart rate went up instead of down (kept moving hard, or a bad
  /// reading at the start). Not a recovery, so not counted.
  bool get rose =>
      (drop60 != null && drop60! < 0) || (drop120 != null && drop120! < 0);

  RecoveryStatus get status => hr60 != null && hr120 != null && !rose
      ? RecoveryStatus.complete
      : RecoveryStatus.incomplete;

  /// Latest reading (for the live display), or null.
  int? get latestBpm => _samples.isEmpty ? null : _samples.last.$2;
}

/// A drop as a share of the starting heart rate: 41 from 151 is 27 %.
/// Makes tests from different efforts easier to compare.
int dropPercent(int startHr, int drop) =>
    startHr <= 0 ? 0 : (drop * 100 / startHr).round();

/// "−41", or "+5" if heart rate went up.
String formatDrop(int drop) => drop >= 0 ? '−$drop' : '+${-drop}';

/// Summary statistics for the Recovery tab.
class RecoveryStats {
  const RecoveryStats({
    required this.best60,
    required this.best120,
    required this.avg60,
    required this.avg120,
    required this.count,
  });

  final int? best60;
  final int? best120;
  final double? avg60;
  final double? avg120;
  final int count;

  /// Stats over complete sessions only. [drops] are (drop60, drop120).
  static RecoveryStats of(List<(int, int)> drops) {
    if (drops.isEmpty) {
      return const RecoveryStats(
        best60: null,
        best120: null,
        avg60: null,
        avg120: null,
        count: 0,
      );
    }
    final d60 = drops.map((d) => d.$1).toList();
    final d120 = drops.map((d) => d.$2).toList();
    return RecoveryStats(
      best60: d60.reduce((a, b) => a > b ? a : b),
      best120: d120.reduce((a, b) => a > b ? a : b),
      avg60: d60.reduce((a, b) => a + b) / d60.length,
      avg120: d120.reduce((a, b) => a + b) / d120.length,
      count: drops.length,
    );
  }
}
