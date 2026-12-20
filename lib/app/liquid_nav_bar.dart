import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../core/design_system/tokens.dart';

/// One tab of [LiquidNavBar].
class NavItem {
  const NavItem(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// What the Run tab shows while a run is recording.
class LiveBeat {
  const LiveBeat({this.bpm, this.paused = false});

  /// Heart rate for the pulse speed; null pulses at a calm default.
  final int? bpm;
  final bool paused;
}

/// Bottom navigation: the active icon rides in a bubble that sits in a
/// notch in the bar. Changing tab springs the bubble and notch across
/// together; the icons it passes fade under it. While a run records, the
/// Run tab pulses at the runner's heart rate.
class LiquidNavBar extends StatefulWidget {
  const LiquidNavBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.liveIndex,
    this.live,
    this.immersed = false,
    super.key,
  });

  final List<NavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// The tab that pulses while [live] is set (the Run tab).
  final int? liveIndex;
  final LiveBeat? live;

  /// The bubble drops into the bar like a drop into a puddle and stays
  /// under until this is false again (during a run, it's a distraction).
  final bool immersed;

  /// Bar height, without the bubble that rises above it.
  static const barHeight = 64.0;

  /// How far the bubble rises above the bar.
  static const rise = 34.0;

  static const _bubble = 52.0;

  /// Space a pinned button leaves above the bar to clear the bubble.
  static const bubbleClearance = 40.0;

  /// Gap in the page colour around the bubble, so it never merges with
  /// something of the same colour scrolled under it.
  static const _gap = 6.0;

  @override
  State<LiquidNavBar> createState() => _LiquidNavBarState();
}

class _LiquidNavBarState extends State<LiquidNavBar>
    with TickerProviderStateMixin {
  /// Fractional tab position of the bubble (unbounded: the spring
  /// overshoots a little).
  late final AnimationController _pos = AnimationController.unbounded(
    vsync: this,
    value: widget.selectedIndex.toDouble(),
  );

  /// 0 → 1 over each move: squash, hop, notch stretch.
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );

  /// 0: bubble up. 1: dropped into the bar.
  late final AnimationController _sink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
    value: widget.immersed ? 1 : 0,
  );

  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 420,
    damping: 25,
  );

  @override
  void didUpdateWidget(LiquidNavBar old) {
    super.didUpdateWidget(old);
    if (old.immersed != widget.immersed) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _sink.value = widget.immersed ? 1 : 0;
      } else if (widget.immersed) {
        _sink.forward();
      } else {
        _sink.reverse();
      }
    }
    if (old.selectedIndex == widget.selectedIndex) return;
    final target = widget.selectedIndex.toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pos.value = target;
      return;
    }
    _pos.animateWith(
      SpringSimulation(_spring, _pos.value, target, _pos.velocity),
    );
    _hop.forward(from: 0);
  }

  @override
  void dispose() {
    _pos.dispose();
    _hop.dispose();
    _sink.dispose();
    super.dispose();
  }

  void _tap(int i) {
    if (i == widget.liveIndex) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    widget.onSelected(i);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inset = MediaQuery.paddingOf(context).bottom;
    final bar = theme.cardTheme.color ?? theme.colorScheme.surface;
    final accent = AppPalette.of(context).data;
    final onAccent = theme.colorScheme.surface;
    final muted = theme.colorScheme.onSurfaceVariant;
    final isDark = theme.brightness == Brightness.dark;
    final n = widget.items.length;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Main navigation',
      child: SizedBox(
        height: LiquidNavBar.barHeight + LiquidNavBar.rise + inset,
        child: LayoutBuilder(
          builder: (context, c) {
            final slot = c.maxWidth / n;
            return AnimatedBuilder(
              animation: Listenable.merge([_pos, _hop, _sink]),
              builder: (context, _) {
                final pos = _pos.value;
                final hop = _hop.value;
                // Squash, stretch, settle.
                final scale = hop < 0.15
                    ? 1 - 0.1 * (hop / 0.15)
                    : hop < 0.6
                    ? 0.9 + 0.18 * Curves.easeOut.transform((hop - 0.15) / 0.45)
                    : 1.08 - 0.08 * Curves.easeOut.transform((hop - 0.6) / 0.4);
                final dip = 5 * math.sin(math.pi * hop);
                final cx = slot * (pos + 0.5);
                // The drop: falls into the notch and splats (0–0.45),
                // vanishes into the surface (0.4–0.55), the notch fills
                // in, and ripples run out along the bar. Reversed, it
                // all plays backwards: ripples gather, the drop rises.
                final sink = _sink.value;
                final fall = Curves.easeIn.transform(
                  (sink / 0.4).clamp(0.0, 1.0),
                );
                // Gone at the surface, as the first ripple starts.
                final gone = ((sink - 0.3) / 0.12).clamp(0.0, 1.0);
                final fill = Curves.easeInOut.transform(
                  ((sink - 0.3) / 0.4).clamp(0.0, 1.0),
                );
                double ripple(double from) =>
                    ((sink - from) / (1 - from)).clamp(0.0, 1.0);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _BarPainter(
                          cx: cx,
                          top: LiquidNavBar.rise,
                          // The notch thins mid-move, like liquid.
                          depth:
                              27 *
                              (1 - 0.3 * math.sin(math.pi * hop)) *
                              (1 - fill),
                          ripples: [ripple(0.38), ripple(0.52)],
                          marker: ((sink - 0.6) / 0.4).clamp(0.0, 1.0),
                          rippleColor: accent,
                          fill: bar,
                          hairline: (isDark ? Colors.white : AppColors.ink)
                              .withValues(alpha: isDark ? 0.07 : 0.08),
                          shadow: Colors.black.withValues(
                            alpha: isDark ? 0.5 : 0.12,
                          ),
                        ),
                      ),
                    ),
                    // The part of the bubble above the bar is its tab's too.
                    // Below the tabs, so it never takes a neighbour's tap.
                    if (sink == 0)
                      Positioned(
                        left: cx - LiquidNavBar._bubble / 2 - LiquidNavBar._gap,
                        top:
                            LiquidNavBar.rise -
                            LiquidNavBar._bubble / 2 -
                            6 -
                            LiquidNavBar._gap,
                        child: GestureDetector(
                          excludeFromSemantics: true,
                          onTap: () => _tap(widget.selectedIndex),
                          child: const DecoratedBox(
                            decoration: BoxDecoration(shape: BoxShape.circle),
                            child: SizedBox.square(
                              dimension:
                                  LiquidNavBar._bubble + 2 * LiquidNavBar._gap,
                            ),
                          ),
                        ),
                      ),
                    // Tabs: each takes taps over the bar's full height, down
                    // to the screen edge.
                    Positioned(
                      left: 0,
                      right: 0,
                      top: LiquidNavBar.rise,
                      bottom: 0,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < n; i++)
                            Expanded(
                              child: _Tab(
                                key: ValueKey('tab_${widget.items[i].label}'),
                                item: widget.items[i],
                                selected: i == widget.selectedIndex,
                                // 0 under the bubble, 1 away from it.
                                away:
                                    (pos - i).abs().clamp(0.0, 1.0) +
                                    (1 - (pos - i).abs().clamp(0.0, 1.0)) *
                                        fill,
                                // With the bubble under, the tab shows
                                // itself in the accent colour instead.
                                sunk: i == widget.selectedIndex ? fill : 0,
                                muted: muted,
                                labelColor: theme.colorScheme.onSurface,
                                live: i == widget.liveIndex
                                    ? widget.live
                                    : null,
                                accent: accent,
                                onTap: () => _tap(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                    // The bubble.
                    Positioned(
                      left: cx - LiquidNavBar._bubble / 2 - LiquidNavBar._gap,
                      top:
                          LiquidNavBar.rise -
                          LiquidNavBar._bubble / 2 -
                          6 -
                          LiquidNavBar._gap -
                          dip +
                          fall * 12,
                      child: IgnorePointer(
                        child: Opacity(
                          key: const ValueKey('nav_bubble'),
                          opacity: 1 - gone,
                          child: Transform(
                            alignment: Alignment.bottomCenter,
                            transform: Matrix4.diagonal3Values(
                              scale * (1 + 0.35 * fall + 0.4 * gone),
                              scale * (1 - 0.45 * fall) * (1 - 0.9 * gone),
                              1,
                            ),
                            child: Container(
                              width:
                                  LiquidNavBar._bubble + 2 * LiquidNavBar._gap,
                              height:
                                  LiquidNavBar._bubble + 2 * LiquidNavBar._gap,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: theme.scaffoldBackgroundColor,
                                  width: LiquidNavBar._gap,
                                ),
                              ),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                switchInCurve: Curves.easeOutBack,
                                transitionBuilder: (child, a) => FadeTransition(
                                  opacity: a,
                                  child: ScaleTransition(
                                    scale: Tween(
                                      begin: 0.5,
                                      end: 1.0,
                                    ).animate(a),
                                    child: child,
                                  ),
                                ),
                                child: Icon(
                                  widget
                                      .items[widget.selectedIndex]
                                      .selectedIcon,
                                  key: ValueKey(widget.selectedIndex),
                                  color: onAccent,
                                  size: 26,
                                ),
                              ),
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
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.item,
    required this.selected,
    required this.away,
    required this.muted,
    required this.labelColor,
    required this.accent,
    required this.onTap,
    this.live,
    this.sunk = 0,
    super.key,
  });

  /// 0–1: the bubble has dropped into the bar; the tab shows itself.
  final double sunk;

  final NavItem item;
  final bool selected;
  final double away;
  final Color muted;
  final Color labelColor;
  final Color accent;
  final VoidCallback onTap;
  final LiveBeat? live;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final near = 1 - away;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: LiquidNavBar.barHeight,
            width: double.infinity,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // The plain icon fades out as the bubble passes over it.
                Opacity(
                  // Gone before the name appears, so they never overlap.
                  opacity: ((away - 0.4) / 0.6).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, -2 + 8 * near),
                    child: live == null
                        ? Icon(
                            sunk > 0.5 ? item.selectedIcon : item.icon,
                            color: Color.lerp(muted, accent, sunk),
                            size: 24,
                          )
                        : _LivePulse(
                            beat: live!,
                            color: accent,
                            icon: item.icon,
                          ),
                  ),
                ),
                // The name under the bubble.
                Positioned(
                  bottom: 8,
                  child: Opacity(
                    opacity: Curves.easeIn.transform(
                      ((near - 0.55) / 0.45).clamp(0.0, 1.0),
                    ),
                    child: Transform.translate(
                      offset: Offset(0, 6 * away),
                      child: Text(
                        item.label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: labelColor,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The Run icon while a run records: a ring that pulses at heart rate.
class _LivePulse extends StatefulWidget {
  const _LivePulse({
    required this.beat,
    required this.color,
    required this.icon,
  });
  final LiveBeat beat;
  final Color color;
  final IconData icon;

  @override
  State<_LivePulse> createState() => _LivePulseState();
}

class _LivePulseState extends State<_LivePulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  Duration get _period {
    final bpm = widget.beat.bpm;
    final s = bpm == null ? 1.0 : (60 / bpm).clamp(0.5, 1.5);
    return Duration(milliseconds: (s * 1000).round());
  }

  void _sync() {
    final still =
        widget.beat.paused ||
        !TickerMode.valuesOf(context).enabled ||
        MediaQuery.disableAnimationsOf(context);
    if (still) {
      _c.stop();
      _c.value = 0.35;
    } else if (!_c.isAnimating || _c.duration != _period) {
      _c.duration = _period;
      _c.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_LivePulse old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 40,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _RingPainter(_c, widget.color),
        child: Icon(widget.icon, color: widget.color, size: 24),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t, this.color) : super(repaint: t);
  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final v = t.value;
    // One thin ring, leaving the icon and fading, once per heartbeat.
    final e = Curves.easeOut.transform(v);
    canvas.drawCircle(
      c,
      13 + 9 * e,
      Paint()
        ..color = color.withValues(alpha: 0.6 * (1 - e))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.color != color;
}

/// The bar, with a smooth dip under the bubble.
class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.cx,
    required this.top,
    required this.depth,
    required this.fill,
    required this.hairline,
    required this.shadow,
    this.ripples = const [],
    this.rippleColor = Colors.transparent,
    this.marker = 0,
  });

  /// 0–1: a short accent line on the top edge above the open tab, shown
  /// while the bubble is under.
  final double marker;

  /// 0–1 progress of each ripple running out from [cx].
  final List<double> ripples;
  final Color rippleColor;

  final double cx;
  final double top;
  final double depth;
  final Color fill;
  final Color hairline;
  final Color shadow;

  Path _edge(double w) {
    const half = 48.0;
    final p = Path()..moveTo(math.min(0, cx - half), top);
    p.lineTo(cx - half, top);
    p.cubicTo(
      cx - half * 0.55,
      top,
      cx - half * 0.6,
      top + depth,
      cx,
      top + depth,
    );
    p.cubicTo(
      cx + half * 0.6,
      top + depth,
      cx + half * 0.55,
      top,
      cx + half,
      top,
    );
    p.lineTo(math.max(w, cx + half), top);
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Rect.fromLTRB(0, -40, size.width, size.height));
    final edge = _edge(size.width);
    final body = Path.from(edge)
      ..lineTo(math.max(size.width, cx + 48), size.height)
      ..lineTo(math.min(0, cx - 48), size.height)
      ..close();
    canvas.drawShadow(body, shadow, 10, false);
    canvas.drawPath(body, Paint()..color = fill);
    canvas.drawPath(
      edge,
      Paint()
        ..color = hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    if (marker > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, top + 1.5),
            width: 26 * marker,
            height: 3,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = rippleColor.withValues(alpha: marker),
      );
    }
    // Rings spreading on the surface where the drop went in.
    for (final r in ripples) {
      if (r <= 0 || r >= 1) continue;
      final e = Curves.easeOut.transform(r);
      final rx = 10 + 120 * e;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, top + 3),
          width: rx * 2,
          height: rx * 0.32,
        ),
        Paint()
          ..color = rippleColor.withValues(alpha: 0.75 * math.pow(1 - r, 1.6))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * (1 - r) + 0.5,
      );
    }
  }

  /// Only the bar itself: touches beside the bubble reach the page.
  @override
  bool hitTest(Offset position) => position.dy >= top;

  @override
  bool shouldRepaint(_BarPainter o) =>
      o.cx != cx ||
      o.depth != depth ||
      o.fill != fill ||
      o.marker != marker ||
      !listEquals(o.ripples, ripples);
}
