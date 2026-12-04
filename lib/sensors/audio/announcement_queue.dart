import 'dart:async';
import 'dart:collection';

import 'package:logging/logging.dart';

import 'voice_phrases.dart';

/// Something that can say a sentence out loud. The real one plays the
/// natural pre-recorded clips; tests use a fake that records the sentences.
abstract class VoiceOutput {
  Future<void> init();

  /// Completes when the sentence has finished playing. [clips] are the
  /// recorded pieces to play; [text] is for logs.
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
    this.maxSpeak = const Duration(seconds: 25),
  }) : _clock = clock ?? DateTime.now;

  final VoiceOutput _voice;
  final DateTime Function() _clock;
  final Duration maxWait;

  /// Longest one announcement may take (the longest sentences run ~8 s).
  /// If playback stalls (another app grabbing the audio mid-clip, say), the
  /// queue stops it and moves on rather than going silent for the rest of
  /// the run.
  final Duration maxSpeak;

  /// Receives one line per announcement: said, replaced, dropped as stale,
  /// timed out, or failed. The run controller writes these to the run's cue
  /// log so a run can be reviewed afterwards.
  void Function(String line)? onLog;
  final _log = Logger('AnnouncementQueue');

  final _pending = ListQueue<(Announcement, DateTime)>();
  bool _speaking = false;
  bool enabled = true;

  void add(Announcement a) {
    if (!enabled) {
      onLog?.call('muted     ${a.text}');
      return;
    }
    if (a.key != null) {
      _pending.removeWhere((p) {
        final same = p.$1.key == a.key;
        if (same) onLog?.call('replaced  ${p.$1.text}');
        return same;
      });
    }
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
        onLog?.call('said      ${next.text}');
        try {
          await _voice.speak(next.text, clips: next.clips).timeout(maxSpeak);
        } on TimeoutException {
          _log.warning('Speech stalled, skipped: "${next.text}"');
          onLog?.call('stalled   ${next.text}');
          try {
            await _voice.stop();
          } catch (_) {}
        } catch (e, st) {
          _log.warning('Speech failed', e, st);
          onLog?.call('failed    ${next.text}');
        }
      }
    } finally {
      _speaking = false;
    }
  }

  Announcement? _takeNext() {
    final now = _clock();
    // Drop anything that waited too long to still be relevant (except high).
    _pending.removeWhere((p) {
      final stale =
          p.$1.priority != AnnouncementPriority.high &&
          now.difference(p.$2) > maxWait;
      if (stale) onLog?.call('dropped   ${p.$1.text}');
      return stale;
    });
    if (_pending.isEmpty) return null;
    var best = _pending.first;
    for (final p in _pending) {
      if (p.$1.priority.index > best.$1.priority.index) best = p;
    }
    _pending.remove(best);
    return best.$1;
  }
}
