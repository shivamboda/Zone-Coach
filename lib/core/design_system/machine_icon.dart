import 'package:flutter/material.dart';

import '../database/app_database.dart';

/// Line drawings of each indoor machine, side view, facing right. Material
/// icons have nothing for a treadmill or an elliptical (and only an outdoor
/// bike), so these are drawn here on a 24 x 24 grid in the same rounded
/// 2-unit stroke as the Material outlined icons.
class MachineIcon extends StatelessWidget {
  const MachineIcon(this.machine, {this.size = 24, this.color, super.key});

  final IndoorMachine machine;
  final double size;

  /// Defaults to the ambient icon colour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? Colors.white;
    return Semantics(
      label: switch (machine) {
        IndoorMachine.treadmill => 'Treadmill',
        IndoorMachine.elliptical => 'Elliptical',
        IndoorMachine.bike => 'Bike',
      },
      child: CustomPaint(
        size: Size.square(size),
        painter: _MachinePainter(machine, c),
      ),
    );
  }
}

sealed class _Shape {
  const _Shape();
}

class _Line extends _Shape {
  const _Line(this.points);
  final List<Offset> points;
}

class _Circle extends _Shape {
  const _Circle(this.c, this.r);
  final Offset c;
  final double r;
}

class _Pill extends _Shape {
  const _Pill(this.rect);
  final Rect rect;
}

const _o = Offset.new;

/// The drawings, in 24-unit grid coordinates.
final Map<IndoorMachine, List<_Shape>> _machineShapes = {
  IndoorMachine.treadmill: [
    // Deck (belt) and the upright with console and handrail.
    _Pill(Rect.fromLTWH(2, 16.5, 15.5, 3.5)),
    _Line([_o(16, 16.5), _o(19.5, 5.5), _o(21.5, 4.5)]),
    _Line([_o(18.7, 8), _o(14, 9.5)]),
    // Runner, mid-stride on the belt.
    _Circle(_o(9, 3.2), 1.7),
    _Line([_o(8.6, 6), _o(7.6, 10.5), _o(10, 12.8), _o(9.2, 15)]),
    _Line([_o(7.6, 10.5), _o(5.2, 12.6), _o(3.7, 12.1)]),
    _Line([_o(8.4, 7.2), _o(10.8, 8.6), _o(12.3, 7.6)]),
    _Line([_o(8.4, 7.2), _o(6.2, 8.7)]),
  ],
  IndoorMachine.elliptical: [
    // Base, flywheel at the back, front upright.
    _Line([_o(2, 21), _o(21, 21)]),
    _Circle(_o(4.8, 16.8), 2.4),
    _Line([_o(18.5, 21), _o(17.5, 10)]),
    // Pedal rail from the flywheel to the front.
    _Line([_o(4.8, 16.8), _o(16.5, 18.5)]),
    // Tall handle arm, swinging in front of the person.
    _Line([_o(16.5, 18.5), _o(17.5, 10), _o(16.2, 4)]),
    // Person standing upright, hands on the handle.
    _Circle(_o(10.5, 3), 1.7),
    _Line([_o(10.4, 5.8), _o(10.6, 11)]),
    _Line([_o(10.6, 11), _o(12.4, 14.2), _o(13, 17.6)]),
    _Line([_o(10.6, 11), _o(9, 14.4), _o(8.4, 17.2)]),
    _Line([_o(10.5, 7), _o(13.5, 9.2), _o(16, 7)]),
  ],
  IndoorMachine.bike: [
    // Base, seat post, flywheel at the front, front post and handlebar.
    _Line([_o(3, 21), _o(20, 21)]),
    _Line([_o(6.5, 21), _o(8.5, 12.5)]),
    _Circle(_o(16.5, 16.5), 3),
    _Line([_o(8, 15), _o(16.5, 16.5)]),
    _Line([_o(14.8, 21), _o(16.5, 16.5), _o(14.5, 9), _o(17.5, 8.5)]),
    // Rider leaning forward, hands on the bar, foot on the pedal.
    _Circle(_o(11.6, 3.4), 1.7),
    _Line([_o(8.6, 11.8), _o(11.4, 6.4)]),
    _Line([_o(11, 7.2), _o(14.5, 9)]),
    _Line([_o(8.6, 11.8), _o(12.6, 12.6), _o(11.2, 16.4)]),
  ],
};

class _MachinePainter extends CustomPainter {
  _MachinePainter(this.machine, this.color);
  final IndoorMachine machine;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final s in _machineShapes[machine]!) {
      switch (s) {
        case _Line(:final points):
          final path = Path()..moveTo(points.first.dx, points.first.dy);
          for (final p in points.skip(1)) {
            path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path, paint);
        case _Circle(:final c, :final r):
          canvas.drawCircle(c, r, paint);
        case _Pill(:final rect):
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
            paint,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_MachinePainter old) =>
      old.machine != machine || old.color != color;
}
