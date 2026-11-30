import 'dart:async';
import 'dart:math' as math;

import '../../core/database/tables.dart';
import 'heart_rate_provider.dart';

/// DEVELOPER TOOL — fake heart rate for testing the app without a sensor.
///
/// Only offered in debug builds, and every sample is tagged
/// [HrSourceKind.simulated] so it is labelled "SIMULATED" everywhere it
/// appears and can never be mistaken for real data.
class SimulatedHeartRateProvider implements HeartRateProvider {
  SimulatedHeartRateProvider({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final _samples = StreamController<HrSample>.broadcast();
  final _states = StreamController<SensorState>.broadcast();
  final _random = math.Random();
  Timer? _timer;
  SensorState _state = SensorState.idle;
  int _t = 0;

  @override
  HrSourceKind get kind => HrSourceKind.simulated;
  @override
  Stream<HrSample> get samples => _samples.stream;
  @override
  Stream<SensorState> get states => _states.stream;
  @override
  SensorState get state => _state;

  @override
  Future<void> start() async {
    _timer?.cancel();
    _state = const SensorState(
      SensorStatus.connected,
      deviceName: 'Simulated sensor',
    );
    _states.add(_state);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _t++;
      // Slow wave between ~125 and ~165 bpm plus a little noise.
      final bpm = 145 + 20 * math.sin(_t / 90) + _random.nextInt(5) - 2;
      _samples.add(
        HrSample(
          bpm: bpm.round(),
          timestamp: _clock(),
          source: HrSourceKind.simulated,
        ),
      );
    });
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _state = SensorState.idle;
    _states.add(_state);
  }
}
