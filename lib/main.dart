import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/database/app_database.dart';
import 'core/logging/app_logger.dart';
import 'features/ghostlap/data/route_repository.dart';

final _log = Logger('main');

void main() {
  AppLogger.init();

  // Catch every uncaught error and log it instead of failing silently.
  FlutterError.onError = (details) {
    _log.severe('Flutter error', details.exception, details.stack);
    FlutterError.presentError(details);
  };

  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    // A running app lives in a pocket or armband: portrait only.
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
    final db = AppDatabase.defaults();
    unawaited(
      RouteRepository(db).backfillRoutes().catchError(
        (Object e, StackTrace s) => _log.warning('Route backfill', e, s),
      ),
    );
    runApp(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const ZoneCoachApp(),
      ),
    );
  }, (error, stack) => _log.severe('Uncaught error', error, stack));
}
