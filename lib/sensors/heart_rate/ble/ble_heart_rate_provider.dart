import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:universal_ble/universal_ble.dart';

import '../../../core/database/tables.dart';
import '../heart_rate_measurement.dart';
import '../heart_rate_provider.dart';

/// Standard Bluetooth SIG identifiers (same for every brand of HR sensor).
abstract final class HrUuids {
  static const service = '0000180d-0000-1000-8000-00805f9b34fb';
  static const measurement = '00002a37-0000-1000-8000-00805f9b34fb';
}

/// Live heart rate from any device implementing the standard Bluetooth
/// Heart Rate Service: straps, and watches or bands with sharing turned on.
///
/// Reconnects automatically with increasing back-off if the link drops
/// (e.g. the band moves out of range or the user's phone is in a pocket on
/// the other side of the body), and reports every state change so the UI
/// and voice cues can be honest about it.
class BleHeartRateProvider implements HeartRateProvider {
  BleHeartRateProvider({required this.deviceId, required this.deviceName});

  final String deviceId;
  final String deviceName;
  final _log = Logger('BleHeartRate');

  final _samples = StreamController<HrSample>.broadcast();
  final _states = StreamController<SensorState>.broadcast();
  SensorState _state = SensorState.idle;

  StreamSubscription<bool>? _connectionSub;
  StreamSubscription<Uint8List>? _valueSub;
  bool _running = false;
  int _attempt = 0;
  Timer? _retry;

  @override
  HrSourceKind get kind => HrSourceKind.ble;
  @override
  Stream<HrSample> get samples => _samples.stream;
  @override
  Stream<SensorState> get states => _states.stream;
  @override
  SensorState get state => _state;

  void _set(SensorStatus s, [String? message]) {
    _state = SensorState(s, deviceName: deviceName, message: message);
    if (!_states.isClosed) _states.add(_state);
  }

  @override
  Future<void> start() async {
    if (_running) return;
    _running = true;
    _attempt = 0;
    _connectionSub = UniversalBle.connectionStream(deviceId).listen((up) {
      if (!up && _running && _state.status == SensorStatus.connected) {
        _log.info('Disconnected from $deviceName');
        _scheduleReconnect();
      }
    });
    await _connect();
  }

  Future<void> _connect() async {
    if (!_running) return;
    _set(_attempt == 0 ? SensorStatus.connecting : SensorStatus.reconnecting);
    try {
      final availability = await UniversalBle.getBluetoothAvailabilityState();
      if (availability != AvailabilityState.poweredOn) {
        _set(SensorStatus.failed, 'Bluetooth is off.');
        _scheduleReconnect();
        return;
      }
      await UniversalBle.connect(
        deviceId,
        timeout: const Duration(seconds: 15),
      );
      final services = await UniversalBle.discoverServices(deviceId);
      final hasHr = services.any(
        (s) => BleUuidParser.compareStrings(s.uuid, HrUuids.service),
      );
      if (!hasHr) {
        _set(
          SensorStatus.failed,
          'This device isn’t sharing heart rate. Turn on heart-rate '
          'sharing on it (see the tips on the sensor screen) and try again.',
        );
        await _disconnectQuietly();
        _running = false;
        return;
      }
      await _valueSub?.cancel();
      _valueSub = UniversalBle.characteristicValueStream(
        deviceId,
        HrUuids.measurement,
        serviceId: HrUuids.service,
      ).listen(_onValue);
      await UniversalBle.subscribeNotifications(
        deviceId,
        HrUuids.service,
        HrUuids.measurement,
      );
      _attempt = 0;
      _set(SensorStatus.connected);
      _log.info('Connected to $deviceName');
    } catch (e) {
      _log.warning('Connect to $deviceName failed: $e');
      _scheduleReconnect();
    }
  }

  void _onValue(Uint8List bytes) {
    final m = HeartRateMeasurement.parse(bytes);
    if (m == null || !m.isPlausible) return;
    _samples.add(
      HrSample(bpm: m.bpm, timestamp: DateTime.now(), source: HrSourceKind.ble),
    );
  }

  void _scheduleReconnect() {
    if (!_running) return;
    _retry?.cancel();
    _attempt++;
    // 2 s, 4 s, 8 s … capped at 30 s.
    final delay = Duration(seconds: math.min(30, 1 << math.min(_attempt, 5)));
    _set(
      SensorStatus.reconnecting,
      'Connection lost. Retrying in ${delay.inSeconds} s…',
    );
    _retry = Timer(delay, () => unawaited(_connect()));
  }

  Future<void> _disconnectQuietly() async {
    try {
      await UniversalBle.disconnect(deviceId);
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    _running = false;
    _retry?.cancel();
    await _valueSub?.cancel();
    await _connectionSub?.cancel();
    _valueSub = null;
    _connectionSub = null;
    await _disconnectQuietly();
    _set(SensorStatus.idle);
  }
}
