// Exports the voice phrase catalogue for the clip generator.
//
//   dart run tool/export_voice_phrases.dart
//
// Writes tools/voice_pack/phrases.json: { "clip_key": "Text to speak.", … }
import 'dart:convert';
import 'dart:io';

import 'package:zone_coach/sensors/audio/voice_phrases.dart';

void main() {
  final out = File('tools/voice_pack/phrases.json');
  final catalogue = VoicePhrases.catalogue();
  out.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(catalogue));
  stdout.writeln('Wrote ${catalogue.length} phrases to ${out.path}');
}
