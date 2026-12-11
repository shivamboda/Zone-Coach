import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/route_geometry.dart';

/// Draws a route's outline from its GPS points — no map tiles, so no
/// network and no third-party map service. Start = dot, finish = ring.
class RouteShape extends StatelessWidget {
  const RouteShape({
    required this.path,
    this.strokeWidth = 3,
    this.color,
    this.markerColor,
    super.key,
  });

  final List<LatLon> path;
  final double strokeWidth;

  /// Line and start/finish marker colours; default to the theme's.
  final Color? color;
  final Color? markerColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomPaint(
      painter: _RoutePainter(
        path,
        color ?? theme.colorScheme.primary,
        markerColor ?? theme.colorScheme.onSurface,
        strokeWidth,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.path, this.color, this.markerColor, this.width);

  final List<LatLon> path;
  final Color color;
  final Color markerColor;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    if (path.length < 2) return;
    final proj = LocalProjection(path.first);
    final pts = path.map(proj.toXY).toList();
    var minX = pts.first.$1, maxX = minX, minY = pts.first.$2, maxY = minY;
    for (final p in pts) {
      minX = math.min(minX, p.$1);
      maxX = math.max(maxX, p.$1);
      minY = math.min(minY, p.$2);
      maxY = math.max(maxY, p.$2);
    }
    final pad = width * 3;
    final spanX = math.max(maxX - minX, 1.0);
    final spanY = math.max(maxY - minY, 1.0);
    final scale = math.min(
      (size.width - 2 * pad) / spanX,
      (size.height - 2 * pad) / spanY,
    );
    final offX = (size.width - spanX * scale) / 2;
    final offY = (size.height - spanY * scale) / 2;
    // North up: screen y grows downwards.
    Offset o((double, double) p) => Offset(
      offX + (p.$1 - minX) * scale,
      size.height - (offY + (p.$2 - minY) * scale),
    );

    final line = Path()..moveTo(o(pts.first).dx, o(pts.first).dy);
    for (final p in pts.skip(1)) {
      final q = o(p);
      line.lineTo(q.dx, q.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(o(pts.first), width * 1.6, Paint()..color = markerColor);
    canvas.drawCircle(
      o(pts.last),
      width * 1.6,
      Paint()
        ..color = markerColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 0.8,
    );
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.path != path || old.color != color;
}
