/// Choosing a text-to-speech voice. Pure logic, unit-tested.
library;

/// A voice offered by the phone's TTS engine.
class VoiceOption {
  const VoiceOption({
    required this.engine,
    required this.name,
    required this.locale,
    required this.quality,
    required this.networkRequired,
  });

  /// Android engine package (e.g. com.google.android.tts); empty on iOS.
  final String engine;
  final String name;

  /// BCP-47 tag, e.g. "en-GB".
  final String locale;

  /// 0 (unknown/very low) … 5 (very high).
  final int quality;

  /// Network voices send the text to a server — never used (privacy, and
  /// they fail without signal on a run).
  final bool networkRequired;

  static int _quality(String? q) => switch (q) {
    'very high' => 5,
    'high' => 4,
    'normal' => 3,
    'low' => 2,
    'very low' => 1,
    _ => 0,
  };

  /// Parses one entry of flutter_tts `getVoices`. Returns null if unusable.
  static VoiceOption? fromMap(Object? raw, {required String engine}) {
    if (raw is! Map) return null;
    final name = raw['name']?.toString();
    final locale = raw['locale']?.toString();
    if (name == null || locale == null) return null;
    final features = raw['features']?.toString() ?? '';
    // Some engines list voices that are known but not downloaded.
    if (features.contains('notInstalled')) return null;
    return VoiceOption(
      engine: engine,
      name: name,
      locale: locale.replaceAll('_', '-'),
      // iOS reports "enhanced"/"premium" instead of Android's scale.
      quality: switch (raw['quality']?.toString()) {
        'premium' => 5,
        'enhanced' => 4,
        'default' => 3,
        final q => _quality(q),
      },
      networkRequired: raw['network_required']?.toString() == '1',
    );
  }

  bool get isEnglish => locale.toLowerCase().startsWith('en');

  /// e.g. "English (UK) · Voice C" — engine voice ids are cryptic.
  String get label {
    final region = switch (locale.toLowerCase()) {
      'en-gb' => 'UK',
      'en-us' => 'US',
      'en-in' => 'India',
      'en-au' => 'Australia',
      'en-ca' => 'Canada',
      'en-ie' => 'Ireland',
      'en-nz' => 'New Zealand',
      'en-za' => 'South Africa',
      'en-ng' => 'Nigeria',
      _ => locale,
    };
    // Google voice ids look like "en-gb-x-gbc-local": take the "gbc" part.
    final parts = name.split('-');
    final xi = parts.indexOf('x');
    final code = xi >= 0 && xi + 1 < parts.length ? parts[xi + 1] : null;
    final suffix = code == null ? name : 'Voice ${code.toUpperCase()}';
    return 'English ($region) · $suffix';
  }

  String get qualityLabel => switch (quality) {
    5 => 'Very high quality',
    4 => 'High quality',
    3 => 'Normal quality',
    _ => 'Basic quality',
  };

  @override
  bool operator ==(Object other) =>
      other is VoiceOption &&
      other.engine == engine &&
      other.name == name &&
      other.locale == locale;

  @override
  int get hashCode => Object.hash(engine, name, locale);
}

/// Offline English voices, best first: higher quality, then the user's own
/// English region, then UK, then US.
List<VoiceOption> rankVoices(
  Iterable<VoiceOption> voices, {
  String? deviceLocale,
}) {
  final preferred = [
    if (deviceLocale != null) deviceLocale.replaceAll('_', '-').toLowerCase(),
    'en-gb',
    'en-us',
  ];
  int regionRank(VoiceOption v) {
    final i = preferred.indexOf(v.locale.toLowerCase());
    return i < 0 ? preferred.length : i;
  }

  final usable = voices
      .where((v) => v.isEnglish && !v.networkRequired)
      .toSet()
      .toList();
  usable.sort((a, b) {
    final q = b.quality.compareTo(a.quality);
    if (q != 0) return q;
    final r = regionRank(a).compareTo(regionRank(b));
    if (r != 0) return r;
    return a.name.compareTo(b.name);
  });
  return usable;
}

/// Android engine to use: the saved choice if still installed, otherwise
/// Google's (usually the most natural), otherwise the system default.
String? chooseEngine(
  List<String> installed, {
  String? saved,
  String? systemDefault,
}) {
  if (saved != null && installed.contains(saved)) return saved;
  const google = 'com.google.android.tts';
  if (installed.contains(google)) return google;
  return systemDefault ?? (installed.isEmpty ? null : installed.first);
}
