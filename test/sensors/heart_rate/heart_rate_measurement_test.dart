import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/sensors/heart_rate/heart_rate_measurement.dart';

HeartRateMeasurement? parse(List<int> bytes) =>
    HeartRateMeasurement.parse(Uint8List.fromList(bytes));

void main() {
  test('UINT8 heart rate, no extras', () {
    final m = parse([0x00, 69])!;
    expect(m.bpm, 69);
    expect(m.sensorContact, isNull);
    expect(m.rrIntervalsMs, isEmpty);
  });

  test('UINT16 heart rate (little-endian)', () {
    expect(parse([0x01, 0x2C, 0x01])!.bpm, 300);
  });

  test('sensor contact flags', () {
    expect(parse([0x06, 70])!.sensorContact, isTrue); // supported + detected
    expect(parse([0x04, 70])!.sensorContact, isFalse); // supported, no contact
    expect(parse([0x04, 70])!.isPlausible, isFalse);
  });

  test('energy expended and RR intervals', () {
    // flags: energy(0x08) + RR(0x10); hr 150; energy 0x0102; RR 1024 (=1000 ms), 512 (=500 ms)
    final m = parse([0x18, 150, 0x02, 0x01, 0x00, 0x04, 0x00, 0x02])!;
    expect(m.bpm, 150);
    expect(m.energyExpendedKj, 258);
    expect(m.rrIntervalsMs, [1000, 500]);
  });

  test('malformed packets return null, never a guess', () {
    expect(parse([]), isNull);
    expect(parse([0x00]), isNull);
    expect(parse([0x01, 0x50]), isNull); // 16-bit flag but one byte
    expect(parse([0x08, 100, 0x01]), isNull); // energy flag but short
  });

  test('plausibility range', () {
    expect(parse([0x00, 0])!.isPlausible, isFalse);
    expect(parse([0x00, 29])!.isPlausible, isFalse);
    expect(parse([0x00, 180])!.isPlausible, isTrue);
    expect(parse([0x00, 250])!.isPlausible, isFalse);
  });
}
