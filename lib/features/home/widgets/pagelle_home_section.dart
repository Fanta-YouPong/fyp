import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/giornata_score_model.dart';
import '../../../core/models/player_model.dart';
import '../../../core/services/players_query.dart';
import '../../../core/services/scores_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/player_avatar_circle.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/vote_badge.dart';
import '../../scores/pagelle_logic.dart';
import '../../scores/widgets/voto_breakdown_widgets.dart';

/// Sezione Home "I tuoi migliori": i migliori giocatori della propria
/// formazione nell'ultima giornata calcolata (voto > 6; se sono 3 o meno,
/// si mostrano comunque i primi 3 per voto). Si NASCONDE completamente
/// (header incluso) quando non c'è una giornata calcolata, l'utente ha
/// preso il 44 d'ufficio (`ufficio`), o nessuno slot ha un voto reale.
/// Nessun placeholder, nessun voto fittizio.
class PagelleHomeSection extends StatefulWidget {
  const PagelleHomeSection({super.key, required this.uid});

  final String uid;

  @override
  State<PagelleHomeSection> createState() => _PagelleHomeSectionState();
}

class _PagelleHomeSectionState extends State<PagelleHomeSection> {
  final ScoresRepository _repo = ScoresRepository();
  late Future<_HomePagelle?> _future;

  @override
  void initState() {
    super.initState();
    _future = _carica();
  }

  Future<_HomePagelle?> _carica() async {
    final giornate = await _repo.giornateCalcolate();
    if (giornate.isEmpty) return null; // nessuna giornata pubblicata
    final ultima = giornate.last;
    final score = await _repo.scoreFor(widget.uid, ultima.id);
    // Caso d'ufficio o assenza di score ⇒ sezione nascosta (mai 11 voti da 4).
    if (score == null || score.ufficio) return null;
    final slots = topPlayers(score); // voto > 6, altrimenti i primi 3
    if (slots.isEmpty) return null; // nessun voto reale
    final players = await fetchPlayersByIds(
      FirebaseFirestore.instance,
      slots.map((s) => s.playerId).toList(),
    );
    return _HomePagelle(
      giornata: ultima,
      slots: slots,
      players: {for (final p in players) p.id: p},
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HomePagelle?>(
      future: _future,
      builder: (context, snap) {
        // Durante il caricamento e in assenza di dati NON si occupa spazio:
        // la sezione appare solo quando c'è davvero qualcosa da mostrare.
        final dati = snap.data;
        if (dati == null) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Intestazione di sezione CONDIVISA, non una riga costruita a
              // mano: il titolo era in `titleLarge` (18/700 navy, il ruolo
              // della AppBar) mentre ogni altra sezione dell'app usa `title`
              // (16/800). E il nome era inglese — «Top Players» — dove il
              // sistema vieta le stringhe in inglese rivolte all'utente e la
              // riga sopra dice già «Migliori giocatori».
              SectionHeader(
                title: 'I tuoi migliori',
                meta: etichettaGiornata(dati.giornata.id),
              ),
              Material(
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  side: const BorderSide(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < dati.slots.length; i++)
                      _MiglioreRiga(
                        posizione: i + 1,
                        slot: dati.slots[i],
                        player: dati.players[dati.slots[i].playerId],
                        titolare: dati.players[dati.slots[i].titolareId],
                        ultimo: i == dati.slots.length - 1,
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MiglioreRiga extends StatelessWidget {
  const _MiglioreRiga({
    required this.posizione,
    required this.slot,
    required this.player,
    this.titolare,
    required this.ultimo,
  });

  final int posizione;
  final ScoreDetail slot;
  final PlayerModel? player;
  final PlayerModel? titolare;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    final nome = player?.nome ?? 'Giocatore non disponibile';
    return Semantics(
      button: true,
      label: 'Posizione $posizione, $nome, voto ${slot.votoFinale}',
      child: InkWell(
        key: ValueKey('home-best-player-${slot.playerId}'),
        onTap: () => showVotoBreakdownSheet(
          context,
          slot,
          player: player,
          titolare: titolare,
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            border: ultimo
                ? null
                : const Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                child: Text(
                  '$posizione',
                  textAlign: TextAlign.center,
                  style: AppNumeric.delta.copyWith(
                    color: AppColors.textTertiary,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              PlayerAvatarCircle(
                avatarUrl: player?.avatarUrl ?? '',
                name: nome,
                radius: 18,
                categoria: player?.categoria,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nome,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      player == null
                          ? 'Giocatore'
                          : '${player!.categoria}ª categoria',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              VoteBadge(value: slot.votoFinale, variant: VoteBadgeVariant.riga),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomePagelle {
  const _HomePagelle({
    required this.giornata,
    required this.slots,
    required this.players,
  });

  final FantagiornataModel giornata;
  final List<ScoreDetail> slots;
  final Map<String, PlayerModel> players;
}
