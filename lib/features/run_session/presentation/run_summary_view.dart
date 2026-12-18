import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/utils/activity.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/machine_icon.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../data/run_recorder.dart';
import '../domain/run_analysis.dart';
import '../../zone_coach/domain/hr_zones.dart';
import '../../ghostlap/domain/route_geometry.dart';
import '../../ghostlap/presentation/route_shape.dart';
import '../../recovery/presentation/recovery_check_card.dart';
import '../../history/presentation/run_list_tile.dart'
    show runDetailShapeProvider;

/// Details of one saved run. Used after finishing a run and from History.
class RunSummaryView extends ConsumerWidget {
  const RunSummaryView({
    required this.runId,
    required this.onDone,
    required this.onDeleted,
    this.justFinished = false,
    super.key,
  });

  /// True right after finishing a run (shows "Run complete" and Done).
  final bool justFinished;
  final String runId;
  final VoidCallback onDone;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(runDetailsProvider(runId));
    return details.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(message: '$e'),
      data: (d) => d == null
          ? EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Run not found',
              message: 'It may have been deleted.',
              // Always a way out: this can fill the Run tab.
              action: FilledButton(
                onPressed: onDone,
                child: const Text('Done'),
              ),
            )
          : _Body(
              details: d,
              justFinished: justFinished,
              shape: d.run.indoor
                  ? null
                  : ref.watch(runDetailShapeProvider(runId)).value,
              zones: ref.watch(zoneSettingsProvider).value?.zones,
              onDone: onDone,
              onDelete: () => _delete(context, ref),
            ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final run = ref.read(runDetailsProvider(runId)).value?.run;
    final what = run == null || run.isRunning ? 'run' : 'workout';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete this $what?'),
        content: Text(
          run != null && run.indoor
              ? 'The $what and its heart-rate data are permanently deleted.'
              : 'The run, its route and heart-rate data are permanently '
                    'deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(runRecorderProvider).delete(runId);
    ref.invalidate(runDetailsProvider(runId));
    onDeleted();
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.details,
    required this.onDone,
    required this.onDelete,
    this.zones,
    this.justFinished = false,
    this.shape,
  });

  final bool justFinished;
  final List<LatLon>? shape;

  final RunDetails details;
  final HrZones? zones;
  final VoidCallback onDone;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final run = details.run;
    final q = details.hrQuality;
    final pace = Fmt.paceFrom(
      metres: run.distanceM,
      movingMs: run.movingTimeMs,
    );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Row(
          children: [
            Text(
              Fmt.shortDate(run.startedAt).toUpperCase(),
              style: theme.textTheme.labelMedium?.copyWith(color: muted),
            ),
            if (run.indoor) MachineChip(run: run),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          justFinished
              ? (run.isRunning ? 'Run complete' : 'Workout complete')
              : Fmt.runTitle(run.startedAt, noun: run.noun),
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        if (run.indoor)
          IndoorDistance(
            run: run,
            // A treadmill's distance is the run; elsewhere it's optional.
            askNow: justFinished && run.isRunning,
          )
        else
          Semantics(
            label: '${Fmt.km(run.distanceM)} kilometres',
            excludeSemantics: true,
            child: CountUp(
              to: run.distanceM,
              enabled: justFinished,
              builder: (v) => Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: Fmt.km(v),
                      style: theme.textTheme.displayLarge?.copyWith(
                        fontSize: 88,
                      ),
                    ),
                    TextSpan(
                      text: ' km',
                      style: theme.textTheme.titleLarge?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (shape != null && shape!.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: RouteShape(path: shape!, strokeWidth: 4),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Builder(
          builder: (context) {
            final stats = [
              CountUp(
                to: run.movingTimeMs.toDouble(),
                enabled: justFinished,
                builder: (v) =>
                    _StatCard(label: 'Time', value: Fmt.duration(v.round())),
              ),
              if (run.isRunning)
                _StatCard(
                  label: 'Avg pace',
                  value: Fmt.pace(pace),
                  unit: '/km',
                ),
              if (run.avgHr != null)
                _StatCard(label: 'Avg HR', value: '${run.avgHr}', unit: 'bpm'),
              if (run.maxHr != null)
                _StatCard(label: 'Max HR', value: '${run.maxHr}', unit: 'bpm'),
            ];
            // Three stats (a workout has no pace) sit in one row rather than
            // leaving a gap beside the last one.
            final three = stats.length == 3;
            return GridView.count(
              crossAxisCount: three ? 3 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
              childAspectRatio: three ? 1.3 : 2.1,
              children: stats,
            );
          },
        ),
        if (run.hrSource == HrSourceKind.simulated) ...[
          const SizedBox(height: AppSpacing.sm),
          const StatusBadge(
            label: 'HEART RATE WAS SIMULATED',
            color: AppColors.warning,
          ),
        ],
        if (details.splits.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: 'Splits',
            child: _SplitBars(splits: details.splits),
          ),
        ],
        if (zones != null && details.hrSamples.length > 1) ...[
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: 'Time in zones',
            child: _ZoneTimes(times: timeInZones(details.hrSamples, zones!)),
          ),
        ],
        // The recovery check after this run, once it's done.
        RunRecoverySection(runId: details.run.id),
        const SizedBox(height: AppSpacing.md),
        // Signal-quality detail is for developers only (debug builds).
        if (kDebugMode) ...[
          Card(
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              leading: Icon(Icons.sensors_rounded, color: muted),
              title: Text('Sensor details', style: theme.textTheme.bodyLarge),
              childrenPadding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DefaultTextStyle.merge(
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!run.indoor)
                        Text(
                          'GPS: ${details.gpsPointCount} points, '
                          '${details.gpsRejectedCount} filtered out',
                        ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        q.sampleCount == 0
                            ? 'Heart rate: no readings'
                            : 'Heart rate: every ${_secs(q.medianInterval)} · '
                                  'longest gap ${_secs(q.longestGap)}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        if (justFinished) ...[
          FilledButton(onPressed: onDone, child: const Text('Done')),
          const SizedBox(height: AppSpacing.sm),
        ],
        TextButton(
          onPressed: onDelete,
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          child: Text(run.isRunning ? 'Delete run' : 'Delete workout'),
        ),
      ],
    );
  }

  static String _secs(Duration? d) =>
      d == null ? '—' : '${(d.inMilliseconds / 1000).toStringAsFixed(1)} s';
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, this.unit});
  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FittedBox(
          child: StatTile(label: label, value: value, unit: unit),
        ),
      ),
    ),
  );
}

/// Each kilometre as a bar: longer = faster. The fastest is highlighted.
class _SplitBars extends StatelessWidget {
  const _SplitBars({required this.splits});
  final List<StoredSplit> splits;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Compare by pace so the shorter final split is judged fairly.
    final paces = splits.map((s) => s.secPerKm).toList();
    final fastest = paces.reduce((a, b) => a < b ? a : b);
    final slowest = paces.reduce((a, b) => a > b ? a : b);
    // Only one FASTEST badge, and none if every split had the same pace.
    final bestIndex = slowest - fastest < 0.5 ? -1 : paces.indexOf(fastest);
    return Column(
      children: [
        for (final (i, s) in splits.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Text(
                    s.isPartial
                        ? (s.distanceM / 1000).toStringAsFixed(2)
                        : 'km ${s.index}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, c) {
                      final ms = s.duration.inMilliseconds;
                      final pace = s.secPerKm;
                      // Fastest = full width, slowest = 45 %.
                      final f = slowest == fastest
                          ? 1.0
                          : 1 - 0.55 * (pace - fastest) / (slowest - fastest);
                      final isBest = i == bestIndex;
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: c.maxWidth * f,
                          height: 28,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          alignment: Alignment.centerLeft,
                          decoration: BoxDecoration(
                            color: isBest
                                ? AppColors.volt
                                : theme.colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            (s.isPartial
                                    ? '${Fmt.duration(ms)} · ${Fmt.pace(pace)}/km'
                                    : Fmt.duration(ms)) +
                                (isBest ? '  FASTEST' : ''),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: isBest ? AppColors.onVolt : null,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Horizontal bars of minutes spent in each zone, longest = full width.
class _ZoneTimes extends StatelessWidget {
  const _ZoneTimes({required this.times});
  final List<Duration> times;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final longest = times
        .skip(1)
        .fold<int>(0, (m, d) => d.inSeconds > m ? d.inSeconds : m);
    final total = times.fold<int>(0, (s, d) => s + d.inSeconds);
    return Column(
      children: [
        for (var z = 5; z >= 1; z--)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Text('Z$z', style: theme.textTheme.labelLarge),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, c) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: longest == 0
                            ? 0
                            : c.maxWidth * times[z].inSeconds / longest,
                        height: 20,
                        decoration: BoxDecoration(
                          color: AppPalette.of(context).zone(z),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: Text(
                    '${Fmt.duration(times[z].inMilliseconds)}'
                    '${total == 0 ? '' : ' · ${(100 * times[z].inSeconds / total).round()}%'}',
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// An indoor session's distance: typed in from the machine's display. Shown
/// as the big number once set (tap to correct), or as a prompt until then.
/// With [askNow] (a treadmill run just finished), asks straight away.
class IndoorDistance extends ConsumerStatefulWidget {
  const IndoorDistance({required this.run, this.askNow = false, super.key});

  final Run run;
  final bool askNow;

  @override
  ConsumerState<IndoorDistance> createState() => _IndoorDistanceState();
}

class _IndoorDistanceState extends ConsumerState<IndoorDistance> {
  IndoorMachine get _machine =>
      widget.run.indoorMachine ?? IndoorMachine.treadmill;

  @override
  void initState() {
    super.initState();
    if (widget.askNow && widget.run.distanceM == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _edit();
      });
    }
  }

  Future<void> _edit() async {
    final km = await showDialog<double>(
      context: context,
      builder: (_) => _DistanceDialog(
        machine: _machine,
        initialKm: widget.run.distanceM == 0
            ? null
            : widget.run.distanceM / 1000,
      ),
    );
    if (km == null || !mounted) return;
    await ref.read(runRecorderProvider).setDistance(widget.run.id, km * 1000);
    ref.invalidate(runDetailsProvider(widget.run.id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final m = widget.run.distanceM;
    if (m == 0) {
      return Card(
        child: ListTile(
          leading: Icon(Icons.straighten_rounded, color: muted),
          title: Text(
            _machine.isRunning ? 'Add treadmill distance' : 'Add distance',
          ),
          subtitle: Text(
            _machine.isRunning
                ? 'From the treadmill display'
                : 'Optional, from the ${_machine.label.toLowerCase()} display',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: _edit,
        ),
      );
    }
    return Semantics(
      button: true,
      label: '${Fmt.km(m)} kilometres. Edit distance',
      excludeSemantics: true,
      child: InkWell(
        onTap: _edit,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              Fmt.km(m),
              style: theme.textTheme.displayLarge?.copyWith(fontSize: 88),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                ' km',
                style: theme.textTheme.titleLarge?.copyWith(color: muted),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Icon(Icons.edit_rounded, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _DistanceDialog extends StatefulWidget {
  const _DistanceDialog({required this.machine, this.initialKm});
  final IndoorMachine machine;
  final double? initialKm;

  @override
  State<_DistanceDialog> createState() => _DistanceDialogState();
}

class _DistanceDialogState extends State<_DistanceDialog> {
  late final _text = TextEditingController(
    text: widget.initialKm?.toStringAsFixed(2) ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final km = double.tryParse(_text.text.trim().replaceAll(',', '.'));
    if (km == null || km < 0.1 || km > 100) {
      setState(() => _error = 'Enter a distance between 0.1 and 100 km');
      return;
    }
    Navigator.pop(context, km);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.machine.label} distance'),
      content: TextField(
        controller: _text,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
        ],
        decoration: InputDecoration(
          suffixText: 'km',
          hintText: 'e.g. 3.20',
          errorText: _error,
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Later'),
        ),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// The indoor machine, as a small chip in the summary header. Tap to correct
/// it (e.g. an elliptical session started with "Treadmill" still selected).
class MachineChip extends ConsumerWidget {
  const MachineChip({required this.run, super.key});

  final Run run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final machine = run.indoorMachine ?? IndoorMachine.treadmill;
    return Semantics(
      button: true,
      label: '${machine.label}. Change machine',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.chip),
        onTap: () => _change(context, ref, machine),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 2, 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '· ${machine.label}'.toUpperCase(),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              Icon(
                Icons.arrow_drop_down_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    IndoorMachine current,
  ) async {
    final picked = await showDialog<IndoorMachine>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Which machine?'),
        children: [
          for (final m in IndoorMachine.values)
            ListTile(
              leading: MachineIcon(m, size: 28),
              title: Text(m.label),
              trailing: m == current ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(context, m),
            ),
        ],
      ),
    );
    if (picked == null || picked == current) return;
    await ref.read(runRecorderProvider).setMachine(run.id, picked);
    ref.invalidate(runDetailsProvider(run.id));
  }
}

/// App bar title for a saved session: "Run" or "Workout".
class RunSummaryTitle extends ConsumerWidget {
  const RunSummaryTitle({required this.runId, super.key});
  final String runId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(runDetailsProvider(runId)).value?.run;
    return Text(run == null || run.isRunning ? 'Run' : 'Workout');
  }
}

/// A number counting up from zero once, as the summary appears.
class CountUp extends StatelessWidget {
  const CountUp({
    required this.to,
    required this.builder,
    this.enabled = true,
    super.key,
  });

  final double to;
  final Widget Function(double value) builder;

  /// Off: shows [to] straight away (an older run opened from History).
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled || MediaQuery.disableAnimationsOf(context)) return builder(to);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: to),
      duration: const Duration(milliseconds: 1100),
      // Waits for the summary to grow in, then counts.
      curve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
      builder: (context, v, _) => builder(v),
    );
  }
}
