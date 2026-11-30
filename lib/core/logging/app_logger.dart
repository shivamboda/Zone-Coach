import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

/// App-wide logging.
///
/// * In debug builds every record is printed to the console.
/// * The most recent records are kept in memory so a future
///   "Export diagnostics" option can attach them to a bug report.
/// * Logs never leave the device on their own: there is no remote logging.
abstract final class AppLogger {
  static const _capacity = 500;
  static final _buffer = ListQueue<String>(_capacity);
  static bool _initialised = false;

  static void init() {
    if (_initialised) return;
    _initialised = true;
    Logger.root.level = kDebugMode ? Level.ALL : Level.INFO;
    Logger.root.onRecord.listen((r) {
      final line =
          '${r.time.toIso8601String()} ${r.level.name} '
          '[${r.loggerName}] ${r.message}'
          '${r.error != null ? ' | ${r.error}' : ''}';
      if (_buffer.length == _capacity) _buffer.removeFirst();
      _buffer.addLast(line);
      if (kDebugMode) {
        debugPrint(line);
        if (r.stackTrace != null) debugPrint(r.stackTrace.toString());
      }
    });
  }

  /// Snapshot of recent log lines, oldest first.
  static List<String> recent() => List.unmodifiable(_buffer);
}
