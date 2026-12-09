import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/core/database/app_database.dart';
import 'package:zone_coach/core/utils/activity.dart';
import 'package:zone_coach/core/utils/formatters.dart';
import 'package:zone_coach/features/history/data/run_repository.dart';

Run run({
  required int day,
  double metres = 0,
  int minutes = 30,
  bool indoor = false,
  IndoorMachine? machine,
}) {
  final start = DateTime(2026, 12, 7 + day, 19);
  return Run(
    id: 'r$day$machine$indoor',
    createdAt: start,
    updatedAt: start,
    startedAt: start,
    status: RunStatus.completed,
    distanceM: metres,
    movingTimeMs: minutes * 60000,
    elapsedTimeMs: minutes * 60000,
    indoor: indoor,
    machine: machine,
  );
}

void main() {
  test('indoor rows from before v3 are treadmill runs', () {
    final old = run(day: 0, indoor: true);
    expect(old.indoorMachine, IndoorMachine.treadmill);
    expect(old.isRunning, isTrue);
    expect(
      Fmt.runTitle(old.startedAt, noun: old.noun),
      'Evening treadmill run',
    );
  });

  test('names per machine', () {
    final e = run(day: 0, indoor: true, machine: IndoorMachine.elliptical);
    expect(
      Fmt.runTitle(e.startedAt, noun: e.noun),
      'Evening elliptical workout',
    );
    expect(run(day: 0).noun, 'run');
    expect(IndoorMachine.bike.noun, 'bike workout');
  });

  test('weekly distance counts running only; time counts everything', () {
    final s = RunRepository.summarise([
      run(day: 0, metres: 3000), // outdoor run
      run(day: 1, metres: 2000, indoor: true), // treadmill (pre-v3 row)
      run(
        day: 2,
        metres: 2000,
        indoor: true,
        machine: IndoorMachine.elliptical,
      ),
      run(day: 3, metres: 9000, indoor: true, machine: IndoorMachine.bike),
    ], weekStart: DateTime(2026, 12, 7));
    expect(s.distanceM, 5000);
    expect(s.dailyDistanceM, [3000, 2000, 0, 0, 0, 0, 0]);
    expect(s.runCount, 4);
    expect(s.movingTimeMs, 4 * 30 * 60000);
  });
}
