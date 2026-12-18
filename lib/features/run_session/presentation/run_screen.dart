import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../application/run_session_controller.dart';
import 'live_run_view.dart';
import 'pre_run_view.dart';
import 'run_summary_view.dart';
import 'share/share_run_screen.dart';
import '../../../core/design_system/tokens.dart';
import '../../recovery/presentation/recovery_live_panel.dart';

/// The Run tab: shows set-up, the live run, or the summary depending on
/// where the run session is. Starting a run, the Start button grows into
/// the live screen.
class RunScreen extends ConsumerStatefulWidget {
  const RunScreen({super.key});

  @override
  ConsumerState<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends ConsumerState<RunScreen>
    with TickerProviderStateMixin {
  final _startKey = GlobalKey();
  final _finishKey = GlobalKey();

  /// Centres of the Start and Hold-to-finish buttons, in this screen's
  /// coordinates.
  Offset? _from;
  Offset? _finishFrom;
  RunPhase? _last;

  /// 0 → 1: the circle grows and fades into the run screen. 1 = done.
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
    value: 1,
  );

  /// The same, finishing: the summary grows out of "Hold to finish".
  late final AnimationController _finish = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
    value: 1,
  );

  @override
  void dispose() {
    _reveal.dispose();
    _finish.dispose();
    super.dispose();
  }

  /// Where [key]'s widget sits, after this frame is laid out.
  void _remember(GlobalKey key, void Function(Offset) save) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final button = key.currentContext?.findRenderObject();
      final me = context.findRenderObject();
      if (button is RenderBox && me is RenderBox && button.attached) {
        save(
          me.globalToLocal(
            button.localToGlobal(button.size.center(Offset.zero)),
          ),
        );
      }
    });
  }

  void _onPhase(RunPhase phase) {
    final last = _last;
    _last = phase;
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (phase == RunPhase.running &&
        (last == RunPhase.starting || last == RunPhase.idle) &&
        _from != null) {
      _reveal.forward(from: 0);
    }
    if (phase == RunPhase.finished &&
        (last == RunPhase.running || last == RunPhase.paused) &&
        _finishFrom != null) {
      _finish.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(runSessionProvider);
    return ValueListenableBuilder<LiveRunState>(
      valueListenable: controller.state,
      builder: (context, s, _) {
        _onPhase(s.phase);
        return switch (s.phase) {
          RunPhase.idle || RunPhase.starting => _preRun(s),
          RunPhase.running || RunPhase.paused => _live(controller),
          RunPhase.finished => _GrowFrom(
            animation: _finish,
            from: _finishFrom,
            startRadius: 32,
            // The finish button's dark red, fading to the page.
            color: Color.alphaBlend(
              AppColors.danger.withValues(alpha: 0.22),
              Theme.of(context).scaffoldBackgroundColor,
            ),
            child: _summary(context, s, controller),
          ),
        };
      },
    );
  }

  Widget _live(RunSessionController controller) {
    _remember(_finishKey, (o) => _finishFrom = o);
    return _GrowFrom(
      animation: _reveal,
      from: _from,
      child: Scaffold(
        body: LiveRunView(controller: controller, finishKey: _finishKey),
      ),
    );
  }

  Widget _preRun(LiveRunState s) {
    _remember(_startKey, (o) => _from = o);
    return Scaffold(
      appBar: AppBar(title: const Text('Run')),
      body: PreRunView(
        starting: s.phase == RunPhase.starting,
        startKey: _startKey,
      ),
    );
  }

  Widget _summary(
    BuildContext context,
    LiveRunState s,
    RunSessionController controller,
  ) => Scaffold(
    appBar: AppBar(
      title: const Text('Run saved'),
      actions: [ShareRunButton(runId: s.runId!)],
    ),
    body: Column(
      children: [
        // The recovery check right after finishing.
        if (s.recovery != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: RecoveryLivePanel(
              recovery: s.recovery!,
              onCancel: () => _skipCheck(context, controller),
            ),
          ),
        Expanded(
          child: RunSummaryView(
            runId: s.runId!,
            justFinished: true,
            // Done mid-check asks first: a tired runner taps it without
            // thinking.
            onDone: () async {
              if (controller.state.value.recovery == null ||
                  await _skipCheck(context, controller)) {
                controller.reset();
              }
            },
            onDeleted: controller.reset,
          ),
        ),
      ],
    ),
  );
}

/// The Start button's circle growing to fill the screen while its colour
/// turns from volt to the page colour, then the run screen fading in.
class _GrowFrom extends StatelessWidget {
  const _GrowFrom({
    required this.animation,
    required this.from,
    required this.child,
    this.startRadius = 84,
    this.color = AppColors.volt,
  });

  final Animation<double> animation;
  final Offset? from;
  final Widget child;

  /// Size of the button it grows out of (the Start button by default).
  final double startRadius;

  /// The button's colour, which fades to the page colour as it grows.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final page = Theme.of(context).scaffoldBackgroundColor;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        // Same widget tree before, during and after, so the page isn't
        // rebuilt from scratch when the animation ends.
        final t = from == null ? 1.0 : animation.value;
        final grow = Curves.easeInOutCubic.transform((t / 0.7).clamp(0, 1));
        final tint = Curves.easeInOut.transform(
          ((t - 0.1) / 0.6).clamp(0.0, 1.0),
        );
        final show = Curves.easeOut.transform(((t - 0.55) / 0.45).clamp(0, 1));
        return LayoutBuilder(
          builder: (context, c) {
            final o = from ?? Offset.zero;
            // Far enough to cover the furthest corner.
            final far = [
              o,
              Offset(c.maxWidth - o.dx, o.dy),
              Offset(o.dx, c.maxHeight - o.dy),
              Offset(c.maxWidth - o.dx, c.maxHeight - o.dy),
            ].map((v) => v.distance).reduce((a, b) => a > b ? a : b);
            return Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: page)),
                Positioned.fill(
                  child: Opacity(
                    opacity: show,
                    child: Transform.scale(
                      scale: 0.96 + 0.04 * show,
                      child: child,
                    ),
                  ),
                ),
                if (show < 1)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: 1 - show,
                        child: CustomPaint(
                          painter: _CirclePainter(
                            center: o,
                            radius: startRadius + (far - startRadius) * grow,
                            color: Color.lerp(color, page, tint)!,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _CirclePainter extends CustomPainter {
  _CirclePainter({
    required this.center,
    required this.radius,
    required this.color,
  });
  final Offset center;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawCircle(center, radius, Paint()..color = color);

  @override
  bool shouldRepaint(_CirclePainter o) =>
      o.radius != radius || o.color != color || o.center != center;
}

/// Asks before stopping the recovery check. True if it was stopped.
Future<bool> _skipCheck(
  BuildContext context,
  RunSessionController controller,
) async {
  final skip = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Skip the recovery check?'),
      content: const Text(
        "It takes two minutes of standing still. If you skip it, it isn't "
        'saved.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Skip'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Keep checking'),
        ),
      ],
    ),
  );
  if (skip != true) return false;
  controller.cancelRecovery();
  return true;
}
