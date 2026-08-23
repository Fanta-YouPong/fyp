import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/constants/fyp_rules.dart';
import '../../core/models/fantagiornata_model.dart';
import '../../core/models/giornata_score_model.dart';
import '../../core/models/player_model.dart';
import '../../core/services/players_query.dart';
import '../../core/services/scores_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/score_format.dart';
import '../../core/widgets/app_filter_chip.dart';
import '../../core/widgets/command_surface.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/section_header.dart';
import '../scores/pagelle_logic.dart';
import '../scores/widgets/pagella_widgets.dart';
import 'services/lineup_service.dart';

abstract interface class PagelleSquadraDataSource {
  Future<GiornataScoreModel?> scoreFor(String uid, String gid);
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
    String uid,
    String gid,
  );
  Future<List<PlayerModel>> getPlayersByIds(List<String> playerIds);
  Future<Map<String, double?>> votiResults(String gid, List<String> playerIds);
}

class _FirebasePagelleSquadraDataSource implements PagelleSquadraDataSource {
  final ScoresRepository _scores = ScoresRepository();
  final LineupService _lineup = LineupService();

  @override
  Future<GiornataScoreModel?> scoreFor(String uid, String gid) =>
      _scores.scoreFor(uid, gid);

  @override
  Future<List<PlayerModel>> getPlayersByIds(List<String> playerIds) =>
      fetchPlayersByIds(FirebaseFirestore.instance, playerIds);

  @override
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
    String uid,
    String gid,
  ) => _lineup.snapshotLineup(uid, gid);

  @override
  Future<Map<String, double?>> votiResults(
    String gid,
    List<String> playerIds,
  ) => _scores.votiResults(gid, playerIds);
}

/// Riepilogo voti della propria squadra per la giornata selezionata
/// (sezione "Pagelle" della pagina Squadra). Default: ultima giornata
/// calcolata; il selettore consente le precedenti. Caso d'ufficio ⇒
/// schermata "Formazione non inserita" + card 44, senza giocatori.
class PagelleSquadraView extends StatefulWidget {
  const PagelleSquadraView({
    super.key,
    required this.uid,
    required this.giornate,
    this.selectedGid,
    this.showSelector = true,
    this.dataSource,
    this.onPlayerTap,
  });

  final String uid;

  /// Giornate calcolate (ordine crescente); l'ultima è il default.
  final List<FantagiornataModel> giornate;
  final String? selectedGid;
  final bool showSelector;
  final PagelleSquadraDataSource? dataSource;
  final ValueChanged<PlayerModel>? onPlayerTap;

  @override
  State<PagelleSquadraView> createState() => _PagelleSquadraViewState();
}

class _PagelleSquadraViewState extends State<PagelleSquadraView> {
  late final PagelleSquadraDataSource _dataSource =
      widget.dataSource ?? _FirebasePagelleSquadraDataSource();

  late String _gid = widget.selectedGid ?? widget.giornate.last.id;
  late Future<_Riepilogo> _future = _carica(_gid);

  @override
  void didUpdateWidget(covariant PagelleSquadraView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selectedGid = widget.selectedGid;
    if (selectedGid != null && selectedGid != _gid) {
      _gid = selectedGid;
      _future = _carica(_gid);
    }
  }

  void _cambiaGiornata(String gid) {
    if (gid == _gid) return;
    setState(() {
      _gid = gid;
      _future = _carica(gid);
    });
  }

  Future<_Riepilogo> _carica(String gid) async {
    final score = await _dataSource.scoreFor(widget.uid, gid);
    if (score == null) return const _Riepilogo.vuoto();
    if (score.ufficio) return _Riepilogo.ufficio(score);

    final snapshot = await _dataSource.snapshotLineup(widget.uid, gid);
    if (snapshot == null ||
        snapshot.titolari.length != FypRules.totalTitolari ||
        snapshot.panchina.length != FypRules.maxPanchina) {
      return _Riepilogo.snapshotMancante(score);
    }
    final snapshotIds = [...snapshot.titolari, ...snapshot.panchina];
    final idsUnici = snapshotIds.toSet();
    final slotCompleti = snapshot.titolari.every(
      (id) =>
          score.dettaglio.where((slot) => slot.titolareId == id).length == 1,
    );
    if (idsUnici.length != snapshotIds.length || !slotCompleti) {
      return _Riepilogo.snapshotMancante(score);
    }
    final referencedIds = idsUnici.toList(growable: false);
    final referencedPlayers = await _dataSource.getPlayersByIds(referencedIds);
    final players = {for (final p in referencedPlayers) p.id: p};
    final titolari = snapshot.titolari;
    final panchina = snapshot.panchina;
    if (![...titolari, ...panchina].every(players.containsKey)) {
      return _Riepilogo.snapshotMancante(score);
    }

    // Voti pubblici per chi non ha uno slot titolare (panchina).
    final conSlot = score.dettaglio.map((d) => d.playerId).toSet();
    final idsInformativi = panchina
        .where((id) => !conSlot.contains(id))
        .toList();
    final voti = await _dataSource.votiResults(gid, idsInformativi);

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
        if (widget.showSelector) _selettoreGiornata(),
        Expanded(
          child: FutureBuilder<_Riepilogo>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.brandBlue),
                );
              }
              if (snap.hasError) {
                return _stato(
                  Icons.wifi_off,
                  'Impossibile caricare le pagelle.\n'
                  'Controlla la connessione e riprova.',
                  azione: TextButton.icon(
                    onPressed: () => setState(() => _future = _carica(_gid)),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Riprova'),
                  ),
                );
              }
              final r = snap.data!;
              if (r.vuoto) {
                return _stato(
                  Icons.hourglass_empty,
                  'Nessun voto per questa giornata.',
                );
              }
              if (r.snapshotMancante) {
                return _stato(
                  Icons.history_toggle_off_rounded,
                  'Formazione storica non disponibile.',
                );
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
    // `AppFilterChip`, la chip condivisa dell'app: era una `ChoiceChip` grezza
    // con un fondo derivato per alpha e uno stile scritto a mano, mentre la
    // scheda Rosa della stessa feature usava gia' quella condivisa.
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: SizedBox(
        height: 60,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppLayout.pagePadding,
            vertical: AppSpacing.sm,
          ),
          children: [
            for (var i = 0; i < giornate.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: AppFilterChip(
                  label:
                      etichettaGiornata(giornate[i].id) +
                      (i == 0 ? ' · ultima' : ''),
                  selected: giornate[i].id == _gid,
                  onTap: () => _cambiaGiornata(giornate[i].id),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _contenuto(_Riepilogo r) {
    final score = r.score!;
    // Slot titolari nell'ordine dello snapshot.
    final slotPerTitolare = {for (final d in score.dettaglio) d.titolareId: d};
    final ordineTitolari = r.titolari;
    final subentrati = score.dettaglio
        .where((d) => d.sostituito)
        .map((d) => d.playerId)
        .toSet();
    final votiSubentrati = {
      for (final d in score.dettaglio.where((d) => d.sostituito))
        d.playerId: d.votoFinale,
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.lg,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      children: [
        _cardTotale(score),
        const SizedBox(height: AppSpacing.md),
        _titoloSezione('Titolari', ordineTitolari.length),
        for (final tid in ordineTitolari)
          if (slotPerTitolare[tid] != null)
            PagellaSlotCard(
              slot: slotPerTitolare[tid]!,
              players: r.players,
              onPlayerTap: widget.onPlayerTap,
            ),
        if (r.panchina.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _titoloSezione('Panchina', r.panchina.length),
          for (var i = 0; i < r.panchina.length; i++)
            if (r.players[r.panchina[i]] != null)
              PagellaRosterRow(
                player: r.players[r.panchina[i]]!,
                ruolo: RuoloPagella.panchina,
                voto:
                    votiSubentrati[r.panchina[i]] ??
                    r.votiInformativi[r.panchina[i]],
                order: i + 1,
                nota: subentrati.contains(r.panchina[i]) ? 'Subentrato' : null,
                onPlayerTap: widget.onPlayerTap,
              ),
        ],
      ],
    );
  }

  /// Totale della giornata sulla **superficie di comando**.
  ///
  /// Era una terza superficie scura con un terzo valore (`brandBlue` qui,
  /// `brandBlue` nel selettore, `brandDark` nel componente condiviso): stesso
  /// ruolo, tre navy. Ora e' l'unico blocco scuro della schermata, il numero e'
  /// nello slot del totale di giornata (46, Archivo tabulare) e si scrive
  /// all'italiana.
  Widget _cardTotale(GiornataScoreModel score) {
    return CommandSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const CommandLabel('Totale giornata'),
          const SizedBox(height: 2),
          Text(
            formattaPunti(score.punteggioFinale),
            style: AppNumeric.score.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _titoloSezione(String t, int quanti) =>
      SectionHeader(title: t, count: '$quanti');

  Widget _stato(IconData icona, String testo, {Widget? azione}) =>
      EmptyState(icon: icona, title: testo, action: azione);
}

class _Riepilogo {
  const _Riepilogo({
    required this.score,
    required this.players,
    required this.titolari,
    required this.panchina,
    required this.votiInformativi,
  }) : snapshotMancante = false,
       vuoto = false;

  const _Riepilogo.vuoto()
    : score = null,
      players = const {},
      titolari = const [],
      panchina = const [],
      votiInformativi = const {},
      snapshotMancante = false,
      vuoto = true;

  _Riepilogo.snapshotMancante(GiornataScoreModel s)
    : score = s,
      players = const {},
      titolari = const [],
      panchina = const [],
      votiInformativi = const {},
      snapshotMancante = true,
      vuoto = false;

  _Riepilogo.ufficio(GiornataScoreModel s)
    : score = s,
      players = const {},
      titolari = const [],
      panchina = const [],
      votiInformativi = const {},
      snapshotMancante = false,
      vuoto = false;

  final GiornataScoreModel? score;
  final Map<String, PlayerModel> players;
  final List<String> titolari;
  final List<String> panchina;
  final Map<String, double?> votiInformativi;
  final bool snapshotMancante;
  final bool vuoto;
}
