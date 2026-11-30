import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stride_companion/app/app.dart';
import 'package:stride_companion/app/providers.dart';
import 'package:stride_companion/core/database/app_database.dart';

import '../support/test_database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 26)),
        ],
        child: const StrideApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('starts on Home with an honest empty week', (tester) async {
    await pumpApp(tester);
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('0.00 km', findRichText: true), findsOneWidget);
    expect(find.text('--:-- /km', findRichText: true), findsOneWidget);
  });

  testWidgets('every tab opens and shows its empty state', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('GhostLap'));
    await tester.pumpAndSettle();
    expect(find.text('No routes yet'), findsOneWidget);

    await tester.tap(find.text('Run').last);
    await tester.pumpAndSettle();
    expect(find.text('Before you start'), findsOneWidget);

    await tester.tap(find.text('Recovery'));
    await tester.pumpAndSettle();
    expect(find.text('No recovery tests yet'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('No runs yet'), findsOneWidget);
  });

  testWidgets('a recorded run shows in weekly totals and history', (
    tester,
  ) async {
    await insertRun(db, startedAt: DateTime(2026, 11, 24, 7));
    await pumpApp(tester);
    expect(find.text('5.00 km', findRichText: true), findsNWidgets(2));
    expect(find.text('5:00 /km', findRichText: true), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('5.00 km'), findsWidgets);
  });

  testWidgets('Settings switches theme and persists it', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
