import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/design_system/app_logo.dart';
import '../../core/design_system/tokens.dart';

/// Shows the welcome screen once, on a fresh install. Anyone who already has
/// a run or a saved tracker (an update, not a new install) skips it.
class WelcomeGate extends ConsumerWidget {
  const WelcomeGate({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seen = ref.watch(welcomeSeenProvider);
    final runs = ref.watch(recentRunsProvider);
    final sensor = ref.watch(savedSensorProvider);
    if (!seen.hasValue || !runs.hasValue || !sensor.hasValue) {
      // A moment while settings load: plain background, like the launch
      // screen, so nothing flashes.
      return ColoredBox(color: Theme.of(context).scaffoldBackgroundColor);
    }
    final existingUser = runs.value!.isNotEmpty || sensor.value != null;
    if (seen.value! || existingUser) return child;
    return const WelcomeScreen();
  }
}

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  /// Fades and lifts a piece in, starting at [from] (0..1 of the intro).
  Widget _reveal(double from, Widget child) {
    final a = CurvedAnimation(
      parent: _intro,
      curve: Interval(from, (from + 0.45).clamp(0, 1), curve: Curves.easeOut),
    );
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.15),
          end: Offset.zero,
        ).animate(a),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Icon(icon, size: 22, color: theme.colorScheme.onSurface),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              _reveal(0, const AppLogo(size: 88)),
              const SizedBox(height: AppSpacing.lg),
              _reveal(
                0.1,
                Text(
                  'Zone Coach',
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _reveal(
                0.18,
                Text(
                  'Your heart-rate coach, in your earbuds.',
                  style: theme.textTheme.titleMedium?.copyWith(color: muted),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              _reveal(
                0.3,
                point(
                  Icons.headphones_rounded,
                  'Voice cues keep you in the right zone',
                ),
              ),
              _reveal(
                0.38,
                point(Icons.watch_rounded, 'Works with the tracker you wear'),
              ),
              _reveal(
                0.46,
                point(
                  Icons.lock_outline_rounded,
                  'No account. Data stays on your phone',
                ),
              ),
              const Spacer(flex: 2),
              _reveal(
                0.55,
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () =>
                        ref.read(settingsRepositoryProvider).setWelcomeSeen(),
                    child: const Text('Get started'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
