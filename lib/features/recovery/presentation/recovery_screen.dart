import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../zone_coach/domain/hr_zones.dart';
import 'recovery_check_card.dart';

/// Recovery chart series colours, from the theme's palette.
Color oneMinColor(BuildContext context) => AppPalette.of(context).data;
Color twoMinColor(BuildContext context) => AppPalette.of(context).twoMin;

/// Checks needed in one zone before a trend is drawn.
const _trendMin = 3;

const _tabular = [FontFeature.tabularFigures()];

/// Latest check, the trend for its zone, and every check. Numbers and
/// shapes, not sentences.
class RecoveryScreen extends ConsumerWidget {
  const RecoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(recoverySessionsProvider);
    final zones = ref.watch(zoneSettingsProvider).value?.zones;
    return Scaffold(
      appBar: AppBar(title: const Text('Recovery')),
      body: sessions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(message: '$e'),
        data: (all) {
          final checks = all
              .where((s) => s.mode == RecoveryMode.afterRun)
              .toList();
          final earlier = all
              .where((s) => s.mode != RecoveryMode.afterRun)
              .toList();
          final latest = checks.where(isCounted).firstOrNull;
          final zone = latest == null ? 0 : startZoneOf(latest, zones);
          final inZone = latest == null
              ? const <RecoverySession>[]
              : [latest, ...comparableBefore(latest, all, zones)];
          final theme = Theme.of(context);
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              GestureDetector(
                onTap: latest == null
                    ? null
                    : () => context.push('/recovery/${latest.id}'),
                child: RecoveryHero(
                  session: latest,
                  zone: zone,
                  usual: latest == null
                      ? null
                      : usualDrop(comparableBefore(latest, all, zones)),
                ),
              ),
              if (inZone.length >= _trendMin) ...[
                const SizedBox(height: AppSpacing.md),
                SectionCard(
                  title: zone > 0 ? 'Zone $zone trend' : 'Trend',
                  child: SizedBox(
                    height: 72,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _TrendPainter(
                        drops: [
                          for (final s in inZone.reversed.take(20))
                            dropAt(s, s.hr60),
                        ],
                        usual: usualDrop(inZone)!,
                        accent: AppPalette.of(context).data,
                        muted: theme.colorScheme.onSurfaceVariant,
                        line: theme.colorScheme.outline,
                      ),
                    ),
                  ),
                ),
              ],
              if (checks.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                _ListHeader(title: 'Checks', count: checks.length),
                const SizedBox(height: AppSpacing.sm),
                _Group(
                  children: [
                    for (final s in checks)
                      _Row(session: s, zone: startZoneOf(s, zones)),
                  ],
                ),
              ],
              if (earlier.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                _EarlierGroup(sessions: earlier, zones: zones),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Training guide, not medical advice',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// "Checks" on the left, column labels on the right, once.
class _ListHeader extends StatelessWidget {
  const _ListHeader({required this.title, required this.count});
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(right: 36),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
          SizedBox(
            width: 48,
            child: Text('1 MIN', style: label, textAlign: TextAlign.end),
          ),
          SizedBox(
            width: 48,
            child: Text('2 MIN', style: label, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}

/// One card holding rows split by hairlines.
class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final line = Theme.of(context).colorScheme.outline;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: AppSpacing.md, color: line),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One line: date, zone, 1-min and 2-min drops.
class _Row extends StatelessWidget {
  const _Row({required this.session, required this.zone, this.dim = false});
  final RecoverySession session;
  final int zone;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final s = session;
    final counted = isCounted(s);
    final icon = switch (s.mode) {
      RecoveryMode.passive => Icons.accessibility_new_rounded,
      RecoveryMode.active => Icons.directions_walk_rounded,
      RecoveryMode.afterRun =>
        s.walked == true ? Icons.directions_walk_rounded : null,
    };
    final value = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w800,
      fontFeatures: _tabular,
      color: dim ? muted : null,
    );
    return InkWell(
      onTap: () => context.push('/recovery/${s.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          14,
          AppSpacing.sm,
          14,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              child: Text(
                Fmt.shortDate(s.startedAt).replaceFirst(RegExp(r'^\w+ '), ''),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: dim ? muted : null,
                ),
              ),
            ),
            ZonePill(zone),
            if (icon != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Icon(icon, size: 18, color: muted),
            ],
            const Spacer(),
            if (counted) ...[
              SizedBox(
                width: 48,
                child: Text(
                  '${dropAt(s, s.hr60)}',
                  style: value,
                  textAlign: TextAlign.end,
                ),
              ),
              SizedBox(
                width: 48,
                child: Text(
                  '${dropAt(s, s.hr120)}',
                  style: value?.copyWith(
                    color: muted,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.end,
                ),
              ),
            ] else
              Text(
                'not counted',
                style: theme.textTheme.labelMedium?.copyWith(color: muted),
              ),
            const SizedBox(width: AppSpacing.sm),
            Icon(Icons.chevron_right_rounded, color: muted, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Tests from the old mid-run button: one folded row.
class _EarlierGroup extends StatefulWidget {
  const _EarlierGroup({required this.sessions, required this.zones});
  final List<RecoverySession> sessions;
  final HrZones? zones;

  @override
  State<_EarlierGroup> createState() => _EarlierGroupState();
}

class _EarlierGroupState extends State<_EarlierGroup> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return _Group(
      children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              14,
              AppSpacing.sm,
              14,
            ),
            child: Row(
              children: [
                Text('Earlier tests', style: theme.textTheme.bodyLarge),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${widget.sessions.length}',
                  style: theme.textTheme.bodyLarge?.copyWith(color: muted),
                ),
                const Spacer(),
                Icon(
                  _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: muted,
                ),
              ],
            ),
          ),
        ),
        if (_open)
          for (final s in widget.sessions)
            _Row(session: s, zone: startZoneOf(s, widget.zones), dim: true),
      ],
    );
  }
}

/// 1-minute drops as dots over time, a dashed line at the usual, the
/// latest dot in the accent colour.
class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.drops,
    required this.usual,
    required this.accent,
    required this.muted,
    required this.line,
  });

  /// Oldest first.
  final List<int> drops;
  final int usual;
  final Color accent;
  final Color muted;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 8.0;
    final values = [...drops, usual];
    final lo = values.reduce((a, b) => a < b ? a : b) - 2;
    final hi = values.reduce((a, b) => a > b ? a : b) + 2;
    double y(num v) =>
        pad + (1 - (v - lo) / (hi - lo)) * (size.height - pad * 2);
    double x(int i) => drops.length == 1
        ? size.width / 2
        : pad + i * (size.width - pad * 2) / (drops.length - 1);
    final dash = Paint()
      ..color = line
      ..strokeWidth = 1.5;
    for (var d = 0.0; d < size.width; d += 8) {
      canvas.drawLine(Offset(d, y(usual)), Offset(d + 4, y(usual)), dash);
    }
    final path = Path();
    for (var i = 0; i < drops.length; i++) {
      final p = Offset(x(i), y(drops[i]));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = muted.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    for (var i = 0; i < drops.length; i++) {
      final last = i == drops.length - 1;
      canvas.drawCircle(
        Offset(x(i), y(drops[i])),
        last ? 6 : 4,
        Paint()..color = last ? accent : muted,
      );
    }
  }

  @override
  bool shouldRepaint(_TrendPainter o) => o.drops != drops || o.usual != usual;
}
