import 'dart:async';
import 'dart:collection';

import 'package:logging/logging.dart';

/// Something that can say a sentence out loud. The real one uses the
/// phone's text-to-speech; tests use a fake that records the sentences.
abstract class VoiceOutput {
  Future<void> init();

  /// Completes when the sentence has finished playing.
  Future<void> speak(String text);
  Future<void> stop();
}

enum AnnouncementPriority { low, normal, high }

class Announcement {
  const Announcement(
    this.text, {
    this.priority = AnnouncementPriority.normal,
    this.key,
  });

  final String text;
  final AnnouncementPriority priority;

  /// Announcements sharing a key replace each other while waiting, so a
  /// stale "heart rate lost" never plays after "heart rate back".
  final String? key;
}

/// Plays announcements one at a time, most important first.
///
/// Several features (splits, sensor status, later Zone Coach and GhostLap)
/// will want to talk at once; this queue makes sure they never talk over
/// each other and that outdated low-priority messages are dropped instead
/// of piling up.
class AnnouncementQueue {
  AnnouncementQueue(
    this._voice, {
    DateTime Function()? clock,
    this.maxWait = const Duration(seconds: 20),
  }) : _clock = clock ?? DateTime.now;

  final VoiceOutput _voice;
  final DateTime Function() _clock;
  final Duration maxWait;
  final _log = Logger('AnnouncementQueue');

  final _pending = ListQueue<(Announcement, DateTime)>();
  bool _speaking = false;
  bool enabled = true;

  void add(Announcement a) {
    if (!enabled) return;
    if (a.key != null) _pending.removeWhere((p) => p.$1.key == a.key);
    _pending.add((a, _clock()));
    unawaited(_drain());
  }

  void clear() => _pending.clear();

  Future<void> _drain() async {
    if (_speaking) return;
    _speaking = true;
    try {
      while (_pending.isNotEmpty) {
        final next = _takeNext();
        if (next == null) break;
        try {
          await _voice.speak(next.text);
        } catch (e, st) {
          _log.warning('Speech failed', e, st);
        }
      }
    } finally {
      _speaking = false;
    }
  }

  Announcement? _takeNext() {
    final now = _clock();
    // Drop anything that waited too long to still be relevant (except high).
    _pending.removeWhere(
      (p) =>
          p.$1.priority != AnnouncementPriority.high &&
          now.difference(p.$2) > maxWait,
    );
    if (_pending.isEmpty) return null;
    var best = _pending.first;
    for (final p in _pending) {
      if (p.$1.priority.index > best.$1.priority.index) best = p;
    }
    _pending.remove(best);
    return best.$1;
  }
}
