import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/models/fantagiornata_model.dart';
import '../../core/models/player_model.dart';
import '../../core/services/players_query.dart';
import '../../core/theme/app_colors.dart';
import '../team/services/lineup_service.dart';

/// Formazione di una giornata in SOLA LETTURA (E1): mostra lo snapshot
/// immutabile `lineups/{gid}`. Nessuno slot modificabile, nessun comando
/// di salvataggio. Se lo snapshot non esiste ⇒ "Formazione non inserita".
class FormazioneGiornataView extends StatefulWidget {
  const FormazioneGiornataView(
      {super.key, required this.uid, required this.giornata});

  final String uid;
  final FantagiornataModel giornata;

  @override
  State<FormazioneGiornataView> createState() =>
      _FormazioneGiornataViewState();
}

class _FormazioneGiornataViewState extends State<FormazioneGiornataView> {
  final LineupService _lineup = LineupService();
  late final Future<_Dati> _future = _carica();

  Future<_Dati> _carica() async {
    final snap = await _lineup.snapshotLineup(widget.uid, widget.giornata.id);
    if (snap == null || snap.titolari.isEmpty) {
      return const _Dati(titolari: [], panchina: [], players: {});
    }
    final players = await fetchPlayersByIds(
        FirebaseFirestore.instance, [...snap.titolari, ...snap.panchina]);
    return _Dati(
      titolari: snap.titolari,
      panchina: snap.panchina,
      players: {for (final p in players) p.id: p},
    );
  }

  @override
  Widget build(BuildContext context) {
    final chiusa = widget.giornata.stato != StatoGiornata.aperta &&
        widget.giornata.stato != StatoGiornata.programmata;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: Text('Formazione · G${widget.giornata.numero}',
            style: const TextStyle(
                color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
      ),
      body: FutureBuilder<_Dati>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(
                    color: AppColors.electricBlue));
          }
          if (snap.hasError) {
            return _stato(Icons.wifi_off,
                'Impossibile caricare la formazione.');
          }
          final d = snap.data!;
          if (d.titolari.isEmpty) {
            return _stato(Icons.person_off_rounded,
                'Formazione non inserita per questa giornata.');
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _bannerStato(chiusa),
              const SizedBox(height: 12),
              _sezione('Titolari'),
              for (final id in d.titolari) _riga(d.players[id], id),
              if (d.panchina.isNotEmpty) ...[
                const SizedBox(height: 8),
                _sezione('Panchina'),
                for (var i = 0; i < d.panchina.length; i++)
                  _riga(d.players[d.panchina[i]], d.panchina[i],
                      ordine: i + 1),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _bannerStato(bool chiusa) {
    final color = chiusa ? Colors.grey.shade700 : Colors.green.shade700;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(chiusa ? Icons.lock_rounded : Icons.lock_open_rounded,
              color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              chiusa
                  ? 'Formazione chiusa · la deadline è scaduta, non è più '
                      'modificabile.'
                  : 'Sola lettura. Modificabile dalla sezione Squadra finché '
                      'la deadline è aperta.',
              style: TextStyle(color: color, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _riga(PlayerModel? p, String id, {int? ordine}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          if (ordine != null) ...[
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: Colors.grey.shade200, shape: BoxShape.circle),
              child: Text('$ordine',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            const SizedBox(width: 12),
          ],
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.electricBlue.withValues(alpha: 0.1),
            backgroundImage: p != null && p.avatarUrl.isNotEmpty
                ? NetworkImage(p.avatarUrl)
                : null,
            child: p == null || p.avatarUrl.isEmpty
                ? const Icon(Icons.person,
                    color: AppColors.electricBlue, size: 20)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(p?.nome ?? id,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.black87)),
          ),
          if (p != null)
            Text('${p.categoria}ª cat',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _sezione(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(t,
            style: TextStyle(
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w900,
                fontSize: 14)),
      );

  Widget _stato(IconData icona, String testo) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icona, size: 48, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(testo, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}

class _Dati {
  const _Dati(
      {required this.titolari,
      required this.panchina,
      required this.players});

  final List<String> titolari;
  final List<String> panchina;
  final Map<String, PlayerModel> players;
}
