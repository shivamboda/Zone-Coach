import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/design_system/components.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/utils/formatters.dart';

/// Shown when a run was interrupted (crash, app killed, phone died) so the
/// user decides what happens to it. Nothing is saved or deleted silently.
class UnfinishedRunBanner extends ConsumerWidget {
  const UnfinishedRunBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(unfinishedRunProvider).value;
    if (run == null) return const SizedBox.shrink();
    final recorder = ref.read(runRecorderProvider);

    Future<void> act(Future<void> Function() f) async {
      await f();
      ref.invalidate(unfinishedRunProvider);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: SectionCard(
        title: 'Unfinished run',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'A run from ${Fmt.shortDate(run.startedAt)} was interrupted '
              'after ${Fmt.km(run.distanceM)} km. Everything up to the last '
              'save is kept.',
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => act(() => recorder.delete(run.id)),
                    child: const Text('Discard'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: FilledButton(
                    onPressed: () => act(() => recorder.recoverUnfinished(run)),
                    child: const Text('Save run'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
