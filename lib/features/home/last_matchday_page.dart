import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/models/giornata_score_model.dart';
import '../../core/models/player_model.dart';
import '../../core/services/players_query.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/score_colors.dart';

/// Dettaglio REALE del punteggio di una giornata (piano v3 B13): gli 11
/// slot titolari con voto, sostituzioni, voto politico e override, dal
/// documento `users/{uid}/scores/{giornataId}` scritto dal motore.
/// Dall'AppBar si accede allo storico delle giornate calcolate.
class LastMatchdayPage extends StatefulWidget {
  const LastMatchdayPage({super.key, required this.uid, this.giornataId});

  final String uid;

  /// Giornata da mostrare; se assente si usa l'ultima calcolata.
  final String? giornataId;

  @override
  State<LastMatchdayPage> createState() => _LastMatchdayPageState();
}

class _LastMatchdayPageState extends State<LastMatchdayPage> {
  late Future<_DatiGiornata?> _future;

  @override
  void initState() {
    super.initState();
    _future = _carica(widget.giornataId);
  }

  Future<_DatiGiornata?> _carica(String? giornataId) async {
    final scoresCol = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.uid)
        .collection('scores');

    DocumentSnapshot<Map<String, dynamic>>? doc;
    if (giornataId != null) {
      final snap = await scoresCol.doc(giornataId).get();
      if (snap.exists) doc = snap;
    } else {
      final snap = await scoresCol
          .orderBy('calcolatoAt', descending: true)
          .limit(1)
          .get();
      if (snap.docs.isNotEmpty) doc = snap.docs.first;
    }
    if (doc == null) return null;

    final score = GiornataScoreModel.fromFirestore(doc);
    final ids = <String>{};
    for (final d in score.dettaglio) {
      ids.add(d.playerId);
      ids.add(d.titolareId);
    }
    final players =
        await fetchPlayersByIds(FirebaseFirestore.instance, ids.toList());
    return _DatiGiornata(
      score: score,
      players: {for (final p in players) p.id: p},
    );
  }

  Future<void> _apriStorico() async {
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.uid)
        .collection('scores')
        .orderBy('calcolatoAt', descending: true)
        .get();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text('Storico giornate',
              style: Theme.of(context).textTheme.titleMedium),
          if (snap.docs.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Nessuna giornata calcolata finora.'),
            ),
          for (final d in snap.docs)
            ListTile(
              leading: const Icon(Icons.sports_tennis,
                  color: AppColors.electricBlue),
              title: Text('Giornata ${d.id.toUpperCase()}'),
              trailing: Text(
                '${(d.data()['punti'] ?? 0)}',
                style: const TextStyle(
                    fontWeight: FontWeight.w900, fontSize: 16),
              ),
              onTap: () {
                Navigator.pop(context);
                setState(() => _future = _carica(d.id));
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text('Dettaglio Giornata',
            style: TextStyle(
                color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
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
            return const Center(
                child:
                    CircularProgressIndicator(color: AppColors.electricBlue));
          }
          if (snap.hasError) {
            return _messaggio(
              icona: Icons.wifi_off,
              testo: 'Impossibile caricare il dettaglio.\n${snap.error}',
              azione: TextButton(
                onPressed: () => setState(
                    () => _future = _carica(widget.giornataId)),
                child: const Text('Riprova'),
              ),
            );
          }
          final dati = snap.data;
          if (dati == null) {
            return _messaggio(
              icona: Icons.hourglass_empty,
              testo: 'Nessuna giornata calcolata finora.\n'
                  'I punteggi compariranno qui dopo la pubblicazione.',
            );
          }
          return _dettaglio(dati);
        },
      ),
    );
  }

  Widget _messaggio(
      {required IconData icona, required String testo, Widget? azione}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icona, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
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
      padding: const EdgeInsets.all(16),
      children: [
        _cardTotale(score),
        const SizedBox(height: 12),
        if (score.ufficio || score.dettaglio.isEmpty)
          _cardUfficio()
        else
          for (final slot in score.dettaglio) _cardSlot(slot, dati.players),
      ],
    );
  }

  Widget _cardTotale(GiornataScoreModel score) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.electricBlue,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('GIORNATA ${score.giornataId.toUpperCase()}',
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.bold)),
                const Text('Punteggio squadra',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900)),
              ],
            ),
          ),
          Text(
            score.punti.toStringAsFixed(score.punti % 1 == 0 ? 0 : 1),
            style: const TextStyle(
                color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _cardUfficio() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: const Row(
        children: [
          Icon(Icons.gavel, color: Colors.orange),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'VOTO D\'UFFICIO: nessuna formazione salvata entro la '
              'deadline. Alla squadra sono stati assegnati 44 punti '
              '(regolamento §8.7), senza dettaglio per atleta.',
              style: TextStyle(fontSize: 13),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.electricBlue.withValues(alpha: 0.1),
            backgroundImage: effettivo != null && effettivo.avatarUrl.isNotEmpty
                ? NetworkImage(effettivo.avatarUrl)
                : null,
            child: effettivo == null || effettivo.avatarUrl.isEmpty
                ? const Icon(Icons.person, color: AppColors.electricBlue)
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nome,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.black87)),
                const SizedBox(height: 4),
                if (slot.votoPolitico)
                  _badge('Voto politico: nessun sostituto idoneo',
                      Colors.orange)
                else if (slot.sostituito)
                  _badge(
                      'Subentrato per '
                      '${titolare?.nome ?? slot.titolareId}',
                      Colors.blue)
                else
                  Text(
                    effettivo != null
                        ? '${effettivo.categoria}ª categoria'
                            '${effettivo.fascia != null ? ' · fascia ${effettivo.fascia}' : ''}'
                        : 'Titolare',
                    style:
                        TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                if (slot.overrideVoto)
                  _badge('Voto assegnato d\'ufficio dall\'admin',
                      Colors.purple),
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
              slot.votoFinale
                  .toStringAsFixed(slot.votoFinale % 1 == 0 ? 0 : 1),
              style: TextStyle(
                  color: scoreColor(slot.votoFinale),
                  fontWeight: FontWeight.w900,
                  fontSize: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String testo, MaterialColor colore) {
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colore.shade50,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(testo,
          style: TextStyle(fontSize: 11, color: colore.shade800)),
    );
  }
}

class _DatiGiornata {
  const _DatiGiornata({required this.score, required this.players});

  final GiornataScoreModel score;
  final Map<String, PlayerModel> players;
}
