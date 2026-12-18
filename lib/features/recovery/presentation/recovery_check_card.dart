import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/tokens.dart';

import 'dart:math' as math;

import '../../../core/utils/formatters.dart';
import '../../zone_coach/domain/hr_zones.dart';
import '../domain/recovery_test.dart';

/// The zone a test started in. Older tests didn't store it: worked out
/// from today's zones. 0 when unknown.
int startZoneOf(RecoverySession s, HrZones? zones) =>
    s.startZone ?? zones?.zoneOf(s.startHr) ?? 0;

int dropAt(RecoverySession s, int? later) => s.startHr - later!;

bool isCounted(RecoverySession s) => s.status == RecoveryStatus.complete;

/// Tests comparable with [s]: same kind, same starting zone, counted,
/// taken before it. Newest first.
List<RecoverySession> comparableBefore(
  RecoverySession s,
  List<RecoverySession> all,
  HrZones? zones,
) {
  final zone = startZoneOf(s, zones);
  return [
    for (final o in all)
      if (o.id != s.id &&
          o.mode == s.mode &&
          (o.walked ?? false) == (s.walked ?? false) &&
          isCounted(o) &&
          o.startedAt.isBefore(s.startedAt) &&
          startZoneOf(o, zones) == zone)
        o,
  ]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
}

/// "Your usual": the median 1-minute drop of up to the last 5 comparable
/// tests. A median, so one odd test doesn't move it.
int? usualDrop(List<RecoverySession> comparable) {
  if (comparable.isEmpty) return null;
  final drops = [for (final o in comparable.take(5)) dropAt(o, o.hr60)]..sort();
  final n = drops.length;
  return n.isOdd
      ? drops[n ~/ 2]
      : ((drops[n ~/ 2 - 1] + drops[n ~/ 2]) / 2).round();
}

/// Within this many bpm of the usual counts as "about the same": smaller
/// differences are within normal test-to-test noise.
const usualBand = 2;

/// Numbers line up in columns.
const _tabular = [FontFeature.tabularFigures()];

/// Small tinted pill: "Z5", "walked", "+4 vs usual".
class Pill extends StatelessWidget {
  const Pill(this.text, {this.color, this.icon, super.key});
  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.onSurfaceVariant;
    final (:fill, :fg) = accentTint(context, c);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: theme.textTheme.labelMedium?.copyWith(
              color: fg,
              letterSpacing: 0.4,
              fontFeatures: _tabular,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Z5" in the zone's colour.
class ZonePill extends StatelessWidget {
  const ZonePill(this.zone, {super.key});
  final int zone;

  @override
  Widget build(BuildContext context) => zone < 1 || zone > 5
      ? const SizedBox.shrink()
      : Pill('Z$zone', color: AppPalette.of(context).zone(zone));
}

/// How a drop compares with the usual: +4, -3, = or "first".
(String, Color?) usualChip(BuildContext context, int drop, int? usual) {
  if (usual == null) return ('First check', null);
  final diff = drop - usual;
  if (diff.abs() <= usualBand) return ('= usual', null);
  return diff > 0
      ? ('+$diff vs usual', AppPalette.of(context).data)
      : ('−${-diff} vs usual', AppColors.warning);
}

/// The latest recovery check: one big number, a drawn descent, three
/// stats. No sentences. Null [session] draws the empty, dashed version.
class RecoveryHero extends StatelessWidget {
  const RecoveryHero({
    required this.session,
    this.zone = 0,
    this.usual,
    this.label = 'LATEST',
    this.emptyHint = 'Finish a Z3+ run, then stand still 2 min',
    super.key,
  });

  final RecoverySession? session;
  final int zone;
  final int? usual;
  final String label;
  final String emptyHint;

  @override
  Widget build(BuildContext context) {
    final s = session;
    // A result saved moments ago draws itself once; older ones just show.
    final fresh =
        s != null &&
        isCounted(s) &&
        DateTime.now().difference(s.createdAt).inSeconds.abs() < 20 &&
        !MediaQuery.disableAnimationsOf(context);
    if (!fresh) return _card(context, 1);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1300),
      builder: (context, p, _) => _card(context, p),
    );
  }

  /// [p] 0–1: how much of the curve is drawn; the pill fades in last.
  Widget _card(BuildContext context, double p) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final accent = AppPalette.of(context).data;
    final s = session;
    final counted = s != null && isCounted(s);
    final d60 = counted ? dropAt(s, s.hr60) : null;
    final d120 = counted ? dropAt(s, s.hr120) : null;
    final big = theme.textTheme.displayLarge?.copyWith(
      color: counted ? null : theme.colorScheme.outline,
      fontFeatures: _tabular,
    );
    final chip = d60 == null ? null : usualChip(context, d60, usual);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  s == null
                      ? 'RECOVERY'
                      : '$label · ${Fmt.shortDate(s.startedAt).toUpperCase()}',
                  style: theme.textTheme.labelMedium?.copyWith(color: muted),
                ),
                const Spacer(),
                if (s?.walked == true) ...[
                  const Pill('walked', icon: Icons.directions_walk_rounded),
                  const SizedBox(width: AppSpacing.xs),
                ],
                ZonePill(zone),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: d60?.toString() ?? '––', style: big),
                            TextSpan(
                              text: ' bpm',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        s != null && !counted
                            ? 'Not counted'
                            : '1-MIN DROP'
                                  '${d60 == null ? '' : ' · ${dropPercent(s!.startHr, d60)}%'}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                      if (chip != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Opacity(
                          opacity: Curves.easeOut.transform(
                            ((p - 0.75) / 0.25).clamp(0.0, 1.0),
                          ),
                          child: Pill(chip.$1, color: chip.$2),
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(
                  width: 120,
                  height: 84,
                  child: CustomPaint(
                    painter: DescentPainter(
                      start: counted ? s.startHr : null,
                      hr60: counted ? s.hr60 : null,
                      hr120: counted ? s.hr120 : null,
                      usual: counted ? usual : null,
                      line: counted ? accent : theme.colorScheme.outline,
                      muted: muted,
                      surface:
                          theme.cardTheme.color ?? theme.colorScheme.surface,
                      progress: Curves.easeInOutCubic.transform(
                        (p / 0.8).clamp(0.0, 1.0),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Divider(height: 1, color: theme.colorScheme.outline),
            const SizedBox(height: AppSpacing.md),
            if (s == null || !counted)
              Row(
                children: [
                  Icon(Icons.flag_rounded, size: 16, color: muted),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      s == null
                          ? emptyHint
                          : (s.hr60 != null && s.hr60! > s.startHr
                                ? 'Heart rate rose'
                                : 'Signal lost'),
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  _Stat(
                    label: '2 MIN',
                    value: '$d120',
                    sub: '${dropPercent(s.startHr, d120!)}%',
                  ),
                  _Stat(label: 'START', value: '${s.startHr}', sub: 'bpm'),
                  _Stat(
                    label: 'USUAL',
                    value: usual?.toString() ?? '—',
                    sub: usual == null ? '' : 'bpm',
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.sub});
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(color: muted),
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: _tabular,
                  ),
                ),
                TextSpan(
                  text: ' $sub',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Heart rate from start, at 1 min and at 2 min, as a falling curve. A
/// short tick at 1 min marks the usual. With no data: a dashed outline.
class DescentPainter extends CustomPainter {
  DescentPainter({
    required this.start,
    required this.hr60,
    required this.hr120,
    required this.usual,
    required this.line,
    required this.muted,
    required this.surface,
    this.progress = 1,
  });

  /// 0–1: how much of the curve is drawn, start to 2 min.
  final double progress;

  final int? start;
  final int? hr60;
  final int? hr120;
  final int? usual;
  final Color line;
  final Color muted;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 7.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    final ghost = start == null || hr60 == null || hr120 == null;
    final List<double> ys;
    double? tickY;
    if (ghost) {
      ys = [0, 0.62, 1];
    } else {
      final top = start!.toDouble();
      final usualHr = usual == null ? null : top - usual!;
      final lo = math.min(hr120!.toDouble(), usualHr ?? double.infinity);
      final range = math.max(1.0, top - lo);
      double y(num v) => ((top - v) / range).clamp(0.0, 1.0);
      ys = [0, y(hr60!), y(hr120!)];
      if (usualHr != null) tickY = pad + y(usualHr) * h;
    }
    final pts = [
      for (var i = 0; i < 3; i++) Offset(pad + w * i / 2, pad + ys[i] * h),
    ];
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (var i = 0; i < 2; i++) {
      final a = pts[i], b = pts[i + 1];
      final mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = ghost ? 2 : 3
      ..strokeCap = StrokeCap.round;
    if (ghost) {
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 10) {
          canvas.drawPath(m.extractPath(d, d + 5), stroke);
        }
      }
    } else {
      // Soft fill under the curve.
      final fill = Path.from(path)
        ..lineTo(pts[2].dx, size.height)
        ..lineTo(pts[0].dx, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              line.withValues(alpha: 0.22 * progress),
              line.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      );
      if (progress >= 1) {
        canvas.drawPath(path, stroke);
      } else {
        for (final m in path.computeMetrics()) {
          canvas.drawPath(m.extractPath(0, m.length * progress), stroke);
        }
      }
    }
    if (tickY != null && progress >= 1) {
      canvas.drawLine(
        Offset(pts[1].dx - 9, tickY),
        Offset(pts[1].dx + 9, tickY),
        Paint()
          ..color = muted
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
    for (var i = 0; i < 3; i++) {
      // Each dot pops in as the line reaches it.
      final reach = ghost
          ? 1.0
          : ((progress - i / 2) / 0.1 + 1).clamp(0.0, 1.0);
      if (reach <= 0) continue;
      final r = (i == 1 ? 5.0 : 4.0) * reach;
      canvas.drawCircle(pts[i], r + 2, Paint()..color = surface);
      canvas.drawCircle(
        pts[i],
        r,
        ghost
            ? (Paint()
                ..color = line
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2)
            : (Paint()..color = i == 0 ? muted : line),
      );
    }
  }

  @override
  bool shouldRepaint(DescentPainter o) =>
      o.progress != progress ||
      o.start != start ||
      o.hr60 != hr60 ||
      o.hr120 != hr120 ||
      o.usual != usual ||
      o.line != line;
}

/// The recovery check taken after this run, if any (run summary).
class RunRecoverySection extends ConsumerWidget {
  const RunRecoverySection({required this.runId, super.key});
  final String runId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(recoverySessionsProvider).value ?? const [];
    final zones = ref.watch(zoneSettingsProvider).value?.zones;
    final mine = all.where((s) => s.runId == runId).toList();
    if (mine.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final s in mine) ...[
          const SizedBox(height: AppSpacing.md),
          RecoveryHero(
            session: s,
            zone: startZoneOf(s, zones),
            usual: usualDrop(comparableBefore(s, all, zones)),
            label: 'RECOVERY',
          ),
        ],
      ],
    );
  }
}
