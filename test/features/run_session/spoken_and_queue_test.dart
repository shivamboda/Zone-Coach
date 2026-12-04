import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/features/run_session/domain/spoken.dart';
import 'package:zone_coach/sensors/audio/announcement_queue.dart';

class FakeVoice implements VoiceOutput {
  final spoken = <String>[];
  final clipsPlayed = <List<String>>[];
  Completer<void>? gate;

  @override
  Future<void> init() async {}

  @override
  Future<void> speak(String text, {List<String> clips = const []}) async {
    spoken.add(text);
    clipsPlayed.add(clips);
    if (gate != null) await gate!.future;
  }

  @override
  Future<void> stop() async {}
}

void main() {
  group('Spoken', () {
    test('pace', () {
      expect(Spoken.pace(332), '5 32');
      expect(Spoken.pace(305), '5 05');
      expect(Spoken.pace(300), '5 minutes flat');
    });
    test('duration', () {
      expect(Spoken.duration(const Duration(seconds: 45)), '45 seconds');
      expect(
        Spoken.duration(const Duration(minutes: 5, seconds: 32)),
        '5 minutes 32',
      );
      expect(
        Spoken.duration(const Duration(minutes: 1, seconds: 2)),
        '1 minute 2',
      );
      expect(
        Spoken.duration(const Duration(hours: 1, minutes: 2, seconds: 9)),
        '1 hour 2 minutes',
      );
    });
    test('distance', () {
      expect(Spoken.distance(1020), '1 kilometre');
      expect(Spoken.distance(5023), '5 kilometres');
      expect(Spoken.distance(5690), '5.6 kilometres');
    });
    test('split', () {
      expect(
        Spoken.split(km: 2, duration: const Duration(seconds: 332), avgHr: 152),
        '2 kilometres. Split 5 32. Heart rate 152.',
      );
    });
  });

  group('AnnouncementQueue', () {
    test('speaks in order without overlap', () async {
      final v = FakeVoice();
      final q = AnnouncementQueue(v);
      q.add(const Announcement('one'));
      q.add(const Announcement('two'));
      await pumpEventQueue();
      expect(v.spoken, ['one', 'two']);
    });

    test('higher priority jumps the queue', () async {
      final v = FakeVoice()..gate = Completer<void>();
      final q = AnnouncementQueue(v);
      q.add(const Announcement('first'));
      q.add(const Announcement('low', priority: AnnouncementPriority.low));
      q.add(const Announcement('urgent', priority: AnnouncementPriority.high));
      v.gate!.complete();
      await pumpEventQueue();
      expect(v.spoken, ['first', 'urgent', 'low']);
    });

    test('same key replaces a waiting announcement', () async {
      final v = FakeVoice()..gate = Completer<void>();
      final q = AnnouncementQueue(v);
      q.add(const Announcement('first'));
      q.add(const Announcement('HR lost', key: 'hr'));
      q.add(const Announcement('HR back', key: 'hr'));
      v.gate!.complete();
      await pumpEventQueue();
      expect(v.spoken, ['first', 'HR back']);
    });

    test('drops stale non-urgent messages', () async {
      var now = DateTime(2026);
      final v = FakeVoice()..gate = Completer<void>();
      final q = AnnouncementQueue(v, clock: () => now);
      q.add(const Announcement('first'));
      q.add(const Announcement('old news'));
      now = now.add(const Duration(seconds: 30));
      v.gate!.complete();
      await pumpEventQueue();
      expect(v.spoken, ['first']);
    });

    test('a stalled sentence is skipped, later ones still play', () {
      fakeAsync((fa) {
        final v = FakeVoice()..gate = Completer<void>(); // never completes
        final lines = <String>[];
        final q = AnnouncementQueue(v)..onLog = lines.add;
        q.add(const Announcement('stuck'));
        q.add(const Announcement('next', priority: AnnouncementPriority.high));
        fa.elapse(const Duration(seconds: 26));
        v.gate = null;
        fa.flushMicrotasks();
        expect(v.spoken, ['stuck', 'next']);
        expect(lines, contains('stalled   stuck'));
      });
    });

    test('logs said, replaced and dropped cues', () async {
      var now = DateTime(2026);
      final v = FakeVoice()..gate = Completer<void>();
      final lines = <String>[];
      final q = AnnouncementQueue(v, clock: () => now)..onLog = lines.add;
      q.add(const Announcement('first'));
      q.add(const Announcement('above', key: 'zone'));
      q.add(const Announcement('back in zone', key: 'zone'));
      q.add(const Announcement('old split'));
      now = now.add(const Duration(seconds: 30));
      v.gate!.complete();
      await pumpEventQueue();
      expect(lines, [
        'said      first',
        'replaced  above',
        'dropped   back in zone',
        'dropped   old split',
      ]);
    });

    test('disabled queue stays silent', () async {
      final v = FakeVoice();
      final q = AnnouncementQueue(v)..enabled = false;
      q.add(const Announcement('hello'));
      await pumpEventQueue();
      expect(v.spoken, isEmpty);
    });
  });
}
