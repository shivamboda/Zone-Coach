import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/sensors/heart_rate/ble/ble_heart_rate_provider.dart';
import 'package:zone_coach/sensors/heart_rate/heart_rate_provider.dart';

void main() {
  test('"connection lost" is only said of a connection that existed', () {
    for (final p in SensorProblem.values) {
      expect(
        p.message('My band').contains('lost'),
        p == SensorProblem.lost,
        reason: p.name,
      );
    }
    expect(
      SensorProblem.bluetoothOff.message('x'),
      contains('Bluetooth is off'),
    );
    expect(SensorProblem.notFound.message('My band'), contains('My band'));
    expect(SensorProblem.notFound.status, SensorStatus.connecting);
    expect(SensorProblem.lost.status, SensorStatus.reconnecting);
  });

  test('retries stay quick until the first connection', () {
    int d(int n, bool ever) =>
        BleHeartRateProvider.retryDelay(n, everConnected: ever).inSeconds;
    expect([for (var n = 1; n <= 6; n++) d(n, false)], [2, 4, 8, 8, 8, 8]);
    expect([for (var n = 1; n <= 6; n++) d(n, true)], [2, 4, 8, 16, 30, 30]);
  });
}
