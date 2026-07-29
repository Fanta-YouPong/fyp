import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/models/giornata_score_model.dart';
import '../../core/models/player_model.dart';
import '../../core/services/players_query.dart';
import '../../core/services/scores_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/score_colors.dart';
import '../../core/utils/error_messages.dart';
import '../../core/utils/score_format.dart';

/// Dettaglio REALE del punteggio di una giornata (piano v3 B13): gli 11
/// slot titolari con voto, sostituzioni, voto politico e override, dal
/// documento `users/{uid}/scores/{giornataId}` scritto dal motore.
/// Dall'AppBar si accede allo storico delle giornate calcolate.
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
    await showModalBottomSheet<void>(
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
            return _messaggio(
              icona: Icons.wifi_off,
              testo:
                  'Impossibile caricare il dettaglio.\n'
                  // hasError garantisce che error non sia null.
                  '${friendlyError(snap.error!)}',
              azione: TextButton(
                onPressed: () =>
                    setState(() => _future = _carica(widget.giornataId)),
                child: const Text('Riprova'),
              ),
            );
          }
          final dati = snap.data;
          if (dati == null) {
            return _messaggio(
              icona: Icons.hourglass_empty,
              testo:
                  'Nessuna giornata calcolata finora.\n'
                  'I punteggi compariranno qui dopo la pubblicazione.',
            );
          }
          return _dettaglio(dati);
        },
      ),
    );
  }

  Widget _messaggio({
    required IconData icona,
    required String testo,
    Widget? azione,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icona, size: 48, color: AppColors.textDisabled),
            const SizedBox(height: AppSpacing.md),
            Text(testo, textAlign: TextAlign.center),
            if (azione != null) azione,
          ],
        ),
      ),
    );
  }

  Widget _dettaglio(_DatiGiornata dati) {
    final score = dati.score;
    return ListView(
      padding: const EdgeInsets.all(AppLayout.pagePadding),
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

  Widget _cardTotale(GiornataScoreModel score) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.brandBlue,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GIORNATA ${score.giornataId.toUpperCase()}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'Punteggio squadra',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          Text(
            formattaPunti(score.punti),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w900,
            ),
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
  Widget _cardUfficio(GiornataScoreModel score) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.warning),
      ),
      child: Row(
        children: [
          const Icon(Icons.gavel, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'VOTO D\'UFFICIO: nessuna formazione salvata entro la '
              'deadline. Alla squadra sono stati assegnati '
              '${formattaPunti(score.punti)} punti '
              '(regolamento §8.7), senza dettaglio per atleta.',
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardSlot(ScoreDetail slot, Map<String, PlayerModel> players) {
    final effettivo = players[slot.playerId];
    final titolare = players[slot.titolareId];
    final nome = slot.votoPolitico
        ? (titolare?.nome ?? slot.titolareId)
        : (effettivo?.nome ?? slot.playerId);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.brandBlueSoft,
            backgroundImage: effettivo != null && effettivo.avatarUrl.isNotEmpty
                ? NetworkImage(effettivo.avatarUrl)
                : null,
            child: effettivo == null || effettivo.avatarUrl.isEmpty
                ? const Icon(Icons.person, color: AppColors.brandBlue)
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nome,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                if (slot.votoPolitico)
                  _badge(
                    'Voto politico: nessun sostituto idoneo',
                    AppColors.warning,
                    AppColors.warningSoft,
                  )
                else if (slot.sostituito)
                  _badge(
                    'Subentrato per '
                    '${titolare?.nome ?? slot.titolareId}',
                    AppColors.info,
                    AppColors.infoSoft,
                  )
                else
                  Text(
                    // Niente fascia: e' un dato tecnico del listino, mai
                    // esposto all'utente in nessuna schermata.
                    effettivo != null
                        ? '${effettivo.categoria}ª categoria'
                        : 'Titolare',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                if (slot.overrideVoto)
                  // Slate e non viola: l'override e' un'annotazione di
                  // sistema, e resta distinguibile da warning e info senza
                  // aggiungere un colore alla palette.
                  _badge(
                    'Voto assegnato d\'ufficio dall\'admin',
                    AppColors.silver,
                    AppColors.silverSoft,
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scoreColor(slot.votoFinale).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              slot.votoFinale.toStringAsFixed(slot.votoFinale % 1 == 0 ? 0 : 1),
              style: TextStyle(
                color: scoreColor(slot.votoFinale),
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Coppia esplicita testo/fondo invece di un MaterialColor con shade50 e
  /// shade800: le sfumature Material non esistono nella palette semantica, e
  /// prendendole si rientrava dalla finestra nel colore hard-coded.
  Widget _badge(String testo, Color colore, Color coloreSoft) {
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: coloreSoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(testo, style: TextStyle(fontSize: 11, color: colore)),
    );
  }
}

class _DatiGiornata {
  const _DatiGiornata({required this.score, required this.players});

  final GiornataScoreModel score;
  final Map<String, PlayerModel> players;
}
