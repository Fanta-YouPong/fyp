import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/giornata_score_model.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/models/stato_beta.dart';
import '../../../core/services/scores_repository.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/finestra_builder.dart';
import '../../bootstrap/app_prefetch.dart';
import '../../leaderboard/services/leaderboard_service.dart';
import '../../team/services/lineup_service.dart';
import 'home_reminder.dart';
import 'next_matchday_card.dart';
import 'verdetto_riga.dart';
import 'verdict_command_card.dart';

/// Gerarchia Home determinata dai dati della giornata. La scadenza imminente
/// prevale sempre sulla finestra dei risultati appena pubblicati.
enum _HomeMoment { scadenza, risultati, riepilogo }

/// La testa della Home: **la superficie di comando e ciò che la accompagna**.
///
/// Esiste come un widget solo perché la regola che governa questa zona è una
/// sola: *un blocco navy per schermata*. Chi lo occupa dipende dai dati — non
/// da come è scritta la pagina:
///
/// - **Rosa da completare** ([comandoOccupato]) ⇒ il comando è l'invito alla
///   rosa, montato sopra da `HomeReminder`; la prossima giornata qui scende a
///   striscia (audit UI del 15/10/2026, intervento 4).
/// - **Formazioni aperte** ⇒ il comando è **la prossima giornata**, con lo
///   stato della formazione e il conto alla rovescia; il verdetto della
///   giornata precedente, se c'è, scende a una riga sotto (intervento 9). Era
///   il contrario: la card grande parlava della giornata già giocata, e quella
///   da preparare era una striscia piccola che si poteva perfino chiudere.
/// - **Dopo la deadline, fino alla pubblicazione** ⇒ c'è un punteggio
///   calcolato e la finestra è chiusa: il comando torna al verdetto, e la
///   prossima giornata è un avviso sotto di esso.
/// - **Nessun punteggio** ⇒ il comando è la prossima giornata.
class HomeCommandArea extends StatefulWidget {
  const HomeCommandArea({
    super.key,
    required this.uid,
    required this.onOpenMatchday,
    required this.rosaCompleta,
    this.comandoOccupato = false,
    this.loadScore,
    this.loadPosizione,
    this.lineupStream,
    this.giornateStream,
    this.statoBetaStream,
    this.now,
    this.tickerStream,
    this.nextMatchday,
  });

  final String uid;

  /// Senza rosa non si schiera: la superficie di comando tiene il conto alla
  /// rovescia ma non offre l'azione. Vedi [NextMatchdayCard.rosaCompleta].
  final bool rosaCompleta;

  /// Il posto navy è già preso dall'invito alla rosa.
  final bool comandoOccupato;

  /// Apre la pagella della giornata mostrata dal verdetto.
  final ValueChanged<String> onOpenMatchday;

  final Future<GiornataScoreModel?> Function()? loadScore;

  /// Posizione nella classifica di una giornata (per id).
  final Future<int?> Function(String giornataId)? loadPosizione;

  /// Formazione salvata, iniettabile nei test.
  final Stream<FormazioneSalvata?>? lineupStream;

  /// Passati a [FinestraBuilder], che senza di essi legge da Firestore.
  final Stream<List<FantagiornataModel>>? giornateStream;
  final Stream<StatoBeta>? statoBetaStream;

  final DateTime Function()? now;
  final Stream<void>? tickerStream;

  /// Costruttore della prossima giornata nella presentazione decisa qui.
  /// Iniettabile perché i test vedano QUALE presentazione è stata scelta.
  final Widget Function(NextMatchdayPresentation)? nextMatchday;

  @override
  State<HomeCommandArea> createState() => _HomeCommandAreaState();
}

class _HomeCommandAreaState extends State<HomeCommandArea> {
  /// `late`: costruire i servizi tocca `FirebaseFirestore.instance`, che in un
  /// widget test non è inizializzato. Con i caricatori iniettati il ramo `??`
  /// non li raggiunge mai, quindi non devono nemmeno esistere.
  late final ScoresRepository _repo = ScoresRepository();
  late final LeaderboardService _classifica = LeaderboardService();
  late Future<GiornataScoreModel?> _scoreFuture;
  Future<int?>? _posizioneFuture;
  String? _posizioneGid;
  Timer? _layoutTimer;
  DateTime? _layoutRefreshAt;
  bool _haOsservatoTarget = false;
  String? _ultimoTargetGiornata;

  StreamSubscription<FormazioneSalvata?>? _lineupSub;
  FormazioneSalvata? _formazione;

  /// Se la formazione salvata è NOTA: `hasData` di uno StreamBuilder è falso
  /// anche quando arriva un `null` legittimo (il documento può non esistere).
  bool _formazioneNota = false;

  @override
  void initState() {
    super.initState();
    _scoreFuture = _loadScore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Formazione letta durante la schermata d'avvio: lo stato è già deciso
    // alla prima apertura invece di comparire un istante dopo. Appena lo
    // stream emette, vince lui.
    if (!_formazioneNota) {
      final precaricata = PrefetchScope.maybeOf(context)?.savedLineup;
      if (precaricata != null) {
        _formazione = precaricata;
        _formazioneNota = true;
      }
    }
    _ascoltaSeServe();
  }

  @override
  void didUpdateWidget(HomeCommandArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.loadScore != widget.loadScore) {
      _scoreFuture = _loadScore();
      _posizioneFuture = null;
    }
    if (oldWidget.uid != widget.uid ||
        !identical(oldWidget.lineupStream, widget.lineupStream)) {
      _lineupSub?.cancel();
      _lineupSub = null;
      _formazione = null;
      _formazioneNota = false;
    }
    _ascoltaSeServe();
  }

  /// Ascolta la formazione **solo quando può servire**: senza rosa completa
  /// non c'è nessuna formazione da schierare.
  void _ascoltaSeServe() {
    if (_lineupSub != null || !widget.rosaCompleta) return;
    _lineupSub =
        (widget.lineupStream ?? LineupService().savedLineupStream(widget.uid))
            .listen(
              (formazione) {
                if (!mounted) return;
                setState(() {
                  _formazione = formazione;
                  _formazioneNota = true;
                });
              },
              // Lettura fallita: si resta nel «non so», che non afferma nulla.
              onError: (Object _) {},
            );
  }

  @override
  void dispose() {
    _lineupSub?.cancel();
    _layoutTimer?.cancel();
    super.dispose();
  }

  /// La fonte unica delle letture punteggi è il repository.
  Future<GiornataScoreModel?> _loadScore() =>
      widget.loadScore?.call() ?? _repo.latestScore(widget.uid);

  Future<int?> _posizione(String gid) {
    if (_posizioneFuture != null && _posizioneGid == gid) {
      return _posizioneFuture!;
    }
    _posizioneGid = gid;
    return _posizioneFuture = () async {
      try {
        return await (widget.loadPosizione?.call(gid) ??
            _classifica.getRank(gid, widget.uid));
      } catch (_) {
        return null; // la riga resta, senza posizione
      }
    }();
  }

  Widget _next(
    FinestraSchieramento finestra,
    NextMatchdayPresentation presentazione,
  ) =>
      widget.nextMatchday?.call(presentazione) ??
      NextMatchdayCard(
        finestra: finestra,
        presentation: presentazione,
        rosaCompleta: widget.rosaCompleta,
        formazioneCompleta: formazioneCompleta(
          _formazione,
          nota: _formazioneNota,
        ),
        now: widget.now ?? DateTime.now,
        tickerStream: widget.tickerStream,
      );

  void _aggiornaScoreQuandoAvanza(FinestraSchieramento finestra) {
    final target = finestra.giornataTarget?.id;
    if (!_haOsservatoTarget) {
      _haOsservatoTarget = true;
      _ultimoTargetGiornata = target;
      return;
    }
    if (target == _ultimoTargetGiornata) return;
    _ultimoTargetGiornata = target;
    // La pubblicazione chiude la giornata corrente e fa avanzare il target.
    // Rileggiamo una sola volta il punteggio appena scritto, senza un listener
    // o polling aggiuntivo. I widget con loader iniettato restano deterministici.
    if (widget.loadScore != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _scoreFuture = _loadScore();
        _posizioneFuture = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return FinestraBuilder(
      giornateStream: widget.giornateStream,
      statoBetaStream: widget.statoBetaStream,
      builder: (context, finestra) {
        _aggiornaScoreQuandoAvanza(finestra);
        return FutureBuilder<GiornataScoreModel?>(
          future: _scoreFuture,
          builder: (context, snapshot) => _componi(
            context,
            finestra,
            snapshot.data,
            scoreConosciuto:
                snapshot.connectionState != ConnectionState.waiting,
          ),
        );
      },
    );
  }

  void _programmaAggiornamento(
    FinestraSchieramento finestra,
    GiornataScoreModel? score,
    DateTime now,
  ) {
    final soglie = <DateTime>[];
    final termine = finestra.termine;
    if (termine != null && termine.isAfter(now)) {
      final soglia = termine.difference(now) > const Duration(hours: 24)
          ? termine.subtract(const Duration(hours: 24))
          : termine;
      if (soglia.isAfter(now)) soglie.add(soglia);
    }
    final calcolatoAt = score?.calcolatoAt;
    if (calcolatoAt != null) {
      final fineRisultati = calcolatoAt.add(const Duration(hours: 36));
      if (fineRisultati.isAfter(now)) soglie.add(fineRisultati);
    }
    soglie.sort();
    final prossima = soglie.isEmpty ? null : soglie.first;
    if (prossima == _layoutRefreshAt) return;
    _layoutTimer?.cancel();
    _layoutTimer = null;
    _layoutRefreshAt = prossima;
    if (prossima == null) return;
    _layoutTimer = Timer(prossima.difference(now), () {
      _layoutTimer = null;
      _layoutRefreshAt = null;
      if (mounted) setState(() {});
    });
  }

  _HomeMoment _momento(
    FinestraSchieramento finestra,
    GiornataScoreModel? score,
    DateTime now, {
    required bool scoreConosciuto,
  }) {
    final termine = finestra.termine;
    // Priorità esplicita: la scadenza entro 24 ore vince sui risultati.
    if (termine != null &&
        termine.isAfter(now) &&
        termine.difference(now) <= const Duration(hours: 24)) {
      return _HomeMoment.scadenza;
    }
    // Durante il caricamento iniziale non fingiamo che non esistano
    // giornate precedenti; la scelta diventa definitiva alla prima risposta.
    if (!scoreConosciuto) return _HomeMoment.riepilogo;
    // Nessuna giornata precedente calcolata: la prossima è il dato utile.
    if (score == null) return _HomeMoment.scadenza;
    if (finestra.motivo == MotivoFinestraSchieramento.attesaCalcolo) {
      return _HomeMoment.risultati;
    }
    final calcolatoAt = score.calcolatoAt;
    if (calcolatoAt != null &&
        !now.isBefore(calcolatoAt) &&
        now.difference(calcolatoAt) <= const Duration(hours: 36)) {
      return _HomeMoment.risultati;
    }
    return _HomeMoment.riepilogo;
  }

  Widget _componi(
    BuildContext context,
    FinestraSchieramento finestra,
    GiornataScoreModel? score, {
    required bool scoreConosciuto,
  }) {
    final now = widget.now?.call() ?? DateTime.now();
    _programmaAggiornamento(finestra, score, now);
    final momento = _momento(
      finestra,
      score,
      now,
      scoreConosciuto: scoreConosciuto,
    );
    if (widget.comandoOccupato) {
      return _next(finestra, NextMatchdayPresentation.banner);
    }
    if (momento == _HomeMoment.scadenza) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _next(finestra, NextMatchdayPresentation.command),
          if (score != null) ...[
            const SizedBox(height: AppSpacing.md),
            FutureBuilder<int?>(
              future: _posizione(score.giornataId),
              builder: (context, posizione) => VerdettoRiga(
                score: score,
                posizione: posizione.data,
                onOpen: () => widget.onOpenMatchday(score.giornataId),
              ),
            ),
          ],
        ],
      );
    }
    if (momento == _HomeMoment.risultati && score != null) {
      // Finestra di calcolo o risultati pubblicati da meno di 36 ore:
      // il punteggio guida, la prossima giornata resta sotto.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          VerdictCommandCard(
            score: score,
            now: widget.now,
            onOpen: () => widget.onOpenMatchday(score.giornataId),
          ),
          const SizedBox(height: AppSpacing.md),
          _next(finestra, NextMatchdayPresentation.compact),
        ],
      );
    }
    // Riepilogo stabile: prossima scadenza in una riga, poi il punteggio
    // recente in forma compatta. Rank e totale restano nelle metriche comuni.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _next(finestra, NextMatchdayPresentation.compact),
        if (score != null) ...[
          const SizedBox(height: AppSpacing.md),
          VerdettoRiga(
            score: score,
            onOpen: () => widget.onOpenMatchday(score.giornataId),
          ),
        ],
      ],
    );
  }
}
