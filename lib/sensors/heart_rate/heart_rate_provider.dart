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

/// Why there is no heart rate. Each has its own, true explanation.
enum SensorProblem {
  bluetoothOff,
  noPermission,

  /// Connected, but the device doesn't offer heart rate.
  notSharing,

  /// Never reached since the session started.
  notFound,

  /// Was connected, then the link dropped.
  lost;

  SensorStatus get status => switch (this) {
    bluetoothOff || noPermission || notSharing => SensorStatus.failed,
    notFound => SensorStatus.connecting,
    lost => SensorStatus.reconnecting,
  };

  String message(String deviceName) => switch (this) {
    bluetoothOff => 'Bluetooth is off. Turn it on to get your heart rate.',
    noPermission =>
      'Zone Coach isn’t allowed to use Bluetooth. Allow it in your '
          'phone’s app settings.',
    notSharing =>
      'This device isn’t sharing heart rate. Turn on heart-rate sharing '
          'on it. Still trying…',
    notFound =>
      'Can’t reach $deviceName yet. Check it’s on, close by and sharing '
          'heart rate. Still trying…',
    lost => 'Connection lost. Reconnecting…',
  };
}

class SensorState {
  const SensorState(this.status, {this.deviceName, this.message, this.problem});

  static const idle = SensorState(SensorStatus.idle);

  final SensorStatus status;
  final String? deviceName;

  /// Human-readable explanation, shown in the UI when not connected.
  final String? message;

  /// What's wrong, when something is.
  final SensorProblem? problem;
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
