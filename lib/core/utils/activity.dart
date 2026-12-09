import 'package:flutter/material.dart';

import '../database/app_database.dart';

/// Names and rules for each indoor machine, in one place.
extension IndoorMachineInfo on IndoorMachine {
  /// "Treadmill", "Elliptical", "Bike".
  String get label => switch (this) {
    IndoorMachine.treadmill => 'Treadmill',
    IndoorMachine.elliptical => 'Elliptical',
    IndoorMachine.bike => 'Bike',
  };

  /// What a session is called: "treadmill run", "elliptical workout"...
  String get noun => switch (this) {
    IndoorMachine.treadmill => 'treadmill run',
    IndoorMachine.elliptical => 'elliptical workout',
    IndoorMachine.bike => 'bike workout',
  };

  /// Only a treadmill is running: its distance counts towards running
  /// totals and pace (min/km) means something. An elliptical or bike
  /// "distance" is the machine's own estimate, kept but not mixed in.
  bool get isRunning => this == IndoorMachine.treadmill;

  IconData get icon => switch (this) {
    IndoorMachine.treadmill => Icons.directions_run_rounded,
    IndoorMachine.elliptical => Icons.fitness_center_rounded,
    IndoorMachine.bike => Icons.pedal_bike_rounded,
  };
}

/// What kind of session a saved run is.
extension RunActivity on Run {
  /// The indoor machine, or null outdoors. Indoor rows from before schema
  /// v3 have no machine: they were all treadmill runs.
  IndoorMachine? get indoorMachine =>
      indoor ? (machine ?? IndoorMachine.treadmill) : null;

  /// Outdoor runs and treadmill runs: pace and running distance apply.
  bool get isRunning => indoorMachine?.isRunning ?? true;

  /// "run", "treadmill run", "elliptical workout"...
  String get noun => indoorMachine?.noun ?? 'run';
}
