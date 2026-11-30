import 'dart:io' show Platform;

import 'package:flutter_tts/flutter_tts.dart';
import 'package:logging/logging.dart';

import 'announcement_queue.dart';

/// Speaks through the phone's built-in text-to-speech engine: offline,
/// free, and routed to whatever audio output is active (e.g. earbuds).
///
/// Music is lowered ("ducked") while speaking rather than paused:
/// * Android: each sentence requests transient audio focus that allows
///   ducking (`speak(focus: true)`).
/// * iOS: the shared audio session uses the playback category with
///   duckOthers, which also allows speech while the screen is locked
///   (requires the `audio` background mode in Info.plist).
class TtsVoiceOutput implements VoiceOutput {
  final _tts = FlutterTts();
  final _log = Logger('TtsVoiceOutput');
  bool _ready = false;

  @override
  Future<void> init() async {
    if (_ready) return;
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.setSpeechRate(0.5);
      final hasGb = await _tts.isLanguageAvailable('en-GB');
      await _tts.setLanguage(hasGb == true ? 'en-GB' : 'en-US');
      if (Platform.isIOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
          IosTextToSpeechAudioCategoryOptions.duckOthers,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
        ], IosTextToSpeechAudioMode.voicePrompt);
      }
      _ready = true;
    } catch (e, st) {
      _log.warning('TTS init failed', e, st);
    }
  }

  @override
  Future<void> speak(String text) async {
    await init();
    _log.fine('Speaking: $text');
    await _tts.speak(text, focus: true);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}
