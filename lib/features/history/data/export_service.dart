import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/database/app_database.dart';

/// Lets users take their data with them (see PRIVACY.md).
///
/// * GPX per run (route + heart rate) — opens in Strava, Garmin Connect,
///   and most other fitness tools.
/// * CSV of all runs and all recovery tests.
///
/// Files are written to the app's private temp folder and handed to the
/// system share sheet; the user decides where they go.
class ExportService {
  ExportService(this._db);

  final AppDatabase _db;

  /// Builds a GPX 1.1 document. Heart rate uses the widely supported Garmin
  /// TrackPointExtension. Only GPS points that passed the filter are
  /// included.
  Future<String> gpx(String runId) async {
    final run = await (_db.select(
      _db.runs,
    )..where((r) => r.id.equals(runId))).getSingle();
    final pts =
        await (_db.select(_db.gpsPoints)
              ..where((g) => g.runId.equals(runId) & g.accepted.equals(true))
              ..orderBy([(g) => OrderingTerm.asc(g.seq)]))
            .get();
    final hr =
        await (_db.select(_db.hrSamples)
              ..where((h) => h.runId.equals(runId))
              ..orderBy([(h) => OrderingTerm.asc(h.seq)]))
            .get();
    return buildGpx(run, pts, hr);
  }

  /// Pure GPX builder (unit-tested).
  static String buildGpx(Run run, List<GpsPoint> pts, List<HrSampleRow> hr) {
    String t(DateTime d) => d.toUtc().toIso8601String();
    var h = 0;
    int? hrAt(DateTime time) {
      // Nearest HR reading within 5 s.
      while (h + 1 < hr.length &&
          hr[h + 1].timestamp.difference(time).abs() <=
              hr[h].timestamp.difference(time).abs()) {
        h++;
      }
      if (hr.isEmpty) return null;
      return hr[h].timestamp.difference(time).abs().inSeconds <= 5
          ? hr[h].bpm
          : null;
    }

    final b = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln(
        '<gpx version="1.1" creator="Zone Coach" '
        'xmlns="http://www.topografix.com/GPX/1/1" '
        'xmlns:gpxtpx="http://www.garmin.com/xmlschemas/TrackPointExtension/v1">',
      )
      ..writeln('  <metadata><time>${t(run.startedAt)}</time></metadata>')
      ..writeln(
        '  <trk><name>Run ${t(run.startedAt)}</name><type>running</type><trkseg>',
      );
    for (final pt in pts) {
      b.write(
        '    <trkpt lat="${pt.latitude.toStringAsFixed(7)}" '
        'lon="${pt.longitude.toStringAsFixed(7)}">',
      );
      if (pt.altitudeM != null) {
        b.write('<ele>${pt.altitudeM!.toStringAsFixed(1)}</ele>');
      }
      b.write('<time>${t(pt.timestamp)}</time>');
      final bpm = hrAt(pt.timestamp);
      if (bpm != null) {
        b.write(
          '<extensions><gpxtpx:TrackPointExtension><gpxtpx:hr>$bpm'
          '</gpxtpx:hr></gpxtpx:TrackPointExtension></extensions>',
        );
      }
      b.writeln('</trkpt>');
    }
    b
      ..writeln('  </trkseg></trk>')
      ..writeln('</gpx>');
    return b.toString();
  }

  static String _csvCell(Object? v) {
    final s = v?.toString() ?? '';
    return s.contains(RegExp('[,"\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  static String csv(List<String> header, List<List<Object?>> rows) => [
    header.map(_csvCell).join(','),
    for (final r in rows) r.map(_csvCell).join(','),
  ].join('\n');

  Future<void> shareRunGpx(String runId) async {
    final run = await (_db.select(
      _db.runs,
    )..where((r) => r.id.equals(runId))).getSingle();
    final name =
        'zone_coach_run_${run.startedAt.toIso8601String().substring(0, 16).replaceAll(':', '-')}.gpx';
    final file = await _write(name, await gpx(runId));
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'application/gpx+xml')]),
    );
  }

  /// All runs and recovery tests as two CSV files.
  Future<void> shareAllCsv() async {
    final runs = await (_db.select(
      _db.runs,
    )..where((r) => r.status.equalsValue(RunStatus.completed))).get();
    final rec = await _db.select(_db.recoverySessions).get();
    final runsCsv = csv(
      [
        'started_at',
        'distance_m',
        'moving_time_s',
        'elapsed_time_s',
        'avg_hr',
        'max_hr',
        'hr_source',
      ],
      [
        for (final r in runs)
          [
            r.startedAt.toIso8601String(),
            r.distanceM.toStringAsFixed(1),
            r.movingTimeMs ~/ 1000,
            r.elapsedTimeMs ~/ 1000,
            r.avgHr,
            r.maxHr,
            r.hrSource?.name,
          ],
      ],
    );
    final recCsv = csv(
      ['started_at', 'mode', 'status', 'start_hr', 'hr_60s', 'hr_120s'],
      [
        for (final s in rec)
          [
            s.startedAt.toIso8601String(),
            s.mode.name,
            s.status.name,
            s.startHr,
            s.hr60,
            s.hr120,
          ],
      ],
    );
    final f1 = await _write('zone_coach_runs.csv', runsCsv);
    final f2 = await _write('zone_coach_recovery.csv', recCsv);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(f1.path, mimeType: 'text/csv'),
          XFile(f2.path, mimeType: 'text/csv'),
        ],
      ),
    );
  }

  Future<File> _write(String name, String content) async {
    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, name));
    return f.writeAsString(content);
  }
}
