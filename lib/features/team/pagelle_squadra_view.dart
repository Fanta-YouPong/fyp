import 'package:flutter/material.dart';

import '../../core/models/fantagiornata_model.dart';
import '../../core/models/giornata_score_model.dart';
import '../../core/models/player_model.dart';
import '../../core/services/scores_repository.dart';
import '../../core/theme/app_colors.dart';
import '../scores/pagelle_logic.dart';
import '../scores/widgets/pagella_widgets.dart';
import 'services/lineup_service.dart';

/// Riepilogo voti della propria squadra per la giornata selezionata
/// (sezione "Pagelle" della pagina Squadra). Default: ultima giornata
/// calcolata; il selettore consente le precedenti. Caso d'ufficio ⇒
/// schermata "Formazione non inserita" + card 44, senza giocatori.
class PagelleSquadraView extends StatefulWidget {
  const PagelleSquadraView({
    super.key,
    required this.uid,
    required this.giornate,
  });

  final String uid;

  /// Giornate calcolate (ordine crescente); l'ultima è il default.
  final List<FantagiornataModel> giornate;

  @override
  State<PagelleSquadraView> createState() => _PagelleSquadraViewState();
}

class _PagelleSquadraViewState extends State<PagelleSquadraView> {
  final ScoresRepository _scores = ScoresRepository();
  final LineupService _lineup = LineupService();

  late String _gid = widget.giornate.last.id;
  late Future<_Riepilogo> _future = _carica(_gid);

  void _cambiaGiornata(String gid) {
    if (gid == _gid) return;
    setState(() {
      _gid = gid;
      _future = _carica(gid);
    });
  }

  Future<_Riepilogo> _carica(String gid) async {
    final score = await _scores.scoreFor(widget.uid, gid);
    if (score == null) return const _Riepilogo.vuoto();
    if (score.ufficio) return _Riepilogo.ufficio(score);

    final snapshot = await _lineup.snapshotLineup(widget.uid, gid);
    final roster = await _lineup.getRosterPlayers(widget.uid);
    final players = {for (final p in roster) p.id: p};
    final titolari = snapshot?.titolari ?? const <String>[];
    final panchina = snapshot?.panchina ?? const <String>[];

    // Voti pubblici per chi NON ha uno slot titolare (panchina/riserve).
    final conSlot = score.dettaglio.map((d) => d.playerId).toSet();
    final schierati = {...titolari, ...panchina};
    final idsInformativi = [
      ...panchina.where((id) => !conSlot.contains(id)),
      ...roster.map((p) => p.id).where((id) => !schierati.contains(id)),
    ];
    final voti = await _scores.votiResults(gid, idsInformativi);

    return _Riepilogo(
      score: score,
      players: players,
      titolari: titolari,
      panchina: panchina,
      votiInformativi: voti,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _selettoreGiornata(),
        Expanded(
          child: FutureBuilder<_Riepilogo>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.electricBlue));
              }
              if (snap.hasError) {
                return _stato(
                  Icons.wifi_off,
                  'Impossibile caricare le pagelle.\n'
                  'Controlla la connessione e riprova.',
                  azione: TextButton.icon(
                    onPressed: () =>
                        setState(() => _future = _carica(_gid)),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Riprova'),
                  ),
                );
              }
              final r = snap.data!;
              if (r.vuoto) {
                return _stato(Icons.hourglass_empty,
                    'Nessun voto per questa giornata.');
              }
              if (r.score!.ufficio) {
                return UfficioView(punteggio: r.score!.punteggioFinale);
              }
              return _contenuto(r);
            },
          ),
        ),
      ],
    );
  }

  Widget _selettoreGiornata() {
    // Ordine decrescente: l'ultima calcolata per prima.
    final giornate = widget.giornate.reversed.toList();
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (var i = 0; i < giornate.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(etichettaGiornata(giornate[i].id) +
                    (i == 0 ? ' · ultima' : '')),
                selected: giornate[i].id == _gid,
                onSelected: (_) => _cambiaGiornata(giornate[i].id),
                selectedColor: AppColors.electricBlue.withValues(alpha: 0.15),
                labelStyle: TextStyle(
                    color: giornate[i].id == _gid
                        ? AppColors.electricBlue
                        : Colors.black87,
                    fontWeight: FontWeight.w700,
                    fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }

  Widget _contenuto(_Riepilogo r) {
    final score = r.score!;
    // Slot titolari nell'ordine dello snapshot.
    final slotPerTitolare = {
      for (final d in score.dettaglio) d.titolareId: d,
    };
    final ordineTitolari = r.titolari.isNotEmpty
        ? r.titolari
        : score.dettaglio.map((d) => d.titolareId).toList();
    final subentrati =
        score.dettaglio.where((d) => d.sostituito).map((d) => d.playerId).toSet();
    final riserve = r.players.keys.where((id) =>
        !r.titolari.contains(id) && !r.panchina.contains(id)).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _cardTotale(score),
        const SizedBox(height: 12),
        _titoloSezione('Titolari'),
        for (final tid in ordineTitolari)
          if (slotPerTitolare[tid] != null)
            PagellaSlotCard(slot: slotPerTitolare[tid]!, players: r.players),
        if (r.panchina.isNotEmpty) ...[
          const SizedBox(height: 8),
          _titoloSezione('Panchina'),
          for (var i = 0; i < r.panchina.length; i++)
            if (r.players[r.panchina[i]] != null)
              PagellaRosterRow(
                player: r.players[r.panchina[i]]!,
                ruolo: RuoloPagella.panchina,
                voto: r.votiInformativi[r.panchina[i]],
                order: i + 1,
                nota: subentrati.contains(r.panchina[i]) ? 'Subentrato' : null,
              ),
        ],
        if (riserve.isNotEmpty) ...[
          const SizedBox(height: 8),
          _titoloSezione('Non schierati'),
          for (final id in riserve)
            PagellaRosterRow(
              player: r.players[id]!,
              ruolo: RuoloPagella.riserva,
              voto: r.votiInformativi[id],
            ),
        ],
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
          const Expanded(
            child: Text('Punteggio squadra',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900)),
          ),
          Text(
            score.punteggioFinale
                .toStringAsFixed(score.punteggioFinale % 1 == 0 ? 0 : 1),
            style: const TextStyle(
                color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _titoloSezione(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(t,
            style: TextStyle(
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w900,
                fontSize: 14)),
      );

  Widget _stato(IconData icona, String testo, {Widget? azione}) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icona, size: 48, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(testo, textAlign: TextAlign.center),
              if (azione != null) ...[const SizedBox(height: 8), azione],
            ],
          ),
        ),
      );
}

class _Riepilogo {
  const _Riepilogo({
    required this.score,
    required this.players,
    required this.titolari,
    required this.panchina,
    required this.votiInformativi,
  }) : vuoto = false;

  const _Riepilogo.vuoto()
      : score = null,
        players = const {},
        titolari = const [],
        panchina = const [],
        votiInformativi = const {},
        vuoto = true;

  _Riepilogo.ufficio(GiornataScoreModel s)
      : score = s,
        players = const {},
        titolari = const [],
        panchina = const [],
        votiInformativi = const {},
        vuoto = false;

  final GiornataScoreModel? score;
  final Map<String, PlayerModel> players;
  final List<String> titolari;
  final List<String> panchina;
  final Map<String, double?> votiInformativi;
  final bool vuoto;
}
