import 'dart:async';
import 'dart:collection';

import 'package:logging/logging.dart';

import 'voice_phrases.dart';

/// Something that can say a sentence out loud. The real one plays the
/// natural pre-recorded clips (falling back to the phone's TTS); tests use a
/// fake that records the sentences.
abstract class VoiceOutput {
  Future<void> init();

  /// Completes when the sentence has finished playing. When [clips] are
  /// given and all available, the natural pre-recorded voice plays them;
  /// otherwise [text] is spoken by the phone's text-to-speech.
  Future<void> speak(String text, {List<String> clips = const []});
  Future<void> stop();
}

enum AnnouncementPriority { low, normal, high }

class Announcement {
  const Announcement(
    this.text, {
    this.priority = AnnouncementPriority.normal,
    this.key,
    this.clips = const [],
  });

  Announcement.of(
    Utterance u, {
    AnnouncementPriority priority = AnnouncementPriority.normal,
    String? key,
  }) : this(u.text, priority: priority, key: key, clips: u.clips);

  final String text;
  final List<String> clips;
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
          await _voice.speak(next.text, clips: next.clips);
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
