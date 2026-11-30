import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/sensors/audio/natural_voice_output.dart';
import 'package:zone_coach/sensors/audio/voice_phrases.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every catalogue phrase has a bundled clip for the default voice '
      '(run tools/voice_pack/generate.py if this fails)', () async {
    final clips = await NaturalVoiceOutput.availableClips(
      rootBundle,
      'af_heart',
    );
    final missing = VoicePhrases.catalogue().keys
        .where((k) => !clips.contains(k))
        .toList();
    expect(missing, isEmpty, reason: 'Missing: ${missing.take(10)}');
  });
}
