import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/app/liquid_nav_bar.dart';
import 'package:zone_coach/core/design_system/app_theme.dart';

void main() {
  const items = [
    NavItem(Icons.home_outlined, Icons.home, 'Home'),
    NavItem(Icons.directions_run_outlined, Icons.directions_run, 'Run'),
  ];

  Widget bar({required bool immersed, ValueChanged<int>? onSelected}) =>
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          bottomNavigationBar: LiquidNavBar(
            items: items,
            selectedIndex: 1,
            onSelected: onSelected ?? (_) {},
            immersed: immersed,
          ),
        ),
      );

  double bubbleOpacity(WidgetTester t) =>
      t.widget<Opacity>(find.byKey(const ValueKey('nav_bubble'))).opacity;

  testWidgets('the bubble drops into the bar during a run, and comes back', (
    tester,
  ) async {
    await tester.pumpWidget(bar(immersed: false));
    expect(bubbleOpacity(tester), 1);

    await tester.pumpWidget(bar(immersed: true));
    await tester.pump(const Duration(milliseconds: 200));
    expect(bubbleOpacity(tester), 1, reason: 'still falling');
    await tester.pumpAndSettle();
    expect(bubbleOpacity(tester), 0);

    await tester.pumpWidget(bar(immersed: false));
    await tester.pumpAndSettle();
    expect(bubbleOpacity(tester), 1);
  });

  testWidgets('tabs still work with the bubble under', (tester) async {
    int? picked;
    await tester.pumpWidget(bar(immersed: true, onSelected: (i) => picked = i));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab_Home')));
    expect(picked, 0);
  });

  // Phones as width x height (dp) and gesture-bar inset.
  for (final (name, size, inset) in [
    ('Pixel 7a', const Size(411, 914), 24.0),
    ('S24 Ultra', const Size(384, 832), 24.0),
    ('small phone', const Size(360, 640), 0.0),
  ]) {
    testWidgets('tabs take taps over the whole bar: $name', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.view.padding = FakeViewPadding(bottom: inset);
      addTearDown(tester.view.reset);
      const five = [
        NavItem(Icons.home_outlined, Icons.home, 'Home'),
        NavItem(Icons.route_outlined, Icons.route, 'GhostLap'),
        NavItem(Icons.directions_run_outlined, Icons.directions_run, 'Run'),
        NavItem(Icons.monitor_heart_outlined, Icons.monitor_heart, 'Recovery'),
        NavItem(Icons.history_outlined, Icons.history, 'History'),
      ];
      int? picked;
      var page = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            extendBody: true,
            body: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => page++,
              child: const SizedBox.expand(),
            ),
            bottomNavigationBar: LiquidNavBar(
              items: five,
              selectedIndex: 0,
              onSelected: (i) => picked = i,
            ),
          ),
        ),
      );
      final slot = size.width / 5;
      final top = size.height - inset - LiquidNavBar.barHeight;
      for (var i = 0; i < 5; i++) {
        // Corners of the tab, just inside its edges.
        for (final x in [slot * i + 2, slot * (i + 1) - 2]) {
          for (final y in [top + 2, size.height - 2]) {
            picked = null;
            await tester.tapAt(Offset(x, y));
            expect(picked, i, reason: 'tab $i at $x,$y');
          }
        }
      }
      // The raised bubble is its tab's; beside it is the page.
      picked = null;
      await tester.tapAt(Offset(slot / 2, top - 26));
      expect(picked, 0);
      expect(page, 0);
      await tester.tapAt(Offset(slot * 2, top - 10));
      expect(page, 1);
      await tester.pumpAndSettle();
    });
  }
}
