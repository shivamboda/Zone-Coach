import 'dart:typed_data';

/// A decoded Bluetooth "Heart Rate Measurement" (characteristic 0x2A37).
///
/// Byte layout (Bluetooth SIG Heart Rate Service spec):
/// * byte 0 — flags
///   * bit 0: heart-rate value is UINT16 (else UINT8)
///   * bit 1: sensor contact detected
///   * bit 2: sensor contact feature supported
///   * bit 3: energy expended field present (UINT16, kJ)
///   * bit 4: one or more RR-intervals present (UINT16 each, 1/1024 s)
/// * then the heart-rate value, optional energy, optional RR-intervals.
class HeartRateMeasurement {
  const HeartRateMeasurement({
    required this.bpm,
    this.sensorContact,
    this.energyExpendedKj,
    this.rrIntervalsMs = const [],
  });

  final int bpm;

  /// null when the sensor doesn't report skin contact at all.
  final bool? sensorContact;
  final int? energyExpendedKj;
  final List<int> rrIntervalsMs;

  /// Parses raw characteristic bytes. Returns null for malformed packets
  /// rather than guessing a value.
  static HeartRateMeasurement? parse(Uint8List data) {
    if (data.isEmpty) return null;
    final bytes = ByteData.sublistView(data);
    final flags = data[0];
    final is16Bit = flags & 0x01 != 0;
    final contactSupported = flags & 0x04 != 0;
    final contactDetected = flags & 0x02 != 0;
    final hasEnergy = flags & 0x08 != 0;
    final hasRr = flags & 0x10 != 0;

    var i = 1;
    final int bpm;
    if (is16Bit) {
      if (data.length < i + 2) return null;
      bpm = bytes.getUint16(i, Endian.little);
      i += 2;
    } else {
      if (data.length < i + 1) return null;
      bpm = data[i];
      i += 1;
    }

    int? energy;
    if (hasEnergy) {
      if (data.length < i + 2) return null;
      energy = bytes.getUint16(i, Endian.little);
      i += 2;
    }

    final rr = <int>[];
    if (hasRr) {
      while (i + 1 < data.length) {
        final raw = bytes.getUint16(i, Endian.little);
        rr.add((raw * 1000 / 1024).round());
        i += 2;
      }
    }

    return HeartRateMeasurement(
      bpm: bpm,
      sensorContact: contactSupported ? contactDetected : null,
      energyExpendedKj: energy,
      rrIntervalsMs: rr,
    );
  }

  /// A reading we're willing to use: plausible human range and, if the
  /// sensor reports contact, actually touching skin.
  bool get isPlausible => bpm >= 30 && bpm <= 230 && sensorContact != false;
}
