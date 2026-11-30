import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/core/database/app_database.dart';
import 'package:zone_coach/features/history/data/export_service.dart';

import '../../support/test_database.dart';

void main() {
  test('GPX contains track points with heart rate', () async {
    final db = newTestDatabase();
    addTearDown(db.close);
    final t0 = DateTime.utc(2026, 12, 1, 7);
    final runId = await insertRun(db, startedAt: t0);
    for (var i = 0; i < 3; i++) {
      await db
          .into(db.gpsPoints)
          .insert(
            GpsPointsCompanion.insert(
              runId: runId,
              seq: i,
              timestamp: t0.add(Duration(seconds: i)),
              latitude: 51.5 + i * 0.0001,
              longitude: -0.12,
              accuracyM: 5,
              distanceM: i * 11.0,
              accepted: i != 1, // middle point rejected by the filter
            ),
          );
      await db
          .into(db.hrSamples)
          .insert(
            HrSamplesCompanion.insert(
              runId: runId,
              seq: i,
              timestamp: t0.add(Duration(seconds: i)),
              bpm: 140 + i,
              source: HrSourceKind.ble,
            ),
          );
    }
    final gpx = await ExportService(db).gpx(runId);
    expect(gpx, contains('<gpx version="1.1"'));
    expect(
      '<trkpt'.allMatches(gpx).length,
      2,
      reason: 'rejected point left out',
    );
    expect(gpx, contains('<gpxtpx:hr>140</gpxtpx:hr>'));
    expect(gpx, contains('<gpxtpx:hr>142</gpxtpx:hr>'));
    expect(gpx, contains('2026-12-01T07:00:00.000Z'));
  });

  test('CSV escapes commas and quotes', () {
    final out = ExportService.csv(
      ['a', 'b'],
      [
        ['x,y', 'say "hi"'],
        [1, null],
      ],
    );
    expect(out, 'a,b\n"x,y","say ""hi"""\n1,');
  });
}
