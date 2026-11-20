import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/brand_scene.dart';
import '../../core/utils/score_format.dart';

enum ResultShareFormat {
  story('Storia 9:16', 1920),
  post('Post 4:5', 1350);

  const ResultShareFormat(this.label, this.height);

  final String label;
  final int height;
}

/// Solo dati già pubblicati della squadra dell'utente corrente.
class ShareableResult {
  const ShareableResult({
    required this.competition,
    required this.team,
    required this.points,
    required this.rank,
  });

  final String competition;
  final String team;
  final double points;
  final int rank;
}

Future<Uint8List> captureResultPng(GlobalKey key) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      throw StateError('Immagine del risultato non disponibile');
    }
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    image.dispose();
  }
}

Future<void> showResultShare(BuildContext context, ShareableResult result) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ResultShareSheet(result: result),
    );

class _ResultShareSheet extends StatefulWidget {
  const _ResultShareSheet({required this.result});

  final ShareableResult result;

  @override
  State<_ResultShareSheet> createState() => _ResultShareSheetState();
}

class _ResultShareSheetState extends State<_ResultShareSheet> {
  final _preview = GlobalKey();
  final _shareButton = GlobalKey();
  ResultShareFormat _format = ResultShareFormat.story;
  bool _busy = false;
  bool _failed = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final bytes = await captureResultPng(_preview);
      if (!mounted) return;
      final button =
          _shareButton.currentContext!.findRenderObject()! as RenderBox;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png')],
          fileNameOverrides: ['fantayoupong-${_format.name}.png'],
          sharePositionOrigin: button.localToGlobal(Offset.zero) & button.size,
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Condividi il risultato',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final format in ResultShareFormat.values)
                ChoiceChip(
                  label: Text(format.label),
                  selected: _format == format,
                  onSelected: _busy
                      ? null
                      : (_) => setState(() => _format = format),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 216,
            child: RepaintBoundary(
              key: _preview,
              child: ResultShareCard(result: widget.result, format: _format),
            ),
          ),
          if (_failed) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: const Text('Impossibile esportare l’immagine. Riprova.'),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            key: _shareButton,
            onPressed: _busy ? null : _share,
            icon: const Icon(Icons.ios_share_rounded),
            label: Text(_busy ? 'Preparazione…' : 'Condividi o salva'),
          ),
        ],
      ),
    ),
  );
}

class ResultShareCard extends StatelessWidget {
  const ResultShareCard({
    super.key,
    required this.result,
    required this.format,
  });

  final ShareableResult result;
  final ResultShareFormat format;

  @override
  Widget build(BuildContext context) {
    final team = result.team.trim().isEmpty
        ? 'La mia squadra'
        : result.team.trim();
    final points = '${formattaPunti(result.points)} punti';
    final rank = '${result.rank}º posto';
    return Semantics(
      label: '${result.competition}. $team. $rank, $points.',
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 1080 / format.height,
        child: FittedBox(
          child: SizedBox(
            width: 216,
            height: format.height / 5,
            child: MediaQuery.withNoTextScaling(
              child: DecoratedBox(
                decoration: const BoxDecoration(gradient: BrandScene.sfondo),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 18,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'FantaYouPong',
                        style: TextStyle(
                          color: Colors.white,
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            result.rank <= 3
                                ? Icons.emoji_events_outlined
                                : Icons.leaderboard_outlined,
                            color: AppColors.onBrandMuted,
                            size: 28,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            result.competition,
                            style: _detail,
                            textAlign: TextAlign.center,
                          ),
                          Text(
                            rank,
                            style: const TextStyle(
                              color: Colors.white,
                              fontFamily: 'Archivo',
                              fontWeight: FontWeight.w800,
                              fontSize: 36,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            points,
                            style: _detail,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                      Text(
                        team,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _detail = TextStyle(
    color: AppColors.onBrandMuted,
    fontFamily: 'Manrope',
    fontSize: 13,
    fontWeight: FontWeight.w700,
  );
}
