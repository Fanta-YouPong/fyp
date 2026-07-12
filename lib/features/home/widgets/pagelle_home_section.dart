import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/giornata_score_model.dart';
import '../../../core/models/player_model.dart';
import '../../../core/services/players_query.dart';
import '../../../core/services/scores_repository.dart';
import '../../scores/pagelle_logic.dart';
import '../../scores/widgets/pagella_widgets.dart';

/// Sezione Home "Le tue pagelle": i giocatori della propria formazione che
/// hanno preso un voto reale nell'ultima giornata calcolata, ordinati dal
/// più alto. Si NASCONDE completamente (header incluso) quando non c'è una
/// giornata calcolata, l'utente ha preso il 44 d'ufficio (`ufficio`), o
/// nessuno slot ha un voto reale. Nessun placeholder, nessun voto fittizio.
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
    final slots = pagelleOrdinate(score);
    if (slots.isEmpty) return null; // nessun voto reale
    final players = await fetchPlayersByIds(
        FirebaseFirestore.instance, slots.map((s) => s.playerId).toList());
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
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Le tue pagelle',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87)),
                  Text(etichettaGiornata(dati.giornata.id),
                      style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 140,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: dati.slots.length,
                  itemBuilder: (context, i) {
                    final slot = dati.slots[i];
                    return PagellaCompactCard(
                        slot: slot, player: dati.players[slot.playerId]);
                  },
                ),
              ),
            ],
          ),
        );
      },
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
