import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/models/giornata_score_model.dart';
import '../../core/models/player_model.dart';
import '../../core/services/players_query.dart';
import '../../core/services/scores_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/utils/score_format.dart';
import '../../core/widgets/command_surface.dart';
import '../../core/theme/app_theme.dart';
import '../scores/pagelle_logic.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/player_row_card.dart';
import '../../core/widgets/status_banner.dart';
import '../../core/widgets/vote_badge.dart';

/// Dettaglio REALE del punteggio di una giornata (piano v3 B13): gli 11
/// slot titolari con voto, sostituzioni, voto politico e override, dal
/// documento `users/{uid}/scores/{giornataId}` scritto dal motore.
/// Dall'AppBar si accede allo storico delle giornate calcolate.
///
/// ⚠️ **NON RAGGIUNGIBILE dall'app.** Nessuna rotta e nessuna schermata la
/// monta: il verdetto della Home apre `/team?giornata=…`, cioè
/// `PagelleSquadraView`. Lo era già prima del redesign — verificato sul commit
/// di base — quindi non è una regressione introdotta qui.
///
/// È riverniciata insieme al resto perché una pagina ferma allo stile
/// precedente, il giorno in cui qualcuno la ricollega, tornerebbe a schermo
/// con l'aspetto di due redesign fa. La sua funzione propria — lo **storico
/// delle giornate**, che `PagelleSquadraView` non offre di proposito — resta
/// il motivo per cui non viene cancellata: ricollegarla o rimuoverla è una
/// decisione di prodotto, non di presentazione.
class LastMatchdayPage extends StatefulWidget {
  const LastMatchdayPage({
    super.key,
    required this.uid,
    this.giornataId,
    this.repository,
    this.firestore,
  });

  final String uid;

  /// Giornata da mostrare; se assente si usa l'ultima calcolata.
  final String? giornataId;

  /// Iniettabili per i test: la pagina costruiva il repository da sé e
  /// leggeva l'anagrafica da `FirebaseFirestore.instance`, quindi non era
  /// montabile senza Firebase reale ed è rimasta scoperta.
  ///
  /// Sono due perché sono due letture distinte: i punteggi passano dalla
  /// fonte unica ([ScoresRepository]), l'anagrafica giocatori no.
  final ScoresRepository? repository;
  final FirebaseFirestore? firestore;

  @override
  State<LastMatchdayPage> createState() => _LastMatchdayPageState();
}

class _LastMatchdayPageState extends State<LastMatchdayPage> {
  late final ScoresRepository _repo = widget.repository ?? ScoresRepository();
  late Future<_DatiGiornata?> _future;

  @override
  void initState() {
    super.initState();
    _future = _carica(widget.giornataId);
  }

  Future<_DatiGiornata?> _carica(String? giornataId) async {
    // Letture punteggi dalla fonte unica (CLAUDE.md): la pagina non
    // costruisce query proprie su users/{uid}/scores.
    final score = giornataId != null
        ? await _repo.scoreFor(widget.uid, giornataId)
        : await _repo.latestScore(widget.uid);
    if (score == null) return null;

    final ids = <String>{};
    for (final d in score.dettaglio) {
      ids.add(d.playerId);
      ids.add(d.titolareId);
    }
    final players = await fetchPlayersByIds(
      widget.firestore ?? FirebaseFirestore.instance,
      ids.toList(),
    );
    return _DatiGiornata(
      score: score,
      players: {for (final p in players) p.id: p},
    );
  }

  Future<void> _apriStorico() async {
    final storico = await _repo.allScores(widget.uid);
    if (!mounted) return;
    await showAppBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(
            'Storico giornate',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (storico.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Text('Nessuna giornata calcolata finora.'),
            ),
          for (final s in storico)
            ListTile(
              leading: const Icon(
                Icons.sports_tennis,
                color: AppColors.brandBlue,
              ),
              title: Text('Giornata ${s.giornataId.toUpperCase()}'),
              trailing: Text(
                formattaPunti(s.punti),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              onTap: () {
                Navigator.pop(context);
                setState(() => _future = _carica(s.giornataId));
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dettaglio Giornata'),
        actions: [
          IconButton(
            tooltip: 'Storico giornate',
            icon: const Icon(Icons.history),
            onPressed: _apriStorico,
          ),
        ],
      ),
      body: FutureBuilder<_DatiGiornata?>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            // hasError garantisce che error non sia null.
            return ErrorState(
              message: friendlyError(snap.error!),
              onRetry: () =>
                  setState(() => _future = _carica(widget.giornataId)),
            );
          }
          final dati = snap.data;
          if (dati == null) {
            return const EmptyState(
              icon: Icons.hourglass_empty_rounded,
              title: 'Nessuna giornata calcolata finora.',
              message: 'I punteggi compariranno qui dopo la pubblicazione.',
            );
          }
          return _dettaglio(dati);
        },
      ),
    );
  }

  Widget _dettaglio(_DatiGiornata dati) {
    final score = dati.score;
    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppLayout.pagePadding,
        vertical: AppSpacing.lg,
      ),
      children: [
        _cardTotale(score),
        const SizedBox(height: AppSpacing.md),
        if (score.ufficio || score.dettaglio.isEmpty)
          _cardUfficio(score)
        else
          for (final slot in score.dettaglio) _cardSlot(slot, dati.players),
      ],
    );
  }

  /// Totale sulla **superficie di comando**: era una card `brandBlue` con il
  /// bianco al 70% per l'occhiello — un bianco trasparente, che
  /// `app_colors.dart` vieta esplicitamente perché cambia tinta col fondo e
  /// non è misurabile.
  Widget _cardTotale(GiornataScoreModel score) {
    return CommandSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          CommandLabel(etichettaGiornata(score.giornataId)),
          const SizedBox(height: 2),
          Text(
            formattaPunti(score.punti),
            style: AppNumeric.score.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }

  /// Il punteggio d'ufficio si LEGGE dallo score, non si scrive nel testo.
  ///
  /// Qui c'era la stringa "sono stati assegnati 44 punti". Era l'unico punto
  /// dell'app in cui il valore del voto d'ufficio era una costante tipografica
  /// invece di un dato: se il regolamento lo cambiasse, o se un
  /// amministratore correggesse il punteggio di quella giornata, questa
  /// schermata continuerebbe a dire 44 accanto a un totale diverso — e la
  /// contraddizione sarebbe visibile all'utente nella stessa pagina.
  ///
  /// Anche la causa si legge: `ufficioMotivo` distingue formazione mancante,
  /// iscrizione tardiva e scheda di pronostici mancante (#105). Senza motivo
  /// il testo non ne attribuisce alcuno.
  Widget _cardUfficio(GiornataScoreModel score) {
    final punti = formattaPunti(score.punti);
    final causa = causaUfficio(score.ufficioMotivo);
    return StatusBanner(
      kind: StatusKind.warning,
      icon: Icons.gavel_rounded,
      title: 'Voto d\'ufficio',
      message: causa == null
          ? 'Alla squadra sono stati assegnati $punti punti d\'ufficio, '
                'senza dettaglio per atleta.'
          : '$causa: alla squadra sono stati assegnati $punti punti, '
                'senza dettaglio per atleta.',
    );
  }

  /// Slot di pagella: la RIGA ATLETA condivisa. Il motivo dello slot —
  /// voto politico, subentro, correzione d'ufficio — sta nella riga di
  /// contesto, dove il componente lo scrive nell'inchiostro d'avviso.
  Widget _cardSlot(ScoreDetail slot, Map<String, PlayerModel> players) {
    final effettivo = players[slot.playerId];
    final titolare = players[slot.titolareId];
    final nome = slot.votoPolitico
        ? (titolare?.nome ?? slot.titolareId)
        : (effettivo?.nome ?? slot.playerId);

    final motivo = slot.votoPolitico
        ? 'Voto politico: nessun sostituto idoneo'
        : slot.sostituito
        ? 'Subentrato per ${titolare?.nome ?? slot.titolareId}'
        : slot.overrideVoto
        ? "Voto assegnato d'ufficio dall'admin"
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: PlayerRowCard(
        name: nome,
        // Niente fascia qui: la riga racconta la giornata, non il listino
        // (la pastiglia sta in mercato, rosa e formazione).
        meta: effettivo != null
            ? '${effettivo.categoria}ª categoria'
            : 'Titolare',
        reason: motivo,
        categoria: effettivo?.categoria ?? 4,
        avatarUrl: effettivo?.avatarUrl ?? '',
        trailing: [
          VoteBadge(
            value: slot.votoFinale,
            variant: VoteBadgeVariant.pagella,
            votoPolitico: slot.votoPolitico,
          ),
        ],
      ),
    );
  }
}

class _DatiGiornata {
  const _DatiGiornata({required this.score, required this.players});

  final GiornataScoreModel score;
  final Map<String, PlayerModel> players;
}
