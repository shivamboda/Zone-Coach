import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// Database schema.
///
/// Conventions (chosen now so optional multi-device sync can be added later
/// without a painful migration — see DECISIONS.md D6):
/// * Top-level records use random UUID text IDs, not auto-increment integers,
///   so two devices can create records offline without ID collisions.
/// * Every syncable record has `updatedAt` and a nullable `deletedAt`
///   ("soft delete") so deletions can be propagated.
/// * Sample tables (GPS points, HR samples) are append-only children of a run
///   and are identified by (runId, seq).
const _uuid = Uuid();

/// New random record ID. Public because Drift's generated code calls it.
String newId() => _uuid.v4();

mixin SyncColumns on Table {
  TextColumn get id => text().clientDefault(newId)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

/// Lifecycle state of a run. `recording` rows left behind after a crash are
/// offered for recovery on next launch.
enum RunStatus { recording, completed, discarded }

/// The machine of an indoor session. Null on older indoor rows means
/// treadmill (the only kind before schema v3).
enum IndoorMachine { treadmill, elliptical, bike }

/// Where heart-rate data came from. Shown to the user wherever HR appears.
enum HrSourceKind { ble, healthPlatform, simulated }

class Runs extends Table with SyncColumns {
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get status => textEnum<RunStatus>()();

  /// Filtered GPS distance in metres.
  RealColumn get distanceM => real().withDefault(const Constant(0))();

  /// Time spent moving (auto-pause excluded), milliseconds.
  IntColumn get movingTimeMs => integer().withDefault(const Constant(0))();
  IntColumn get elapsedTimeMs => integer().withDefault(const Constant(0))();

  IntColumn get avgHr => integer().nullable()();
  IntColumn get maxHr => integer().nullable()();
  TextColumn get hrSource => textEnum<HrSourceKind>().nullable()();

  /// Indoor session: no GPS. Distance is typed in at the end, from the
  /// machine's display (optional on an elliptical or bike).
  BoolColumn get indoor => boolean().withDefault(const Constant(false))();

  /// Which machine, for indoor sessions (v3). See [IndoorMachine].
  TextColumn get machine => textEnum<IndoorMachine>().nullable()();

  /// GhostLap route this run belongs to (null until matched).
  TextColumn get routeId => text().nullable().references(Routes, #id)();

  @override
  Set<Column> get primaryKey => {id};
}

class GpsPoints extends Table {
  TextColumn get runId =>
      text().references(Runs, #id, onDelete: KeyAction.cascade)();
  IntColumn get seq => integer()();
  DateTimeColumn get timestamp => dateTime()();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get accuracyM => real()();
  RealColumn get altitudeM => real().nullable()();
  RealColumn get speedMps => real().nullable()();

  /// Cumulative filtered distance at this point — the axis GhostLap aligns on.
  RealColumn get distanceM => real()();

  /// False if the point was rejected by the GPS filter (kept for diagnostics,
  /// never used for distance).
  BoolColumn get accepted => boolean()();

  @override
  Set<Column> get primaryKey => {runId, seq};
}

@DataClassName('HrSampleRow')
class HrSamples extends Table {
  TextColumn get runId =>
      text().references(Runs, #id, onDelete: KeyAction.cascade)();
  IntColumn get seq => integer()();
  DateTimeColumn get timestamp => dateTime()();
  IntColumn get bpm => integer()();
  TextColumn get source => textEnum<HrSourceKind>()();

  @override
  Set<Column> get primaryKey => {runId, seq};
}

/// Active = walking/jogging during recovery; passive = standing/sitting.
/// Never mixed in trends.
/// How the runner recovered. `afterRun` is the automatic check right after
/// finishing (standing or walking, as they please), kept apart from the
/// other two so results stay comparable.
enum RecoveryMode { active, passive, afterRun }

/// `complete` only when every reading had enough valid samples.
enum RecoveryStatus { complete, incomplete }

class RecoverySessions extends Table with SyncColumns {
  TextColumn get runId => text().nullable().references(Runs, #id)();
  DateTimeColumn get startedAt => dateTime()();
  TextColumn get mode => textEnum<RecoveryMode>()();
  TextColumn get status => textEnum<RecoveryStatus>()();
  IntColumn get startHr => integer()();

  /// Heart-rate zone of [startHr] when the test was taken (v4). Drops are
  /// only compared between tests that started in the same zone.
  IntColumn get startZone => integer().nullable()();

  /// Check after a run, outdoors (v5): true if GPS showed the runner walked
  /// away during it, false if they stayed put. Null when unknown (indoors,
  /// older tests). Walked and standing checks are compared separately.
  BoolColumn get walked => boolean().nullable()();

  /// Null means "not measured" — we never invent a value.
  IntColumn get hr60 => integer().nullable()();
  IntColumn get hr120 => integer().nullable()();
  TextColumn get hrSource => textEnum<HrSourceKind>()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A GhostLap route: a group of runs recognised as the same course.
/// Data class is `RunRoute` to avoid clashing with Flutter's `Route`.
@DataClassName('RunRoute')
class Routes extends Table with SyncColumns {
  TextColumn get name => text().withLength(min: 1, max: 80)();
  RealColumn get distanceM => real()();
  RealColumn get startLatitude => real()();
  RealColumn get startLongitude => real()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Simple key/value store for user preferences.
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
