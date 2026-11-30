import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/sensors/audio/voice_catalog.dart';

VoiceOption v(
  String name,
  String locale, {
  String quality = 'normal',
  bool network = false,
  String features = '',
}) => VoiceOption.fromMap({
  'name': name,
  'locale': locale,
  'quality': quality,
  'network_required': network ? '1' : '0',
  'features': features,
}, engine: 'com.google.android.tts')!;

void main() {
  test('ranks: offline English only, quality first, then region', () {
    final ranked = rankVoices([
      v('en-us-x-low', 'en-US', quality: 'low'),
      v('en-gb-x-gbc-local', 'en-GB', quality: 'high'),
      v('en-us-x-iol-network', 'en-US', quality: 'very high', network: true),
      v('en-in-x-ena-local', 'en-IN', quality: 'high'),
      v('fr-fr-x-local', 'fr-FR', quality: 'very high'),
    ], deviceLocale: 'en_IN');
    expect(ranked.map((e) => e.name), [
      'en-in-x-ena-local', // high + device region
      'en-gb-x-gbc-local', // high + UK
      'en-us-x-low',
    ]);
  });

  test('voices not installed are skipped', () {
    expect(
      VoiceOption.fromMap({
        'name': 'x',
        'locale': 'en-US',
        'features': 'notInstalled',
      }, engine: ''),
      isNull,
    );
  });

  test('friendly labels', () {
    expect(v('en-gb-x-gbc-local', 'en-GB').label, 'English (UK) · Voice GBC');
    expect(v('Samantha', 'en-US').label, 'English (US) · Samantha');
    expect(
      v('a', 'en-US', quality: 'very high').qualityLabel,
      'Very high quality',
    );
  });

  test('engine choice: saved > Google > system default', () {
    const g = 'com.google.android.tts';
    const s = 'com.samsung.SMT';
    expect(chooseEngine([s, g], saved: s), s);
    expect(chooseEngine([s, g], systemDefault: s), g);
    expect(chooseEngine([s], saved: g, systemDefault: s), s);
    expect(chooseEngine([]), isNull);
  });
}
