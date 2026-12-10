import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/design_system/app_theme.dart';
import '../features/onboarding/welcome_screen.dart';
import 'providers.dart';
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
    final mode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    return MaterialApp.router(
      title: 'Zone Coach',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: mode,
      routerConfig: _router,
      builder: (context, child) => WelcomeGate(child: child!),
    );
  }
}
