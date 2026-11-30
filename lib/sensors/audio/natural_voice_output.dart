// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:logging/logging.dart';

import 'announcement_queue.dart';

/// Plays announcements with the natural pre-recorded voice (clips rendered
/// with the Kokoro neural model — see tools/voice_pack), and falls back to
/// the phone's text-to-speech for anything without clips.
///
/// Clips are queued as one gapless playlist, so "2 kilometres. Split 5 32.
/// Heart rate 152." plays as one smooth sentence.
///
/// Audio behaves like navigation prompts: music is lowered (ducked), never
/// stopped, and comes back to full volume after each announcement. On iOS the
/// playback category plus the `audio` background mode lets it play while the
/// screen is locked.
class NaturalVoiceOutput implements VoiceOutput {
  NaturalVoiceOutput({
    required VoiceOutput fallback,
    this.voice = 'af_heart',
    AssetBundle? bundle,
  }) : _fallback = fallback,
       _bundle = bundle ?? rootBundle;

  final VoiceOutput _fallback;
  final AssetBundle _bundle;

  /// Folder under assets/voice/ holding this voice's clips.
  final String voice;

  /// When false, everything goes to the phone's TTS (user preference).
  bool enabled = true;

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
      _log.warning('Natural voice unavailable, using phone TTS', e, st);
      _available = const {};
    }
    await _fallback.init();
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

  /// True if every clip exists, so the sentence can play naturally.
  bool canPlay(List<String> clips) =>
      enabled &&
      clips.isNotEmpty &&
      (_available?.containsAll(clips) ?? false) &&
      _player != null;

  @override
  Future<void> speak(String text, {List<String> clips = const []}) async {
    await init();
    if (!canPlay(clips)) {
      if (clips.isNotEmpty && enabled) {
        _log.fine('Missing clips for "$text"; using phone TTS');
      }
      return _fallback.speak(text);
    }
    final player = _player!;
    try {
      await _session?.setActive(true);
      await player.setAudioSources([
        for (final c in clips) AudioSource.asset(_path(c)),
      ]);
      await player.play();
      // play() returns when playback stops; make sure we reached the end.
      await player.processingStateStream.firstWhere(
        (s) => s == ProcessingState.completed || s == ProcessingState.idle,
      );
      await player.stop();
    } catch (e, st) {
      _log.warning('Clip playback failed; using phone TTS', e, st);
      await _fallback.speak(text);
    } finally {
      // Gives audio focus back so the user's music returns to full volume.
      await _session?.setActive(false);
    }
  }

  @override
  Future<void> stop() async {
    await _player?.stop();
    await _fallback.stop();
  }
}
