import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../sensors/audio/voice_catalog.dart';
import '../../run_session/domain/spoken.dart';
import '../data/settings_repository.dart';

const _sample =
    '1 kilometre. Split 5 32. Heart rate 152. You\'re back in zone 2.';

/// Lets the user audition every offline voice and pick the clearest one.
class VoiceSettingsScreen extends ConsumerStatefulWidget {
  const VoiceSettingsScreen({super.key});

  @override
  ConsumerState<VoiceSettingsScreen> createState() => _VoiceSettingsState();
}

class _VoiceSettingsState extends ConsumerState<VoiceSettingsScreen> {
  List<String> _engines = const [];
  List<VoiceOption>? _voices;
  String? _engine;
  VoiceOption? _selected;
  double _rate = VoicePrefs.defaultRate;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final tts = ref.read(ttsProvider);
    await tts.init();
    final engines = await tts.installedEngines();
    final voices = await tts.voicesForCurrentEngine();
    final prefs = await ref.read(settingsRepositoryProvider).getVoicePrefs();
    if (!mounted) return;
    setState(() {
      _engines = engines;
      _engine = tts.currentEngine;
      _voices = voices;
      _selected = tts.currentVoice;
      _rate = prefs.rate;
    });
  }

  Future<void> _pickEngine(String engine) async {
    setState(() => _voices = null);
    final tts = ref.read(ttsProvider);
    final voices = await tts.switchEngine(engine);
    if (!mounted) return;
    setState(() {
      _engine = engine;
      _voices = voices;
      _selected = tts.currentVoice;
    });
    unawaited(tts.speak(_sample));
  }

  Future<void> _pickVoice(VoiceOption v) async {
    final tts = ref.read(ttsProvider);
    await tts.stop();
    await tts.selectVoice(v);
    setState(() => _selected = v);
    unawaited(tts.speak(_sample));
  }

  static String _engineName(String id) => switch (id) {
    'com.google.android.tts' => 'Google',
    'com.samsung.SMT' => 'Samsung',
    _ => id.split('.').last,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final voices = _voices;
    final naturalOn = ref.watch(naturalVoiceEnabledProvider).value ?? true;

    return Scaffold(
      appBar: AppBar(title: const Text('Voice')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Card(
            child: SwitchListTile(
              title: const Text('Natural voice'),
              subtitle: const Text(
                'Studio-quality recorded voice for all run announcements. '
                'Works offline.',
              ),
              value: naturalOn,
              onChanged: (v) =>
                  ref.read(settingsRepositoryProvider).setNaturalVoice(v),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: () {
              final s = Spoken.splitUtterance(
                km: 2,
                duration: const Duration(minutes: 5, seconds: 32),
                avgHr: 152,
              );
              unawaited(
                ref.read(voiceOutputProvider).speak(s.text, clips: s.clips),
              );
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Play a sample announcement'),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('PHONE VOICE', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            naturalOn
                ? 'Used only as a backup for phrases the natural voice '
                      'doesn\'t cover. Tap a voice to hear it.'
                : 'Tap a voice to hear it. Only offline voices are listed, '
                      'so nothing you hear is sent to the internet.',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.md),
          if (Platform.isAndroid && _engines.length > 1) ...[
            Text('SPEECH ENGINE', style: theme.textTheme.labelMedium),
            const SizedBox(height: AppSpacing.sm),
            SegmentedButton<String>(
              segments: [
                for (final e in _engines)
                  ButtonSegment(value: e, label: Text(_engineName(e))),
              ],
              selected: {?_engine},
              emptySelectionAllowed: true,
              onSelectionChanged: (s) {
                if (s.isNotEmpty) unawaited(_pickEngine(s.first));
              },
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          Text('SPEAKING SPEED', style: theme.textTheme.labelMedium),
          Slider(
            value: _rate,
            min: 0.35,
            max: 0.7,
            divisions: 7,
            label: '${(_rate / 0.5 * 100).round()} %',
            onChanged: (v) => setState(() => _rate = v),
            onChangeEnd: (v) async {
              final tts = ref.read(ttsProvider);
              await tts.setRate(v);
              unawaited(tts.speak(_sample));
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Text('VOICES', style: theme.textTheme.labelMedium),
          const SizedBox(height: AppSpacing.sm),
          if (voices == null)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (voices.isEmpty)
            const EmptyState(
              icon: Icons.voice_over_off,
              title: 'No offline English voices',
              message:
                  'Install an English voice in your phone\'s text-to-speech '
                  'settings, then come back.',
            )
          else
            for (final v in voices)
              Card(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: ListTile(
                  leading: Icon(
                    v == _selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: v == _selected ? theme.colorScheme.primary : muted,
                  ),
                  title: Text(v.label),
                  subtitle: Text(v.qualityLabel),
                  trailing: const Icon(Icons.play_arrow_rounded),
                  onTap: () => _pickVoice(v),
                ),
              ),
        ],
      ),
    );
  }
}
