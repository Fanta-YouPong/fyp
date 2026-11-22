import 'package:flutter/material.dart';

import '../../features/scores/widgets/voto_breakdown_widgets.dart';
import '../models/fantagiornata_model.dart';
import '../models/giornata_score_model.dart';
import '../models/player_model.dart';
import '../models/storico_voto_atleta.dart';
import '../services/scores_repository.dart';
import '../theme/app_tokens.dart';
import '../utils/date_format_it.dart';
import 'skeletons.dart';
import 'vote_badge.dart';

class PlayerVoteHistory extends StatefulWidget {
  const PlayerVoteHistory({
    super.key,
    required this.player,
    this.uid,
    this.repository,
  });

  final PlayerModel player;
  final String? uid;
  final ScoresRepository? repository;

  @override
  State<PlayerVoteHistory> createState() => _PlayerVoteHistoryState();
}

class _PlayerVoteHistoryState extends State<PlayerVoteHistory> {
  static const _giornatePerPagina = 5;
  late final _repository = widget.repository ?? ScoresRepository();
  late Future<void> _lettura = _leggi();
  List<FantagiornataModel>? _passate;
  FantagiornataModel? _prossima;
  final _righe = <StoricoVotoAtleta>[];
  final _dettagli = <String, ScoreDetail>{};
  String? _apertura;

  Future<void> _leggi() async {
    final ora = DateTime.now();
    if (_passate == null) {
      final calendario = await _repository.calendarioStoricoAtleta();
      if (!mounted) return;
      _passate = calendario
          .where((g) => !giornataAtletaDaDisputare(g, ora))
          .toList();
      _prossima = calendario
          .where((g) => giornataAtletaDaDisputare(g, ora))
          .lastOrNull;
    }
    final daLeggere = _passate!
        .skip(_righe.length)
        .take(_giornatePerPagina)
        .toList();
    if (daLeggere.isEmpty) return;
    final altre = await _repository.storicoVotiAtleta(
      widget.player.id,
      daLeggere,
      ora: ora,
    );
    if (mounted) _righe.addAll(altre);
  }

  void _leggiAncora() {
    final lettura = _leggi();
    setState(() {
      _lettura = lettura;
    });
  }

  Future<void> _apri(StoricoVotoAtleta riga) async {
    if (_apertura != null) return;
    final id = riga.giornata.id;
    setState(() => _apertura = id);
    var dettaglio = _dettagli[id];
    if (dettaglio == null) {
      try {
        dettaglio = await _repository.dettaglioVotoPubblico(
          widget.player.id,
          riga,
          uid: widget.uid,
        );
        _dettagli[id] = dettaglio;
      } on Exception {
        // Se la lettura privata fallisce, il risultato pubblico rimane
        // consultabile. Una successiva apertura può riprovare il dettaglio.
        dettaglio = ScoreDetail(
          playerId: widget.player.id,
          votoFinale: riga.voto!,
        );
      }
    }
    if (!mounted) return;
    setState(() => _apertura = null);
    await showVotoBreakdownSheet(
      context,
      dettaglio,
      subtitle: '${widget.player.nome} · Giornata ${riga.giornata.numero}',
      mostraSubentro: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return FutureBuilder<void>(
      future: _lettura,
      builder: (context, snapshot) {
        final caricamento = snapshot.connectionState == ConnectionState.waiting;
        final prossima = _prossima;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Storico delle giornate',
                style: tema.textTheme.titleMedium,
              ),
            ),
            for (final riga in _righe)
              _RigaStorico(
                riga: riga,
                onTap:
                    riga.stato == StatoVotoAtleta.pubblicato &&
                        _apertura == null
                    ? () => _apri(riga)
                    : null,
                apertura: _apertura == riga.giornata.id,
              ),
            if (caricamento && _righe.isEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                label: 'Caricamento storico',
                child: const SkeletonBox(height: 52),
              ),
            ] else if (snapshot.hasError) ...[
              const Text('Impossibile caricare lo storico dei voti.'),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: _leggiAncora,
                  child: const Text('Riprova'),
                ),
              ),
            ] else if (_righe.isEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              const Text('Nessuna giornata disponibile.'),
            ] else if (_righe.length < (_passate?.length ?? 0)) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: caricamento ? null : _leggiAncora,
                  child: Text(
                    caricamento ? 'Caricamento…' : 'Mostra altre giornate',
                  ),
                ),
              ),
            ],
            if (prossima != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Semantics(
                header: true,
                child: Text('In programma', style: tema.textTheme.titleMedium),
              ),
              _RigaStorico(
                riga: StoricoVotoAtleta(
                  giornata: prossima,
                  stato: StatoVotoAtleta.daDisputare,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _RigaStorico extends StatelessWidget {
  const _RigaStorico({required this.riga, this.onTap, this.apertura = false});

  final StoricoVotoAtleta riga;
  final VoidCallback? onTap;
  final bool apertura;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final g = riga.giornata;
    final data = g.dataInizio;
    final Widget stato = switch (riga.stato) {
      StatoVotoAtleta.pubblicato || StatoVotoAtleta.senzaVoto => VoteBadge(
        value: riga.voto,
        variant: VoteBadgeVariant.riga,
      ),
      StatoVotoAtleta.nonDisponibile => const Text('Voto non disponibile'),
      StatoVotoAtleta.nonPrevisto => const Text('Senza voti individuali'),
      StatoVotoAtleta.inAttesa => const Text('In attesa del voto'),
      StatoVotoAtleta.daDisputare => const Text('Da disputare'),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: tema.colorScheme.outlineVariant),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Giornata ${g.numero}',
                        style: tema.textTheme.titleSmall,
                      ),
                      Text(
                        data == null
                            ? 'Data non disponibile'
                            : formatGiornoMeseIt(data),
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: DefaultTextStyle.merge(
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.end,
                    child: stato,
                  ),
                ),
                SizedBox(
                  width: 22,
                  child: apertura
                      ? const Center(
                          child: SizedBox.square(
                            dimension: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Apertura dettaglio voto',
                            ),
                          ),
                        )
                      : onTap == null
                      ? null
                      : const Icon(Icons.chevron_right, size: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
