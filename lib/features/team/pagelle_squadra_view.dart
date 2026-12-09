import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/constants/fyp_rules.dart';
import '../../core/models/fantagiornata_model.dart';
import '../../core/models/giornata_score_model.dart';
import '../../core/models/player_model.dart';
import '../../core/services/players_query.dart';
import '../../core/services/pronostici_service.dart';
import '../../core/services/scores_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/score_format.dart';
import '../../core/widgets/app_filter_chip.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/section_header.dart';
import '../scores/pagelle_logic.dart';
import '../scores/widgets/giornata_score_summary.dart';
import '../scores/widgets/pagella_widgets.dart';
import '../scores/widgets/pronostici_score_view.dart';
import 'services/lineup_service.dart';
import 'widgets/stato_vuoto_scorrevole.dart';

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

  // #50.3 — `giornate` puo' essere vuota: prima della prima giornata
  // calcolata, e ogni volta che la lettura delle giornate torna a mani vuote.
  // `giornate.last` lanciava «Bad state: No element» al primo build.
  late String? _gid =
      widget.selectedGid ??
      (widget.giornate.isEmpty ? null : widget.giornate.last.id);
  late Future<_Riepilogo>? _future = _gid == null ? null : _carica(_gid!);
  Future<double?>? _macrobonus;
  final _testiTorneo = <(String, DateTime?), Future<Map<String, String>>>{};

  FantagiornataModel? _giornata(String gid) =>
      widget.giornate.where((giornata) => giornata.id == gid).firstOrNull;

  bool _dettaglioTorneoPubblicato(
    FantagiornataModel? giornata,
    GiornataScoreModel score,
  ) {
    if (statoPunteggioDa(score, giornata) == StatoPunteggio.provvisorio) {
      return false;
    }
    return giornata?.statoPipeline == null ||
        giornata?.pubblicataAt != null ||
        score.calcoloEseguitoAt == null;
  }

  @override
  void didUpdateWidget(covariant PagelleSquadraView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selectedGid = widget.selectedGid;
    if (selectedGid != null && selectedGid != _gid) {
      _gid = selectedGid;
      _future = _carica(selectedGid);
      return;
    }
    // #50.3 — senza `selectedGid` il default e' l'ultima giornata calcolata.
    // Se l'elenco arriva DOPO il primo build (era vuoto, ora no) la vista
    // deve uscire dallo stato vuoto: prima ci restava per sempre, perche'
    // `_gid` si calcolava una volta sola.
    if (selectedGid == null && _gid == null && widget.giornate.isNotEmpty) {
      final ultima = widget.giornate.last.id;
      _gid = ultima;
      _future = _carica(ultima);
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
    // GIORNATA A PRONOSTICI (TP-001): non c'e' nessuna formazione da leggere
    // e nessun voto-atleta da mostrare. Cercare lo snapshot qui produrrebbe
    // «Formazione storica non disponibile» — vero, e completamente fuorviante
    // per una giornata che non ne ha mai avuta una.
    if (score.aPronostici) return _Riepilogo.torneo(score);
    if (score.ufficio) return _Riepilogo.ufficio(score);

    final snapshot = await _dataSource.snapshotLineup(widget.uid, gid);
    if (snapshot == null ||
        snapshot.titolari.length != FypRules.totalTitolari ||
        snapshot.panchina.length > FypRules.maxPanchina) {
      return _Riepilogo.snapshotMancante(score);
    }
    final snapshotIds = [...snapshot.titolari, ...snapshot.panchina];
    final idsUnici = snapshotIds.toSet();
    final slotCompleti = snapshot.titolari.every(
      (id) =>
          score.dettaglio.where((slot) => slot.titolareId == id).length == 1,
    );
    final subentriCoerenti = score.dettaglio
        .where((slot) => slot.sostituito)
        .every((slot) => snapshot.panchina.contains(slot.playerId));
    if (idsUnici.length != snapshotIds.length ||
        !slotCompleti ||
        !subentriCoerenti) {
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
    final stato = statoPunteggioDa(score, _giornata(gid));
    final voti = stato == StatoPunteggio.provvisorio
        ? const <String, double?>{}
        : await _dataSource.votiResults(gid, idsInformativi);

    return _Riepilogo(
      score: score,
      players: players,
      titolari: titolari,
      panchina: panchina,
      votiInformativi: voti,
    );
  }

  Widget _riepilogo(GiornataScoreModel score, {bool showTotal = false}) {
    final stato = statoPunteggioDa(score, _giornata(score.giornataId));
    final sorgente = _dataSource;
    return GiornataScoreSummary(
      score: score,
      stato: stato,
      macrobonus:
          stato != StatoPunteggio.provvisorio &&
              sorgente is _FirebasePagelleSquadraDataSource
          ? _macrobonus ??= sorgente._scores.macrobonusInClassifica(widget.uid)
          : null,
      showTotal: showTotal,
    );
  }

  @override
  Widget build(BuildContext context) {
    final gid = _gid;
    final future = _future;
    if (gid == null || future == null) {
      return _stato(
        Icons.hourglass_empty,
        'Nessuna giornata calcolata.\n'
        'Le pagelle compaiono dopo il calcolo della prima giornata.',
      );
    }
    return Column(
      children: [
        if (widget.showSelector) _selettoreGiornata(),
        Expanded(
          child: FutureBuilder<_Riepilogo>(
            future: future,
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
                    onPressed: () => setState(() => _future = _carica(gid)),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Riprova'),
                  ),
                );
              }
              final r = snap.data!;
              if (r.vuoto) {
                if (_giornata(gid)?.stato == StatoGiornata.chiusa) {
                  return _stato(
                    Icons.hourglass_empty,
                    'Il motore non ha ancora calcolato questa giornata.',
                    azione: TextButton.icon(
                      onPressed: () => setState(() => _future = _carica(gid)),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Riprova'),
                    ),
                  );
                }
                return _stato(
                  Icons.hourglass_empty,
                  'Nessun voto per questa giornata.',
                );
              }
              if (r.snapshotMancante) {
                return ListView(
                  padding: const EdgeInsets.all(AppLayout.pagePadding),
                  children: [
                    _riepilogo(r.score!, showTotal: true),
                    const SizedBox(height: AppSpacing.lg),
                    const EmptyState(
                      icon: Icons.history_toggle_off_rounded,
                      title: 'Formazione storica non disponibile.',
                    ),
                  ],
                );
              }
              if (r.torneo) {
                final score = r.score!;
                final giornata = _giornata(gid);
                final pubblicato = _dettaglioTorneoPubblicato(giornata, score);
                final mostraDettaglio =
                    pubblicato &&
                    !score.ufficio &&
                    score.pronostici?.base != null &&
                    score.pronostici!.dettaglio.isNotEmpty;
                return PronosticiScoreView(
                  key: ValueKey((widget.uid, gid)),
                  score: score,
                  header: _riepilogo(score),
                  mostraDettaglio: pubblicato,
                  testiDomande:
                      mostraDettaglio &&
                          _dataSource is _FirebasePagelleSquadraDataSource
                      ? _testiTorneo.putIfAbsent((
                          gid,
                          giornata?.pubblicataAt,
                        ), () => PronosticiService().testiDomande(gid))
                      : null,
                );
              }
              if (r.score!.ufficio) {
                return UfficioView(
                  punteggio: r.score!.punteggioFinale,
                  motivo: r.score!.ufficioMotivo,
                  header: _riepilogo(r.score!),
                );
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
      // Alta quanto le chip, non 60 fissi: col testo grande le chip non ci
      // stavano. Pastiglie limitate a 1,5x, come le chip della formazione.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.5,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppLayout.pagePadding,
            vertical: AppSpacing.sm,
          ),
          child: Row(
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
      ),
    );
  }

  Widget _contenuto(_Riepilogo r) {
    final score = r.score!;
    final ordineTitolari = r.titolari;
    final subentrati = score.dettaglio
        .where((d) => d.sostituito)
        .map((d) => d.playerId)
        .toSet();
    final votiSubentrati = {
      for (final d in score.dettaglio.where((d) => d.sostituito))
        d.playerId: d.votoFinale,
    };
    // IL TOTALE STA IN FONDO, NON IN CIMA.
    //
    // Era la prima card della lista: usciva dallo schermo al primo scroll,
    // proprio mentre si leggono gli undici voti che lo compongono. Nel design
    // e' la barra fissa in fondo — «TOTALE GIORNATA», con la scomposizione in
    // slot accanto — e resta a schermo per tutta la scorsa.
    return Column(
      children: [
        Expanded(
          child: _lista(score, ordineTitolari, r, subentrati, votiSubentrati),
        ),
        _barraTotale(score),
      ],
    );
  }

  Widget _lista(
    GiornataScoreModel score,
    List<String> ordineTitolari,
    _Riepilogo r,
    Set<String> subentrati,
    Map<String, double> votiSubentrati,
  ) {
    // Slot titolari nell'ordine dello snapshot.
    final slotPerTitolare = {for (final d in score.dettaglio) d.titolareId: d};
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.lg,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      children: [
        _riepilogo(score),
        const SizedBox(height: AppSpacing.lg),
        _schedaSostituzioni(score, r),
        const SizedBox(height: AppSpacing.lg),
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
                nota: subentrati.contains(r.panchina[i])
                    ? 'Subentrato'
                    : motivoPanchina(score.motiviPanchina[r.panchina[i]]),
                mostraVoto:
                    votiSubentrati.containsKey(r.panchina[i]) ||
                    r.votiInformativi.containsKey(r.panchina[i]),
                onPlayerTap: widget.onPlayerTap,
              ),
        ],
      ],
    );
  }

  Widget _schedaSostituzioni(GiornataScoreModel score, _Riepilogo r) {
    final provvisorio =
        statoPunteggioDa(score, _giornata(score.giornataId)) ==
        StatoPunteggio.provvisorio;
    final slotScoperti = score.dettaglio.where(
      (s) => s.sostituito || s.votoPolitico,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: provvisorio
              ? 'Sostituzioni previste'
              : 'Sostituzioni effettuate',
        ),
        if (slotScoperti.isEmpty)
          const Text('Tutti i titolari hanno un voto utile.'),
        for (final slot in slotScoperti)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(_descriviSubentro(slot, r)),
          ),
        if (slotScoperti.isNotEmpty)
          Text(
            'Entra la prima riserva con un voto utile dello stesso blocco '
            '(1ª–2ª o 3ª–4ª categoria), seguendo l’ordine di panchina. '
            'Ogni riserva può entrare una sola volta.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  String _descriviSubentro(ScoreDetail slot, _Riepilogo r) {
    final titolare = r.players[slot.titolareId]?.nome ?? 'Titolare';
    if (slot.votoPolitico) {
      return '$titolare · S.V. · Nessuna riserva idonea, '
          'voto politico ${formattaPunti(slot.votoFinale)}';
    }
    final subentrante = r.players[slot.playerId]?.nome ?? 'Riserva';
    final posizione = r.panchina.indexOf(slot.playerId);
    final riserva = posizione < 0 ? 'Riserva' : 'Riserva ${posizione + 1}';
    return '$titolare · S.V. · $riserva: $subentrante';
  }

  /// Barra del totale di giornata: **una delle tre fasce fisse**.
  ///
  /// Il numero e' quello piu' grande della schermata (46, Archivo tabulare) e
  /// accanto c'e' la sua scomposizione in slot — quanti titolari, quante
  /// sostituzioni, quanti voti politici — perche' un totale senza il conto di
  /// cio' che lo compone e' un numero che si puo' solo credere.
  ///
  /// Era una card `brandBlue` in cima alla lista: una TERZA superficie scura
  /// con un terzo valore di blu (qui `brandBlue`, `brandBlue` nel selettore
  /// del Mercato, `brandDark` nel componente condiviso), e il numero scritto
  /// col punto decimale.
  Widget _barraTotale(GiornataScoreModel score) {
    final slot = score.dettaglio.length;
    final sostituzioni = score.dettaglio.where((d) => d.sostituito).length;
    final politici = score.dettaglio.where((d) => d.votoPolitico).length;
    final parti = <String>[
      '$slot ${slot == 1 ? 'slot' : 'slot'}',
      if (sostituzioni > 0)
        '$sostituzioni ${sostituzioni == 1 ? 'sostituzione' : 'sostituzioni'}',
      if (politici > 0)
        '$politici ${politici == 1 ? 'voto politico' : 'voti politici'}',
    ];
    final etichette = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          statoPunteggioDa(score, _giornata(score.giornataId)) ==
                  StatoPunteggio.provvisorio
              ? 'TOTALE PROVVISORIO'
              : 'TOTALE GIORNATA',
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: AppColors.textTertiary),
        ),
        const SizedBox(height: 2),
        Text(
          parti.join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
        ),
      ],
    );
    // Il numero piu' grande della schermata: oltre 1,5x non si legge meglio,
    // spinge solo fuori la scomposizione accanto.
    final totale = MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: Text(
        formattaPunti(score.punteggioFinale),
        style: AppNumeric.score,
      ),
    );
    // Sopra il 130% etichette e totale non stanno su una riga: il totale va
    // sotto, a destra, invece di schiacciare le etichette.
    final testoGrande = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppLayout.pagePadding,
            vertical: 14,
          ),
          child: testoGrande
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    etichette,
                    Align(alignment: Alignment.centerRight, child: totale),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: etichette),
                    const SizedBox(width: AppSpacing.md),
                    totale,
                  ],
                ),
        ),
      ),
    );
  }

  Widget _titoloSezione(String t, int quanti) =>
      SectionHeader(title: t, count: '$quanti');

  /// Scorrevole: al 200% icona, frase e «Riprova» non entrano sotto il
  /// selettore di sezione.
  Widget _stato(IconData icona, String testo, {Widget? azione}) =>
      StatoVuotoScorrevole(
        child: EmptyState(icon: icona, title: testo, action: azione),
      );
}

class _Riepilogo {
  const _Riepilogo({
    required this.score,
    required this.players,
    required this.titolari,
    required this.panchina,
    required this.votiInformativi,
  }) : snapshotMancante = false,
       vuoto = false,
       torneo = false;

  const _Riepilogo.vuoto()
    : score = null,
      players = const {},
      titolari = const [],
      panchina = const [],
      votiInformativi = const {},
      snapshotMancante = false,
      vuoto = true,
      torneo = false;

  _Riepilogo.snapshotMancante(GiornataScoreModel s)
    : score = s,
      players = const {},
      titolari = const [],
      panchina = const [],
      votiInformativi = const {},
      snapshotMancante = true,
      vuoto = false,
      torneo = false;

  _Riepilogo.ufficio(GiornataScoreModel s)
    : score = s,
      players = const {},
      titolari = const [],
      panchina = const [],
      votiInformativi = const {},
      snapshotMancante = false,
      vuoto = false,
      torneo = false;

  _Riepilogo.torneo(GiornataScoreModel s)
    : score = s,
      players = const {},
      titolari = const [],
      panchina = const [],
      votiInformativi = const {},
      snapshotMancante = false,
      vuoto = false,
      torneo = true;

  final GiornataScoreModel? score;
  final Map<String, PlayerModel> players;
  final List<String> titolari;
  final List<String> panchina;
  final Map<String, double?> votiInformativi;
  final bool snapshotMancante;
  final bool vuoto;

  /// La giornata si e' giocata a pronostici: il dettaglio e' la scomposizione
  /// della scheda, non l'elenco degli undici slot.
  final bool torneo;
}
