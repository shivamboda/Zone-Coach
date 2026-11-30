import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_tts/flutter_tts.dart';
import 'package:logging/logging.dart';

import '../../features/settings/data/settings_repository.dart';
import 'announcement_queue.dart';
import 'voice_catalog.dart';

/// Speaks through the phone's text-to-speech engine: offline, free, and
/// routed to whatever audio output is active (e.g. earbuds).
///
/// Voice quality depends heavily on the engine and voice chosen. Samsung
/// phones default to Samsung's engine, which sounds noticeably more robotic
/// than Google's, so on Android we prefer Google's engine when installed and
/// pick its highest-quality *offline* English voice. Users can override both
/// in Settings → Voice.
///
/// Music is lowered ("ducked") while speaking rather than paused:
/// * Android: each sentence requests transient audio focus that allows
///   ducking (`speak(focus: true)`).
/// * iOS: the shared audio session uses the playback category with
///   duckOthers, which also allows speech while the screen is locked
///   (requires the `audio` background mode in Info.plist).
class TtsVoiceOutput implements VoiceOutput {
  TtsVoiceOutput(this._settings);

  final SettingsRepository _settings;
  final _tts = FlutterTts();
  final _log = Logger('TtsVoiceOutput');
  Future<void>? _initFuture;
  String? _engine;
  VoiceOption? _voice;

  VoiceOption? get currentVoice => _voice;
  String? get currentEngine => _engine;

  @override
  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    try {
      await _tts.awaitSpeakCompletion(true);
      final prefs = await _settings.getVoicePrefs();
      if (Platform.isAndroid) {
        final engines = await installedEngines();
        final engine = chooseEngine(
          engines,
          saved: prefs.engine,
          systemDefault: (await _tts.getDefaultEngine)?.toString(),
        );
        if (engine != null) await _useEngine(engine);
      }
      final voices = await voicesForCurrentEngine();
      final saved = voices.where(
        (v) => v.name == prefs.voiceName && v.locale == prefs.voiceLocale,
      );
      final voice = saved.isNotEmpty
          ? saved.first
          : (voices.isEmpty ? null : voices.first);
      if (voice != null) {
        await _applyVoice(voice);
      } else {
        await _tts.setLanguage('en-US');
      }
      await _tts.setSpeechRate(prefs.rate);
      if (Platform.isIOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
          IosTextToSpeechAudioCategoryOptions.duckOthers,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
        ], IosTextToSpeechAudioMode.voicePrompt);
      }
      _log.info('TTS ready: engine=$_engine voice=${_voice?.name}');
    } catch (e, st) {
      _log.warning('TTS init failed', e, st);
    }
  }

  Future<List<String>> installedEngines() async {
    if (!Platform.isAndroid) return const [];
    final raw = await _tts.getEngines;
    return raw is List ? raw.map((e) => e.toString()).toList() : const [];
  }

  /// Offline English voices of the current engine, best first.
  Future<List<VoiceOption>> voicesForCurrentEngine() async {
    final raw = await _tts.getVoices;
    if (raw is! List) return const [];
    return rankVoices(
      raw
          .map((m) => VoiceOption.fromMap(m, engine: _engine ?? ''))
          .whereType<VoiceOption>(),
      deviceLocale: PlatformDispatcher.instance.locale.toLanguageTag(),
    );
  }

  Future<void> _useEngine(String engine) async {
    if (_engine == engine) return;
    await _tts.setEngine(engine);
    _engine = engine;
    _voice = null;
  }

  Future<void> _applyVoice(VoiceOption v) async {
    await _tts.setVoice({'name': v.name, 'locale': v.locale});
    _voice = v;
  }

  // ---- used by Settings → Voice ----

  /// Switches engine (Android) and returns its voices.
  Future<List<VoiceOption>> switchEngine(String engine) async {
    await init();
    await _useEngine(engine);
    await _settings.setVoicePrefs(engine: engine);
    final voices = await voicesForCurrentEngine();
    if (voices.isNotEmpty) await _applyVoice(voices.first);
    return voices;
  }

  Future<void> selectVoice(VoiceOption v) async {
    await init();
    await _applyVoice(v);
    await _settings.setVoicePrefs(
      engine: v.engine.isEmpty ? null : v.engine,
      voiceName: v.name,
      voiceLocale: v.locale,
    );
  }

  Future<void> setRate(double rate) async {
    await init();
    await _tts.setSpeechRate(rate);
    await _settings.setVoicePrefs(rate: rate);
  }

  @override
  Future<void> speak(String text, {List<String> clips = const []}) async {
    await init();
    _log.fine('Speaking: $text');
    await _tts.speak(text, focus: true);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}
