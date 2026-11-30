import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

/// Seven-day bar chart (Mon → Sun). Today's bar is highlighted; days with no
/// run show a short stub so the week's shape is always visible.
class WeekBars extends StatelessWidget {
  const WeekBars({required this.values, required this.todayIndex, super.key});

  final List<double> values;
  final int todayIndex;

  static const _days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxV = values.fold<double>(0, math.max);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      label: 'Distance per day this week',
      child: SizedBox(
        height: 112,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (values[i] > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          (values[i] / 1000).toStringAsFixed(1),
                          style: theme.textTheme.labelMedium?.copyWith(
                            letterSpacing: 0,
                            color: i == todayIndex
                                ? theme.colorScheme.onSurface
                                : muted,
                          ),
                        ),
                      ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: 0,
                        end: maxV == 0 ? 0 : values[i] / maxV,
                      ),
                      duration: Duration(milliseconds: 500 + i * 60),
                      curve: Curves.easeOutCubic,
                      builder: (_, f, _) => Container(
                        height: math.max(6, 64 * f),
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: values[i] > 0
                              ? (i == todayIndex
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.primary.withValues(
                                        alpha: 0.45,
                                      ))
                              : theme.colorScheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      _days[i],
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: i == todayIndex
                            ? theme.colorScheme.onSurface
                            : muted,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A heart that beats at the measured heart rate — a small touch that makes
/// the live number feel alive. Stops when the reading is stale.
class PulsingHeart extends StatefulWidget {
  const PulsingHeart({required this.bpm, this.size = 32, super.key});

  final int? bpm;
  final double size;

  @override
  State<PulsingHeart> createState() => _PulsingHeartState();
}

class _PulsingHeartState extends State<PulsingHeart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PulsingHeart old) {
    super.didUpdateWidget(old);
    if (old.bpm != widget.bpm) _sync();
  }

  void _sync() {
    final bpm = widget.bpm;
    if (bpm == null || bpm <= 0) {
      _c.stop();
      _c.value = 0;
      return;
    }
    _c.duration = Duration(milliseconds: (60000 / bpm).round());
    if (!_c.isAnimating) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        // Quick "lub-dub" in the first third of each beat.
        final t = _c.value;
        final s = t < 0.15
            ? 1 + 0.18 * math.sin(t / 0.15 * math.pi)
            : t < 0.3
            ? 1 + 0.08 * math.sin((t - 0.15) / 0.15 * math.pi)
            : 1.0;
        return Transform.scale(scale: s, child: child);
      },
      child: Icon(
        Icons.favorite_rounded,
        color: widget.bpm == null
            ? Theme.of(context).colorScheme.onSurfaceVariant
            : AppColors.danger,
        size: widget.size,
      ),
    );
  }
}

/// Press-and-hold to confirm — prevents ending a run by an accidental tap in
/// a pocket. Fills up over [holdDuration], with haptic feedback.
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    required this.label,
    required this.icon,
    required this.onConfirmed,
    this.color = AppColors.danger,
    this.holdDuration = const Duration(milliseconds: 1200),
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onConfirmed;
  final Color color;
  final Duration holdDuration;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.holdDuration)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) {
            HapticFeedback.heavyImpact();
            widget.onConfirmed();
            _c.value = 0;
          }
        });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '${widget.label}. Press and hold.',
      onTap: widget.onConfirmed,
      child: GestureDetector(
        onTapDown: (_) {
          HapticFeedback.selectionClick();
          _c.forward();
        },
        onTapUp: (_) => _c.reverse(),
        onTapCancel: () => _c.reverse(),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.button),
            child: Container(
              height: 60,
              color: widget.color.withValues(alpha: 0.18),
              child: Stack(
                children: [
                  FractionallySizedBox(
                    widthFactor: _c.value,
                    child: Container(color: widget.color),
                  ),
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(widget.icon, color: _fg(theme)),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          _c.value > 0 ? 'Keep holding…' : widget.label,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: _fg(theme),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _fg(ThemeData theme) => _c.value > 0.5 ? Colors.white : widget.color;
}

/// The big round Start button, with a slow "breathing" halo inviting a tap.
class StartButton extends StatefulWidget {
  const StartButton({required this.onPressed, this.busy = false, super.key});

  final VoidCallback? onPressed;
  final bool busy;

  @override
  State<StartButton> createState() => _StartButtonState();
}

class _StartButtonState extends State<StartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A few gentle breaths, then rest (saves battery). None if the user
    // asked the OS to reduce motion.
    if (!MediaQuery.of(context).disableAnimations && !_c.isAnimating) {
      _c.repeat(reverse: true, count: 6);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const size = 168.0;
    return Semantics(
      button: true,
      label: 'Start run',
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = Curves.easeInOut.transform(_c.value);
          return Container(
            width: size + 40,
            height: size + 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.volt.withValues(alpha: 0.06 + 0.10 * t),
            ),
            child: child,
          );
        },
        child: Material(
          color: AppColors.volt,
          shape: const CircleBorder(),
          elevation: 0,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.busy ? null : widget.onPressed,
            child: SizedBox(
              width: size,
              height: size,
              child: Center(
                child: widget.busy
                    ? const CircularProgressIndicator(color: AppColors.onVolt)
                    : Text(
                        'START',
                        style: theme.textTheme.displaySmall?.copyWith(
                          color: AppColors.onVolt,
                          letterSpacing: 2,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded square with a tinted icon — gives lists a friendly rhythm.
class IconTile extends StatelessWidget {
  const IconTile({required this.icon, this.color, super.key});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: c),
    );
  }
}
