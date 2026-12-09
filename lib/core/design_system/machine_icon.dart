import 'package:flutter/material.dart';

import '../database/app_database.dart';

/// Each indoor machine with a person on it (Material icons have no treadmill
/// or elliptical). The artwork is in assets/icons/ as white-on-transparent
/// PNGs and is tinted here, so it follows the theme like an [Icon].
class MachineIcon extends StatelessWidget {
  const MachineIcon(this.machine, {this.size = 24, this.color, super.key});

  final IndoorMachine machine;
  final double size;

  /// Defaults to the ambient icon colour.
  final Color? color;

  static String asset(IndoorMachine m) => 'assets/icons/${m.name}.png';

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? Colors.white;
    return Semantics(
      label: switch (machine) {
        IndoorMachine.treadmill => 'Treadmill',
        IndoorMachine.elliptical => 'Elliptical',
        IndoorMachine.bike => 'Bike',
      },
      child: Image.asset(
        asset(machine),
        width: size,
        height: size,
        color: c,
        colorBlendMode: BlendMode.srcIn,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      ),
    );
  }
}
