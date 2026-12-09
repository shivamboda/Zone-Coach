import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/design_system/app_theme.dart';
import 'router.dart';

class ZoneCoachApp extends ConsumerStatefulWidget {
  const ZoneCoachApp({super.key});

  @override
  ConsumerState<ZoneCoachApp> createState() => _ZoneCoachAppState();
}

class _ZoneCoachAppState extends ConsumerState<ZoneCoachApp> {
  // Created once so navigation state survives theme changes.
  late final GoRouter _router = buildRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Dark only: the design is volt on near-black (light mode was removed,
    // D23).
    return MaterialApp.router(
      title: 'Zone Coach',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: _router,
    );
  }
}
