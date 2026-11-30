import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_tts/flutter_tts.dart';
import 'package:logging/logging.dart';

import 'announcement_queue.dart';
import 'voice_catalog.dart';

/// Backup voice: the phone's own text-to-speech, used only for phrases the
/// natural pre-recorded voice doesn't cover (see [NaturalVoiceOutput]).
///
/// Fully automatic. On Android we prefer Google's engine (Samsung's default
/// sounds more robotic) and its highest-quality *offline* English voice, so
/// nothing is sent to the internet and it works without signal.
///
/// Music is lowered ("ducked") while speaking: Android requests transient
/// audio focus that allows ducking; iOS uses the playback category with
/// duckOthers, which also works with the screen locked (`audio` background
/// mode in Info.plist).
class TtsVoiceOutput implements VoiceOutput {
  final _tts = FlutterTts();
  final _log = Logger('TtsVoiceOutput');
  Future<void>? _initFuture;

  @override
  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    try {
      await _tts.awaitSpeakCompletion(true);
      String engine = '';
      if (Platform.isAndroid) {
        final raw = await _tts.getEngines;
        final engines = raw is List
            ? raw.map((e) => e.toString()).toList()
            : <String>[];
        final chosen = chooseEngine(
          engines,
          systemDefault: (await _tts.getDefaultEngine)?.toString(),
        );
        if (chosen != null) {
          await _tts.setEngine(chosen);
          engine = chosen;
        }
      }
      final raw = await _tts.getVoices;
      final voices = raw is List
          ? rankVoices(
              raw
                  .map((m) => VoiceOption.fromMap(m, engine: engine))
                  .whereType<VoiceOption>(),
              deviceLocale: PlatformDispatcher.instance.locale.toLanguageTag(),
            )
          : const <VoiceOption>[];
      if (voices.isNotEmpty) {
        final v = voices.first;
        await _tts.setVoice({'name': v.name, 'locale': v.locale});
      } else {
        await _tts.setLanguage('en-US');
      }
      await _tts.setSpeechRate(0.5); // flutter_tts scale: 0.5 = normal
      if (Platform.isIOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
          IosTextToSpeechAudioCategoryOptions.duckOthers,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
        ], IosTextToSpeechAudioMode.voicePrompt);
      }
      _log.info(
        'Backup TTS ready: engine=$engine '
        'voice=${voices.isEmpty ? '-' : voices.first.name}',
      );
    } catch (e, st) {
      _log.warning('TTS init failed', e, st);
    }
  }

  @override
  Future<void> speak(String text, {List<String> clips = const []}) async {
    await init();
    _log.fine('Speaking (TTS): $text');
    await _tts.speak(text, focus: true);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}
