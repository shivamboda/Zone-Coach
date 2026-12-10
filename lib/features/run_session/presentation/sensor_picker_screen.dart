import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../sensors/heart_rate/ble/ble_scanner.dart';
import '../../settings/data/settings_repository.dart';

/// Finds and remembers a Bluetooth heart-rate sensor.
class SensorPickerScreen extends ConsumerStatefulWidget {
  const SensorPickerScreen({super.key});

  @override
  ConsumerState<SensorPickerScreen> createState() => _SensorPickerState();
}

class _SensorPickerState extends ConsumerState<SensorPickerScreen> {
  BleReadiness? _readiness;
  List<FoundSensor> _found = const [];
  StreamSubscription<List<FoundSensor>>? _scan;
  bool _showAll = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_begin());
  }

  Future<void> _begin() async {
    final scanner = ref.read(bleScannerProvider);
    final r = await scanner.ensureReady();
    if (!mounted) return;
    setState(() => _readiness = r);
    if (r != BleReadiness.ready) return;
    await _scan?.cancel();
    _scan = scanner.scan().listen(
      (list) => setState(() => _found = list),
      onError: (Object e) => setState(() => _error = e),
    );
  }

  @override
  void dispose() {
    unawaited(_scan?.cancel());
    super.dispose();
  }

  Future<void> _choose(SavedSensor? s) async {
    await ref.read(settingsRepositoryProvider).setSensor(s);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final current = ref.watch(savedSensorProvider).value;
    final visible = _showAll
        ? _found
        : _found.where((f) => f.looksLikeHrSensor).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Heart-rate sensor')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (_readiness == null)
            const Center(child: CircularProgressIndicator())
          else if (_readiness != BleReadiness.ready)
            _NotReady(readiness: _readiness!, onRetry: _begin)
          else ...[
            Row(
              children: [
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Searching for nearby sensors…',
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _showAll = !_showAll),
                  child: Text(_showAll ? 'Likely sensors' : 'Show all'),
                ),
              ],
            ),
            if (_error != null) Text('Scan error: $_error'),
            for (final f in visible)
              ListTile(
                leading: Icon(
                  f.advertisesHeartRate
                      ? Icons.favorite_rounded
                      : Icons.bluetooth_rounded,
                ),
                title: Text(f.name),
                subtitle: Text(
                  [
                    if (f.advertisesHeartRate) 'Heart-rate sensor',
                    if (f.rssi != null) 'Signal ${f.rssi} dBm',
                  ].join(' · '),
                ),
                trailing: current?.id == f.id
                    ? Icon(
                        Icons.check_rounded,
                        color: theme.colorScheme.primary,
                      )
                    : null,
                onTap: () => _choose(SavedSensor(id: f.id, name: f.name)),
              ),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'Nothing found yet. Make sure heart-rate sharing is on '
                  '(see below) and the sensor is close to your phone.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.md),
          const SharingTips(),
          const Divider(height: AppSpacing.xl),
          if (current != null)
            ListTile(
              leading: const Icon(Icons.close_rounded),
              title: const Text('Run without a sensor'),
              onTap: () => _choose(null),
            ),
          if (kDebugMode)
            ListTile(
              leading: const Icon(
                Icons.science_rounded,
                color: AppColors.warning,
              ),
              title: const Text('Simulated sensor (developer only)'),
              subtitle: const Text('Fake data, always labelled SIMULATED'),
              onTap: () => _choose(
                const SavedSensor(
                  id: SavedSensor.simulatedId,
                  name: 'Simulated sensor',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NotReady extends StatelessWidget {
  const _NotReady({required this.readiness, required this.onRetry});
  final BleReadiness readiness;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final (title, message) = switch (readiness) {
      BleReadiness.bluetoothOff => (
        'Bluetooth is off',
        'Turn on Bluetooth to find your sensor.',
      ),
      BleReadiness.permissionDenied => (
        'Nearby devices permission needed',
        'Allow "Nearby devices" for Zone Coach in your phone settings. '
            'It is only used to connect to your heart-rate sensor.',
      ),
      _ => ('Bluetooth not supported', 'This device cannot use Bluetooth LE.'),
    };
    return EmptyState(
      icon: Icons.bluetooth_disabled_rounded,
      title: title,
      message: message,
      action: OutlinedButton(
        onPressed: onRetry,
        child: const Text('Try again'),
      ),
    );
  }
}

/// One device family and how to make it share heart rate.
typedef SharingTip = ({String device, String how});

/// Most watches and bands only share live heart rate once a setting is on.
/// Setting names differ between models and app versions, so the wording
/// says what to look for rather than an exact menu path.
const sharingTips = <SharingTip>[
  (
    device: 'Chest strap or armband',
    how:
        'Polar, Garmin HRM, Wahoo, COROS, Coospo and similar share heart '
        'rate as soon as you wear them. Wet a chest strap’s pads first.',
  ),
  (
    device: 'WHOOP',
    how:
        'In the WHOOP app, open your device settings and turn on Heart Rate '
        'Broadcast.',
  ),
  (
    device: 'Garmin watch',
    how:
        'On the watch, turn on Broadcast Heart Rate (in the heart-rate or '
        'sensor settings, or from the activity menu).',
  ),
  (
    device: 'Fitbit Air',
    how:
        'In the Google Health app: Connections → Fitbit Air → Share heart '
        'rate. Turning on Always visible keeps it available (uses more '
        'battery). The band buzzes when Zone Coach connects.',
  ),
  (
    device: 'Other Fitbit trackers',
    how:
        'Newer trackers such as Charge 6 can share heart rate: turn on '
        'heart-rate sharing on the tracker. Older Fitbits can’t.',
  ),
  (
    device: 'Polar, COROS, Suunto or Amazfit watch',
    how:
        'In the watch’s settings, look for Heart Rate Broadcast or Share '
        'heart rate and turn it on.',
  ),
  (
    device: 'Apple Watch',
    how:
        'Apple Watch can’t share heart rate by itself. Install a heart-rate '
        'broadcast app on the watch (from the App Store on the iPhone it’s '
        'set up with), start it, then pick the watch here.',
  ),
  (
    device: 'Galaxy Watch or Pixel Watch',
    how:
        'Install a heart-rate broadcast app on the watch from Google Play, '
        'start it, then pick the watch here.',
  ),
];

/// "How to share heart rate", one expandable row per device family.
class SharingTips extends StatelessWidget {
  const SharingTips({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return SectionCard(
      title: 'Turn on heart-rate sharing',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Zone Coach works with any watch, band or strap that shares '
            'heart rate over Bluetooth. Most need a setting turned on first.',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final t in sharingTips)
            Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: AppSpacing.sm),
                expandedAlignment: Alignment.centerLeft,
                title: Text(t.device, style: theme.textTheme.titleSmall),
                children: [
                  Text(
                    t.how,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
