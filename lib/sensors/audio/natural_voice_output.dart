// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:logging/logging.dart';

import 'announcement_queue.dart';

/// Plays announcements with the natural pre-recorded voice (clips rendered
/// with the Kokoro neural model, see tools/voice_pack). There is no other
/// voice: every phrase the app says is built from clips (enforced by
/// test/sensors/audio/voice_coverage_test.dart), and a missing clip is
/// skipped rather than read out by a robotic text-to-speech engine.
///
/// Clips are queued as one gapless playlist, so "2 kilometres. Split 5 32.
/// Heart rate 152." plays as one smooth sentence.
///
/// Audio behaves like navigation prompts: music is lowered (ducked), never
/// stopped, and comes back to full volume after each announcement. On iOS the
/// playback category plus the `audio` background mode lets it play while the
/// screen is locked.
class NaturalVoiceOutput implements VoiceOutput {
  NaturalVoiceOutput({this.voice = 'af_heart', AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  /// Folder under assets/voice/ holding this voice's clips.
  final String voice;

  final _log = Logger('NaturalVoice');
  AudioPlayer? _player;
  AudioSession? _session;
  Set<String>? _available;
  Future<void>? _initFuture;

  String _path(String clip) => 'assets/voice/$voice/$clip.mp3';

  @override
  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    try {
      _available = await availableClips(_bundle, voice);
      _session = await AudioSession.instance;
      await _session!.configure(
        const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playback,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.duckOthers,
          avAudioSessionMode: AVAudioSessionMode.voicePrompt,
          androidAudioAttributes: AndroidAudioAttributes(
            contentType: AndroidAudioContentType.speech,
            usage: AndroidAudioUsage.assistanceNavigationGuidance,
          ),
          androidAudioFocusGainType:
              AndroidAudioFocusGainType.gainTransientMayDuck,
        ),
      );
      _player = AudioPlayer(handleInterruptions: false);
      _log.info('Natural voice "$voice": ${_available!.length} clips');
    } catch (e, st) {
      _log.severe('Natural voice unavailable', e, st);
      _available = const {};
    }
  }

  /// Clip keys bundled for [voice] (from the app's asset manifest).
  static Future<Set<String>> availableClips(
    AssetBundle bundle,
    String voice,
  ) async {
    final manifest = await AssetManifest.loadFromAssetBundle(bundle);
    final prefix = 'assets/voice/$voice/';
    return manifest
        .listAssets()
        .where((a) => a.startsWith(prefix) && a.endsWith('.mp3'))
        .map((a) => a.substring(prefix.length, a.length - 4))
        .toSet();
  }

  /// The clips that exist (normally all of them).
  List<String> playable(List<String> clips) => [
    for (final c in clips)
      if (_available?.contains(c) ?? false) c,
  ];

  @override
  Future<void> speak(String text, {List<String> clips = const []}) async {
    await init();
    final ok = playable(clips);
    if (ok.length != clips.length) {
      _log.warning(
        'Missing clips for "$text": ${clips.toSet().difference(ok.toSet())}',
      );
    }
    final player = _player;
    if (ok.isEmpty || player == null) return;
    try {
      await _session?.setActive(true);
      await player.setAudioSources([
        for (final c in ok) AudioSource.asset(_path(c)),
      ]);
      await player.play();
      // play() returns when playback ends or is paused. Wait until it has
      // finished or is no longer playing (e.g. paused by another app taking
      // the audio), never for a completion that will not come. The queue
      // also gives up after a while, as a last resort.
      await player.playerStateStream.firstWhere(
        (s) =>
            !s.playing ||
            s.processingState == ProcessingState.completed ||
            s.processingState == ProcessingState.idle,
      );
      await player.stop();
    } catch (e, st) {
      _log.warning('Clip playback failed for "$text"', e, st);
    } finally {
      // Gives audio focus back so the user's music returns to full volume.
      await _session?.setActive(false);
    }
  }

  @override
  Future<void> stop() async {
    await _player?.stop();
  }
}
