/// After-the-run calculations from stored samples. Pure functions, tested.
library;

/// A kilometre split computed from stored GPS points.
class StoredSplit {
  const StoredSplit(this.index, this.duration, {this.distanceM = 1000});
  final int index;
  final Duration duration;

  /// 1000 for a full kilometre; less for the final partial split.
  final double distanceM;

  bool get isPartial => distanceM < 1000;

  /// Pace (seconds per km), comparable between full and partial splits.
  double get secPerKm => duration.inMilliseconds / 1000 / (distanceM / 1000);
}

/// Splits from (timestamp, cumulative distance) of accepted GPS points.
/// Each split ends at the first point at or past the kilometre mark, with
/// the crossing time linearly interpolated between the two points.
/// Note: measured on wall-clock time, so a manual pause inside a kilometre
/// makes that split longer.
List<StoredSplit> computeSplits(List<(DateTime, double)> points) {
  if (points.length < 2) return const [];
  final splits = <StoredSplit>[];
  var splitStart = points.first.$1;
  var nextKm = 1;
  for (var i = 1; i < points.length; i++) {
    final (t0, d0) = points[i - 1];
    final (t1, d1) = points[i];
    while (d1 >= nextKm * 1000 && d1 > d0) {
      final frac = (nextKm * 1000 - d0) / (d1 - d0);
      final crossMs =
          t0.millisecondsSinceEpoch +
          (t1.difference(t0).inMilliseconds * frac).round();
      final cross = DateTime.fromMillisecondsSinceEpoch(crossMs);
      splits.add(StoredSplit(nextKm, cross.difference(splitStart)));
      splitStart = cross;
      nextKm++;
    }
  }
  // The leftover distance after the last full km (e.g. the 0.61 of 1.61 km),
  // if it's long enough to give a meaningful pace.
  final (lastT, lastD) = points.last;
  final rest = lastD - (nextKm - 1) * 1000;
  if (splits.isNotEmpty && rest >= 100) {
    splits.add(
      StoredSplit(nextKm, lastT.difference(splitStart), distanceM: rest),
    );
  }
  return splits;
}

/// How well the heart-rate sensor delivered data during a run. This is
/// what answers "does the Fitbit Air keep broadcasting for a whole run?".
class HrQuality {
  const HrQuality({
    required this.sampleCount,
    required this.medianInterval,
    required this.longestGap,
    required this.gapsOver10s,
  });

  final int sampleCount;
  final Duration? medianInterval;
  final Duration? longestGap;

  /// Gaps long enough that the reading was marked stale.
  final int gapsOver10s;
}

HrQuality computeHrQuality(List<DateTime> timestamps) {
  if (timestamps.length < 2) {
    return HrQuality(
      sampleCount: timestamps.length,
      medianInterval: null,
      longestGap: null,
      gapsOver10s: 0,
    );
  }
  final sorted = [...timestamps]..sort();
  final gaps = <int>[
    for (var i = 1; i < sorted.length; i++)
      sorted[i].difference(sorted[i - 1]).inMilliseconds,
  ]..sort();
  return HrQuality(
    sampleCount: sorted.length,
    medianInterval: Duration(milliseconds: gaps[gaps.length ~/ 2]),
    longestGap: Duration(milliseconds: gaps.last),
    gapsOver10s: gaps.where((g) => g > 10000).length,
  );
}
