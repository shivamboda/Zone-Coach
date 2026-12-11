import 'package:flutter/material.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/design_system/app_logo.dart';
import '../../../../core/design_system/machine_icon.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/utils/activity.dart';
import '../../../../core/utils/formatters.dart';
import '../../../ghostlap/domain/route_geometry.dart';
import '../../../ghostlap/presentation/route_shape.dart';

/// Colours for one look of the share card.
class ShareTheme {
  const ShareTheme({
    required this.name,
    required this.background,
    required this.text,
    required this.muted,
    required this.route,
    required this.panel,
    required this.panelText,
    required this.panelMuted,
    required this.zones,
    this.shadow = false,
  });

  final String name;

  /// Null = transparent (a sticker to put over your own photo).
  final Color? background;
  final Color text;
  final Color muted;
  final Color route;
  final Color panel;
  final Color panelText;
  final Color panelMuted;
  final List<Color> zones;

  /// Soft text shadow, so white text reads on any photo.
  final bool shadow;

  static const midnight = ShareTheme(
    name: 'Midnight',
    background: AppColors.bgDark,
    text: Color(0xFFF2F4F5),
    muted: Color(0xFF8C939B),
    route: AppColors.volt,
    panel: Color(0xFF16191D),
    panelText: Color(0xFFF2F4F5),
    panelMuted: Color(0xFF8C939B),
    zones: _darkZones,
  );

  static const volt = ShareTheme(
    name: 'Volt',
    background: AppColors.volt,
    text: AppColors.ink,
    muted: Color(0xFF3F4A12),
    route: AppColors.ink,
    panel: AppColors.ink,
    panelText: Color(0xFFF2F4F5),
    panelMuted: Color(0xFF8C939B),
    zones: _darkZones,
  );

  static const bone = ShareTheme(
    name: 'Bone',
    background: AppColors.bgLight,
    text: AppColors.ink,
    muted: Color(0xFF5D6268),
    route: AppColors.ink,
    panel: AppColors.surfaceLight,
    panelText: AppColors.ink,
    panelMuted: Color(0xFF5D6268),
    zones: _lightZones,
  );

  static const clear = ShareTheme(
    name: 'Clear',
    background: null,
    text: Colors.white,
    muted: Color(0xDDFFFFFF),
    route: AppColors.volt,
    panel: Color(0x66000000),
    panelText: Colors.white,
    panelMuted: Color(0xCCFFFFFF),
    zones: _darkZones,
    shadow: true,
  );

  static const all = [midnight, volt, bone, clear];

  static const _darkZones = AppColors.zones;
  static const _lightZones = AppColors.zonesLight;
}

/// The image people share: route, headline numbers and time in zones.
/// Laid out at 360×640 logical px and captured at 3× (1080×1920, a story).
class RunShareCard extends StatelessWidget {
  const RunShareCard({
    required this.run,
    required this.theme,
    this.path,
    this.zoneTimes,
    super.key,
  });

  static const size = Size(360, 640);

  final Run run;
  final ShareTheme theme;
  final List<LatLon>? path;

  /// Time in zones 1–5 (index 0 = below zone 1, ignored), or null.
  final List<Duration>? zoneTimes;

  @override
  Widget build(BuildContext context) {
    final t = theme;
    final shadows = t.shadow
        ? const [Shadow(color: Color(0x99000000), blurRadius: 8)]
        : null;
    TextStyle style(double size, FontWeight w, Color c, {double ls = 0}) =>
        TextStyle(
          fontFamily: 'Roboto',
          fontSize: size,
          fontWeight: w,
          color: c,
          letterSpacing: ls,
          height: 1.1,
          shadows: shadows,
          decoration: TextDecoration.none,
        );

    final pace = Fmt.paceFrom(
      metres: run.distanceM,
      movingMs: run.movingTimeMs,
    );
    final hasDistance = run.distanceM >= 10;
    final showPace = run.isRunning && hasDistance;
    final machine = run.indoor ? run.indoorMachine : null;
    final hasRoute = !run.indoor && path != null && path!.length > 1;

    final stats = <(String, String, String)>[
      if (hasDistance) ('TIME', Fmt.duration(run.movingTimeMs), ''),
      if (showPace) ('PACE', Fmt.pace(pace), '/km'),
      if (run.avgHr != null) ('AVG HR', '${run.avgHr}', 'bpm'),
      if (!showPace && run.maxHr != null) ('MAX HR', '${run.maxHr}', 'bpm'),
    ];

    // Long values (a 1:45:30 marathon) shrink to fit instead of clipping.
    Widget fit(Widget child) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: child,
    );

    Widget hero(String value, String unit) => fit(
      Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(value, style: style(76, FontWeight.w900, t.text, ls: -3)),
          const SizedBox(width: 6),
          Text(unit, style: style(22, FontWeight.w700, t.muted)),
        ],
      ),
    );

    return SizedBox.fromSize(
      size: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: t.background),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const AppLogo(size: 26),
                  const SizedBox(width: 8),
                  Text(
                    'ZONE COACH',
                    style: style(12, FontWeight.w900, t.text, ls: 2),
                  ),
                  const Spacer(),
                  Text(
                    Fmt.shortDate(run.startedAt).toUpperCase(),
                    style: style(12, FontWeight.w700, t.muted, ls: 1.2),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                Fmt.runTitle(run.startedAt, noun: run.noun),
                style: style(26, FontWeight.w900, t.text, ls: -0.5),
              ),
              if (machine != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    machine.label.toUpperCase(),
                    style: style(12, FontWeight.w700, t.muted, ls: 1.5),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: hasRoute
                      ? RouteShape(
                          path: path!,
                          strokeWidth: 5,
                          color: t.route,
                          markerColor: t.text,
                        )
                      : Center(
                          child: machine != null
                              ? MachineIcon(machine, size: 150, color: t.route)
                              : Icon(
                                  Icons.directions_run_rounded,
                                  size: 120,
                                  color: t.route,
                                ),
                        ),
                ),
              ),
              if (hasDistance)
                hero(Fmt.km(run.distanceM), 'km')
              else
                hero(Fmt.duration(run.movingTimeMs), ''),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (final (label, value, unit) in stats)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: style(10, FontWeight.w700, t.muted, ls: 1.2),
                          ),
                          const SizedBox(height: 4),
                          fit(
                            Text.rich(
                              TextSpan(
                                text: value,
                                style: style(22, FontWeight.w900, t.text),
                                children: [
                                  if (unit.isNotEmpty)
                                    TextSpan(
                                      text: ' $unit',
                                      style: style(
                                        11,
                                        FontWeight.w700,
                                        t.muted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (zoneTimes != null) ...[
                const SizedBox(height: 18),
                _ZonePanel(times: zoneTimes!, theme: t, style: style),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ZonePanel extends StatelessWidget {
  const _ZonePanel({
    required this.times,
    required this.theme,
    required this.style,
  });

  final List<Duration> times;
  final ShareTheme theme;
  final TextStyle Function(double, FontWeight, Color, {double ls}) style;

  @override
  Widget build(BuildContext context) {
    final t = theme;
    final secs = [for (var z = 1; z <= 5; z++) times[z].inSeconds];
    final total = secs.fold<int>(0, (a, b) => a + b);
    if (total == 0) return const SizedBox.shrink();
    final pct = [for (final s in secs) (s * 100 / total).round()];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: t.panel,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TIME IN ZONES',
            style: style(10, FontWeight.w700, t.panelMuted, ls: 1.2),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    if (secs[i] > 0)
                      Expanded(
                        flex: secs[i],
                        child: Container(
                          color: t.zones[i],
                          margin: EdgeInsets.only(right: i < 4 ? 2 : 0),
                        ),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 5; i++)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: t.zones[i],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Z${i + 1} ',
                          style: style(10, FontWeight.w700, t.panelMuted),
                        ),
                        Text(
                          '${pct[i]}%',
                          style: style(10, FontWeight.w900, t.panelText),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
