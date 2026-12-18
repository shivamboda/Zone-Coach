import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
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

/// One recovery result: the 1-minute drop first, compared with the runner's
/// usual from the same starting zone.
class RecoveryCheckCard extends StatelessWidget {
  const RecoveryCheckCard({
    required this.session,
    required this.zone,
    required this.usual,
    this.title,
    super.key,
  });

  final RecoverySession session;
  final int zone;
  final int? usual;

  /// Small caps line on top, e.g. "LATEST CHECK · THU 17 DEC".
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final palette = AppPalette.of(context);
    final s = session;
    final zoneText =
        (zone > 0 ? ' · from zone $zone' : '') +
        (s.walked == true ? ' · walked' : '');
    final label = Text(
      (title ?? 'RECOVERY CHECK') + zoneText.toUpperCase(),
      style: theme.textTheme.labelMedium?.copyWith(color: muted),
    );
    if (!isCounted(s)) {
      return SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label,
            const SizedBox(height: AppSpacing.sm),
            Text('Not counted', style: theme.textTheme.titleLarge),
            Text(
              s.hr60 != null && s.hr60! > s.startHr
                  ? 'Heart rate went up instead of down, so this check '
                        "isn't compared with others."
                  : "Heart rate readings dropped out, so this check isn't "
                        'compared with others.',
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ],
        ),
      );
    }
    final d60 = dropAt(s, s.hr60);
    final d120 = dropAt(s, s.hr120);
    final (verdict, better) = _verdict(d60);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          const SizedBox(height: AppSpacing.sm),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: formatDrop(d60),
                  style: theme.textTheme.displayMedium,
                ),
                TextSpan(
                  text: ' bpm',
                  style: theme.textTheme.titleMedium?.copyWith(color: muted),
                ),
                TextSpan(
                  text: '   ${dropPercent(s.startHr, d60)}%',
                  style: theme.textTheme.titleMedium?.copyWith(color: muted),
                ),
              ],
            ),
          ),
          Text(
            'in the first minute, from ${s.startHr} bpm',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            verdict,
            style: theme.textTheme.titleSmall?.copyWith(
              color: better == true ? palette.data : null,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${formatDrop(d120)} bpm after 2 minutes · '
            '${dropPercent(s.startHr, d120)}%',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }

  (String, bool?) _verdict(int d60) {
    final u = usual;
    if (u == null) {
      return (
        zone > 0
            ? 'First check from zone $zone. Later ones are compared with it.'
            : 'First check. Later ones are compared with it.',
        null,
      );
    }
    final diff = d60 - u;
    if (diff.abs() <= usualBand) {
      return ('About the same as your usual (${formatDrop(u)})', null);
    }
    return diff > 0
        ? ('▲ $diff more than your usual (${formatDrop(u)})', true)
        : (
            '▼ ${-diff} less than your usual (${formatDrop(u)}). Heat, '
                'tiredness or a short cool-down can do this.',
            false,
          );
  }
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
          RecoveryCheckCard(
            session: s,
            zone: startZoneOf(s, zones),
            usual: usualDrop(comparableBefore(s, all, zones)),
            title: s.mode == RecoveryMode.afterRun
                ? 'RECOVERY CHECK'
                : 'RECOVERY TEST · ${Fmt.shortDate(s.startedAt).toUpperCase()}',
          ),
        ],
      ],
    );
  }
}
