import 'dart:async';

import 'package:universal_ble/universal_ble.dart';

import 'ble_heart_rate_provider.dart';

enum BleReadiness { ready, bluetoothOff, permissionDenied, unsupported }

/// A nearby Bluetooth device as shown in the sensor picker.
class FoundSensor {
  const FoundSensor({
    required this.id,
    required this.name,
    required this.rssi,
    required this.advertisesHeartRate,
  });

  final String id;
  final String name;
  final int? rssi;

  /// True when the device says up-front that it has the HR service. Some
  /// devices only reveal it after connecting, so others are still listed.
  final bool advertisesHeartRate;

  bool get looksLikeHrSensor =>
      advertisesHeartRate ||
      RegExp(
        r'fitbit|air|charge|pixel|polar|garmin|hrm|wahoo|tickr|coospo|'
        r'heart|\bhr\b|whoop|suunto|coros|scosche|amazfit|verity|'
        r'forerunner|fenix|venu|galaxy watch|apple watch|broadcast',
        caseSensitive: false,
      ).hasMatch(name);
}

/// Finds nearby heart-rate sensors for the user to pick from.
class BleScanner {
  Future<BleReadiness> ensureReady() async {
    try {
      if (!await UniversalBle.hasPermissions()) {
        await UniversalBle.requestPermissions();
        if (!await UniversalBle.hasPermissions()) {
          return BleReadiness.permissionDenied;
        }
      }
      final state = await UniversalBle.getBluetoothAvailabilityState();
      return switch (state) {
        AvailabilityState.poweredOn => BleReadiness.ready,
        AvailabilityState.unsupported => BleReadiness.unsupported,
        AvailabilityState.unauthorized => BleReadiness.permissionDenied,
        _ => BleReadiness.bluetoothOff,
      };
    } catch (_) {
      return BleReadiness.permissionDenied;
    }
  }

  /// Emits the growing list of devices found, strongest signal first.
  /// Cancel the subscription to stop scanning.
  Stream<List<FoundSensor>> scan() {
    final found = <String, FoundSensor>{};
    late StreamController<List<FoundSensor>> controller;
    StreamSubscription<BleDevice>? sub;

    controller = StreamController<List<FoundSensor>>(
      onListen: () async {
        sub = UniversalBle.scanStream.listen((d) {
          final name = d.name ?? d.rawName;
          if (name == null || name.isEmpty) return;
          found[d.deviceId] = FoundSensor(
            id: d.deviceId,
            name: name,
            rssi: d.rssi,
            advertisesHeartRate: d.services.any(
              (s) => BleUuidParser.compareStrings(s, HrUuids.service),
            ),
          );
          final list = found.values.toList()
            ..sort((a, b) => (b.rssi ?? -999).compareTo(a.rssi ?? -999));
          controller.add(list);
        });
        try {
          await UniversalBle.startScan();
        } catch (e) {
          controller.addError(e);
        }
      },
      onCancel: () async {
        await sub?.cancel();
        try {
          await UniversalBle.stopScan();
        } catch (_) {}
        await controller.close();
      },
    );
    return controller.stream;
  }
}
