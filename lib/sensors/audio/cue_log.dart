import 'dart:async';
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';

/// A plain-text record of what the voice did on one run: every cue said,
/// replaced, dropped, or stalled, with the run time and heart rate. It stays
/// on the phone (app-private storage, like the database), so a run can be
/// reviewed afterwards without guessing from a replay.
///
/// File: `<app documents>/cue_logs/<runId>.txt`. Only the newest
/// [keep] logs are kept.
class CueLog {
  CueLog._(this._file);

  static const keep = 30;
  static final _log = Logger('CueLog');

  final File _file;
  Future<void> _writing = Future.value();

  static Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/cue_logs');
  }

  /// Opens the log for [runId], pruning old ones. Null if storage fails
  /// (the run itself must never depend on this).
  static Future<CueLog?> open(String runId) async {
    try {
      final dir = await _dir();
      await dir.create(recursive: true);
      final old = dir.listSync().whereType<File>().toList()
        ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
      for (final f in old.skip(keep - 1)) {
        await f.delete();
      }
      return CueLog._(File('${dir.path}/$runId.txt'));
    } catch (e) {
      _log.warning('Cue log unavailable: $e');
      return null;
    }
  }

  /// Deletes the log of a discarded run.
  static Future<void> delete(String runId) async {
    try {
      final f = File('${(await _dir()).path}/$runId.txt');
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  /// Appends one line, in order.
  void write(String line) {
    _writing = _writing.then(
      (_) => _file
          .writeAsString('$line\n', mode: FileMode.append, flush: true)
          .then<void>((_) {})
          .catchError((Object e) => _log.warning('Cue log write: $e')),
    );
  }
}
