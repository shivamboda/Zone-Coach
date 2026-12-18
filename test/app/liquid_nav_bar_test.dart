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
}
