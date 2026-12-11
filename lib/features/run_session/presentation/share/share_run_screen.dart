import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/providers.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../history/presentation/run_list_tile.dart'
    show runDetailShapeProvider;
import '../../../zone_coach/domain/hr_zones.dart';
import 'run_share_card.dart';

/// App-bar button that opens the share screen for a saved run.
class ShareRunButton extends StatelessWidget {
  const ShareRunButton({required this.runId, super.key});

  final String runId;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Share',
    icon: const Icon(Icons.ios_share_rounded),
    onPressed: () => context.push('/runs/$runId/share'),
  );
}

/// Pick a look, preview it, and share the run as a 1080×1920 image.
class ShareRunScreen extends ConsumerStatefulWidget {
  const ShareRunScreen({required this.runId, super.key});

  final String runId;

  @override
  ConsumerState<ShareRunScreen> createState() => _ShareRunScreenState();
}

class _ShareRunScreenState extends ConsumerState<ShareRunScreen> {
  final _card = GlobalKey();
  ShareTheme _theme = ShareTheme.midnight;

  /// Which action is busy ('share' / 'save'), or null.
  String? _busy;

  /// Renders the card at 1080×1920 to a PNG file (keeps transparency).
  Future<File> _render() async {
    final boundary =
        _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File(
      '${dir.path}/zone-coach-${_theme.name.toLowerCase()}-$stamp.png',
    );
    await file.writeAsBytes(png!.buffer.asUint8List());
    return file;
  }

  Future<void> _run(String what, Future<void> Function() action) async {
    setState(() => _busy = what);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _share() => _run('share', () async {
    final file = await _render();
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'image/png')]),
    );
  });

  Future<void> _save() => _run('save', () async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!await Gal.hasPermission(toAlbum: true)) {
        await Gal.requestPermission(toAlbum: true);
      }
      final file = await _render();
      await Gal.putImage(file.path, album: 'Zone Coach');
      messenger.showSnackBar(
        const SnackBar(content: Text('Saved to Photos, in Zone Coach')),
      );
    } on GalException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Couldn’t save: ${e.type.message}')),
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = ref.watch(runDetailsProvider(widget.runId)).value;
    final zones = ref.watch(zoneSettingsProvider).value?.zones;
    final run = details?.run;
    final path = run == null || run.indoor
        ? null
        : ref.watch(runDetailShapeProvider(widget.runId)).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Share run')),
      body: run == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 9 / 16,
                          child: DecoratedBox(
                            // Outline only on screen, not in the image.
                            position: DecorationPosition.foreground,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: theme.colorScheme.outline,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: CustomPaint(
                                // Checkerboard shows which parts are
                                // transparent; it is not in the image.
                                painter: _theme.background == null
                                    ? const _Checkerboard()
                                    : null,
                                child: FittedBox(
                                  child: RepaintBoundary(
                                    key: _card,
                                    child: RunShareCard(
                                      run: run,
                                      theme: _theme,
                                      path: path,
                                      zoneTimes:
                                          zones == null ||
                                              details!.hrSamples.length < 2
                                          ? null
                                          : timeInZones(
                                              details.hrSamples,
                                              zones,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: AppSpacing.sm,
                    children: [
                      for (final t in ShareTheme.all)
                        ChoiceChip(
                          label: Text(t.name),
                          selected: t == _theme,
                          onSelected: (_) => setState(() => _theme = t),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                  if (_theme.background == null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        'Transparent: Save it, then add it as a sticker on your photo',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy != null ? null : _save,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                            ),
                            icon: _busy == 'save'
                                ? const _Spinner()
                                : const Icon(Icons.download_rounded),
                            label: const Text('Save'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy != null ? null : _share,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                            ),
                            icon: _busy == 'share'
                                ? const _Spinner()
                                : const Icon(Icons.ios_share_rounded),
                            label: const Text('Share'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 18,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}

class _Checkerboard extends CustomPainter {
  const _Checkerboard();

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 14.0;
    final a = Paint()..color = const Color(0xFF9EA3A8);
    final b = Paint()..color = const Color(0xFF7D8287);
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        final odd = ((x / cell).floor() + (y / cell).floor()).isOdd;
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), odd ? a : b);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
