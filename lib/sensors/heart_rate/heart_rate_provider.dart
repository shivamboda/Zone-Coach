import '../../core/database/tables.dart';

/// One heart-rate reading, always tagged with where it came from.
class HrSample {
  const HrSample({
    required this.bpm,
    required this.timestamp,
    required this.source,
  });

  final int bpm;

  /// When the phone received it (BLE sensors don't send their own clock).
  final DateTime timestamp;
  final HrSourceKind source;
}

enum SensorStatus {
  /// Not started.
  idle,
  connecting,
  connected,

  /// Lost the link; automatically trying again.
  reconnecting,

  /// Can't work: Bluetooth off, permission denied, device missing…
  failed,
}

class SensorState {
  const SensorState(this.status, {this.deviceName, this.message});

  static const idle = SensorState(SensorStatus.idle);

  final SensorStatus status;
  final String? deviceName;

  /// Human-readable explanation, shown in the UI when not connected.
  final String? message;
}

/// Anything that can supply live heart rate: a Bluetooth sensor (a watch
/// or band with heart-rate sharing on, a chest strap…) or the developer simulator.
///
/// The rest of the app depends only on this interface, so new sources can
/// be added without touching run logic.
abstract class HeartRateProvider {
  HrSourceKind get kind;
  Stream<HrSample> get samples;
  Stream<SensorState> get states;
  SensorState get state;

  Future<void> start();
  Future<void> stop();
}
