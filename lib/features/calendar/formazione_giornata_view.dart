import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/models/fantagiornata_model.dart';
import '../../core/models/player_model.dart';
import '../../core/models/schieramento_window.dart';
import '../../core/services/players_query.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/player_detail_sheet.dart';
import '../../core/widgets/player_avatar_circle.dart';
import '../team/pagelle_squadra_view.dart';
import '../team/services/lineup_service.dart';

/// Formazione di una giornata in SOLA LETTURA (E1). Nessuno slot
/// modificabile, nessun comando di salvataggio.
///
/// GIORNATA CALCOLATA ⇒ PAGELLA, NON ELENCO
///
/// Quando i punteggi sono pubblicati questa pagina mostra la PAGELLA
/// ([PagelleSquadraView]): punteggio di squadra, voto di ogni slot e i
/// subentri. Prima mostrava sempre e solo nome + categoria, quindi la
/// formazione della giornata appena conclusa — l'unico momento in cui i voti
/// interessano davvero — era l'unico posto dove non comparivano, e non c'era
/// modo di capire chi fosse subentrato a chi (difetto emerso nella beta del
/// 25/07/2026). Il caso "punteggi non ancora pubblicati" resta l'elenco qui
/// sotto: un voto che non esiste non va inventato.
///
/// DUE FONTI, E L'ORDINE CONTA
///
/// Lo snapshot `lineups/{gid}` è la verità di una giornata già giocata, ma
/// nasce solo alla deadline: prima non esiste. Finché la deadline è nel
/// futuro, la formazione che l'utente ha davvero salvato sta in
/// `lineups/current`.
///
/// Prima si leggeva solo lo snapshot, e per la giornata in corso la pagina
/// rispondeva "Formazione non inserita" a chi l'aveva appena salvata — cioè
/// dava dell'immaginario a un lavoro reale. Ora, per una giornata ancora
/// aperta, si ripiega su `current` e lo si dichiara: quella formazione può
/// ancora cambiare, e verrà congelata alla deadline.
///
/// Il ripiego vale SOLO prima della deadline. Su una giornata passata senza
/// snapshot, mostrare `current` significherebbe spacciare la formazione di
/// oggi per quella schierata allora: lì "non inserita" è la verità.
class FormazioneGiornataView extends StatefulWidget {
  const FormazioneGiornataView({
    super.key,
    required this.uid,
    required this.giornata,
    this.pagelleDataSource,
  });

  final String uid;
  final FantagiornataModel giornata;

  /// Solo per i test: sorgente delle pagelle da iniettare invece di Firestore.
  final PagelleSquadraDataSource? pagelleDataSource;

  @override
  State<FormazioneGiornataView> createState() => _FormazioneGiornataViewState();
}

class _FormazioneGiornataViewState extends State<FormazioneGiornataView> {
  /// `late`: costruire LineupService tocca FirebaseFirestore.instance, e sulla
  /// strada della pagella non serve affatto. Inizializzarlo comunque legherebbe
  /// a Firebase anche il ramo che non lo usa.
  late final LineupService _lineup = LineupService();
  late final Future<_Dati> _future = _carica();

  /// La deadline della giornata è ancora nel futuro?
  bool get _ancoraAperta {
    final termine =
        widget.giornata.deadline ??
        widget.giornata.dataInizio?.subtract(const Duration(minutes: 15));
    if (termine == null) return false;
    return DateTime.now().isBefore(termine);
  }

  Future<_Dati> _carica() async {
    var congelata = true;
    final source = widget.pagelleDataSource;
    var snap = source == null
        ? await _lineup.snapshotLineup(widget.uid, widget.giornata.id)
        : await source.snapshotLineup(widget.uid, widget.giornata.id);

    // Lo snapshot nasce alla deadline: prima di allora la formazione salvata
    // vive in `current`. Il ripiego vale solo per una giornata ancora aperta.
    if ((snap == null || snap.titolari.isEmpty) && _ancoraAperta) {
      snap = await _lineup.getSavedLineup(widget.uid);
      congelata = false;
    }

    if (snap == null || snap.titolari.isEmpty) {
      return const _Dati(titolari: [], panchina: [], players: {});
    }
    final ids = [...snap.titolari, ...snap.panchina];
    final players = source == null
        ? await fetchPlayersByIds(FirebaseFirestore.instance, ids)
        : await source.getPlayersByIds(ids);
    return _Dati(
      titolari: snap.titolari,
      panchina: snap.panchina,
      players: {for (final p in players) p.id: p},
      congelata: congelata,
    );
  }

  @override
  Widget build(BuildContext context) {
    final chiusa =
        widget.giornata.stato != StatoGiornata.aperta &&
        widget.giornata.stato != StatoGiornata.programmata;
    final calcolata = widget.giornata.stato == StatoGiornata.calcolata;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          calcolata
              ? 'Pagella · giornata ${widget.giornata.numero}'
              : 'Formazione · giornata ${widget.giornata.numero}',
        ),
      ),
      // Una sola resa delle pagelle in tutta l'app: quella della sezione
      // Squadra. Duplicarla qui significherebbe due schermate che col tempo
      // divergono sugli stessi voti.
      body: calcolata
          ? PagelleSquadraView(
              uid: widget.uid,
              giornate: [widget.giornata],
              selectedGid: widget.giornata.id,
              showSelector: false,
              dataSource: widget.pagelleDataSource,
              onPlayerTap: (player) => showPlayerDetailSheet(context, player),
            )
          : Column(
              children: [
                if (chiusa && !giornataAPronostici(widget.giornata.tipo))
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppLayout.pagePadding,
                    ),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: _apriAnteprima,
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: const Text('Anteprima sostituzioni'),
                    ),
                  ),
                Expanded(child: _formazioneSemplice(chiusa)),
              ],
            ),
    );
  }

  void _apriAnteprima() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Anteprima sostituzioni')),
          body: PagelleSquadraView(
            uid: widget.uid,
            giornate: [widget.giornata],
            selectedGid: widget.giornata.id,
            showSelector: false,
            dataSource: widget.pagelleDataSource,
          ),
        ),
      ),
    );
  }

  Widget _formazioneSemplice(bool chiusa) {
    return FutureBuilder<_Dati>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.brandBlue),
          );
        }
        if (snap.hasError) {
          return _stato(Icons.wifi_off, 'Impossibile caricare la formazione.');
        }
        final d = snap.data!;
        if (d.titolari.isEmpty) {
          return _stato(
            Icons.person_off_rounded,
            'Formazione non inserita per questa giornata.',
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _bannerStato(chiusa, d.congelata),
            const SizedBox(height: 12),
            _sezione('Titolari'),
            for (final id in d.titolari) _riga(d.players[id], id),
            if (d.panchina.isNotEmpty) ...[
              const SizedBox(height: 8),
              _sezione('Panchina'),
              for (var i = 0; i < d.panchina.length; i++)
                _riga(d.players[d.panchina[i]], d.panchina[i], ordine: i + 1),
            ],
          ],
        );
      },
    );
  }

  Widget _bannerStato(bool chiusa, bool congelata) {
    final color = chiusa ? AppColors.textSecondary : AppColors.successInk;
    // Distinguere le due cose è il punto: una formazione ancora modificabile
    // e una congelata si assomigliano a schermo, ma solo una delle due è
    // quella che verrà valutata.
    final testo = chiusa
        ? 'Formazione chiusa · la deadline è scaduta, non è più modificabile.'
        : congelata
        ? 'Sola lettura. Modificabile dalla sezione Squadra finché la '
              'deadline è aperta.'
        : 'Questa è la tua formazione attuale: verrà congelata alla '
              'deadline. Fino ad allora puoi cambiarla dalla sezione Squadra.';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            chiusa ? Icons.lock_rounded : Icons.lock_open_rounded,
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(testo, style: TextStyle(color: color, fontSize: 13)),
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
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          if (ordine != null) ...[
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.border,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$ordine',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          // Con il ripiego sulle iniziali: un avatar che non carica non deve
          // arrivare a Crashlytics come arresto anomalo.
          PlayerAvatarCircle(
            avatarUrl: p?.avatarUrl ?? '',
            name: p?.nome ?? '',
            categoria: p?.categoria,
            radius: 18,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              p?.nome ?? id,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (p != null)
            Text(
              '${p.categoria}ª cat',
              style: TextStyle(color: AppColors.textDisabled, fontSize: 12),
            ),
        ],
      ),
    );
  }

  Widget _sezione(String t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      t,
      style: TextStyle(
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w900,
        fontSize: 14,
      ),
    ),
  );

  Widget _stato(IconData icona, String testo) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icona, size: 48, color: AppColors.textDisabled),
          const SizedBox(height: 12),
          Text(testo, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _Dati {
  const _Dati({
    required this.titolari,
    required this.panchina,
    required this.players,
    this.congelata = true,
  });

  final List<String> titolari;
  final List<String> panchina;
  final Map<String, PlayerModel> players;

  /// `true` se viene dallo snapshot immutabile della giornata; `false` se è
  /// la formazione corrente, che può ancora cambiare fino alla deadline.
  final bool congelata;
}
