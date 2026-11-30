import 'package:zone_coach/sensors/location/location_fix.dart';

/// Metres per degree of latitude (close enough for test tracks).
const metresPerDegLat = 111195.0;

/// Builds a simulated straight-line run heading north from (0, 0):
/// one fix per second at [speedMps], with a constant [accuracyM].
/// SIMULATED DATA — for automated tests only.
List<LocationFix> straightTrack({
  required DateTime start,
  required int seconds,
  double speedMps = 3.0,
  double accuracyM = 5,
  double startMetres = 0,
}) => [
  for (var i = 0; i <= seconds; i++)
    fixAt(
      start.add(Duration(seconds: i)),
      northMetres: startMetres + i * speedMps,
      accuracyM: accuracyM,
    ),
];

LocationFix fixAt(
  DateTime t, {
  required double northMetres,
  double eastMetres = 0,
  double accuracyM = 5,
}) => LocationFix(
  timestamp: t,
  latitude: northMetres / metresPerDegLat,
  longitude: eastMetres / metresPerDegLat,
  accuracyM: accuracyM,
);
