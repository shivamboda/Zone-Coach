import 'dart:math' as math;

/// One position reading from the phone's GPS.
class LocationFix {
  const LocationFix({
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    this.altitudeM,
    this.speedMps,
  });

  final DateTime timestamp;
  final double latitude;
  final double longitude;

  /// Horizontal accuracy radius reported by the OS (68 % confidence), metres.
  final double accuracyM;
  final double? altitudeM;
  final double? speedMps;
}

const _earthRadiusM = 6371008.8;

double _rad(double deg) => deg * math.pi / 180;

/// Great-circle distance in metres between two coordinates (haversine).
/// Accurate to well under 0.5 % at running distances.
double haversineM(double lat1, double lon1, double lat2, double lon2) {
  final dLat = _rad(lat2 - lat1);
  final dLon = _rad(lon2 - lon1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(lat1)) *
          math.cos(_rad(lat2)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * _earthRadiusM * math.asin(math.min(1, math.sqrt(a)));
}

double distanceBetween(LocationFix a, LocationFix b) =>
    haversineM(a.latitude, a.longitude, b.latitude, b.longitude);
