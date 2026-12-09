import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'location_fix.dart';

enum LocationReadiness { ready, serviceDisabled, denied, deniedForever }

/// The phone's GPS, behind an interface so run logic can be tested with
/// recorded or simulated tracks.
abstract class LocationSource {
  /// Checks (and optionally asks for) "while using the app" permission.
  Future<LocationReadiness> check({bool request = false});

  /// Continuous high-accuracy fixes. With [background] true this keeps
  /// running with the screen locked (Android: a foreground-service
  /// notification; iOS: background location mode with the blue indicator).
  Stream<LocationFix> track({required bool background});

  /// Treadmill runs: no GPS needed, but Android still needs a foreground
  /// service to keep heart rate and voice alive with the screen locked.
  /// A low-power location stream provides it; its fixes are ignored.
  Stream<LocationFix> keepAlive();

  Future<void> openAppSettings();
  Future<void> openLocationSettings();
}

class GeolocatorLocationSource implements LocationSource {
  @override
  Future<LocationReadiness> check({bool request = false}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationReadiness.serviceDisabled;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied && request) {
      p = await Geolocator.requestPermission();
    }
    return switch (p) {
      LocationPermission.whileInUse ||
      LocationPermission.always => LocationReadiness.ready,
      LocationPermission.deniedForever => LocationReadiness.deniedForever,
      _ => LocationReadiness.denied,
    };
  }

  @override
  Stream<LocationFix> track({required bool background}) {
    return Geolocator.getPositionStream(locationSettings: _settings(background))
        .map(
          (p) => LocationFix(
            timestamp: p.timestamp,
            latitude: p.latitude,
            longitude: p.longitude,
            accuracyM: p.accuracy,
            altitudeM: p.hasAltitude ? p.altitude : null,
            speedMps: p.hasSpeed ? p.speed : null,
          ),
        );
  }

  @override
  Stream<LocationFix> keepAlive() {
    final LocationSettings settings;
    if (!kIsWeb && Platform.isAndroid) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.lowest,
        distanceFilter: 1000,
        intervalDuration: const Duration(minutes: 5),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Zone Coach is recording your indoor session',
          notificationText:
              'Heart rate and voice cues stay on while your screen is '
              'locked.',
          notificationChannelName: 'Run recording',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    } else {
      // iOS keeps Bluetooth and audio alive through its own background
      // modes; nothing to hold open.
      return const Stream.empty();
    }
    return Geolocator.getPositionStream(locationSettings: settings).map(
      (p) => LocationFix(
        timestamp: p.timestamp,
        latitude: p.latitude,
        longitude: p.longitude,
        accuracyM: p.accuracy,
      ),
    );
  }

  LocationSettings _settings(bool background) {
    if (!kIsWeb && Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
        // This starts an Android "foreground service": a notification that
        // tells Android the app is doing something the user asked for, so it
        // keeps GPS, Bluetooth and voice running while the screen is locked.
        foregroundNotificationConfig: background
            ? const ForegroundNotificationConfig(
                notificationTitle: 'Zone Coach is recording your run',
                notificationText:
                    'GPS, heart rate and voice cues stay on while your '
                    'screen is locked.',
                notificationChannelName: 'Run recording',
                enableWakeLock: true,
                setOngoing: true,
              )
            : null,
      );
    }
    if (!kIsWeb && Platform.isIOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.best,
        activityType: ActivityType.fitness,
        distanceFilter: 0,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: background,
        showBackgroundLocationIndicator: background,
      );
    }
    return const LocationSettings(accuracy: LocationAccuracy.best);
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
