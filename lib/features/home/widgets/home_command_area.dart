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

  @override
  Widget build(BuildContext context) {
    return FinestraBuilder(
      giornateStream: widget.giornateStream,
      statoBetaStream: widget.statoBetaStream,
      now: widget.now ?? DateTime.now,
      builder: (context, finestra) => FutureBuilder<GiornataScoreModel?>(
        future: _scoreFuture,
        builder: (context, snapshot) =>
            _componi(context, finestra, snapshot.data),
      ),
    );
  }

  Widget _componi(
    BuildContext context,
    FinestraSchieramento finestra,
    GiornataScoreModel? score,
  ) {
    if (widget.comandoOccupato) {
      return _next(finestra, NextMatchdayPresentation.banner);
    }
    final daPreparare = finestra.giornataTarget != null && finestra.aperta;
    if (daPreparare || score == null) {
      // Include l'attesa del punteggio: finché non si sa se un verdetto
      // esiste, il comando è la prossima giornata.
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
        _next(finestra, NextMatchdayPresentation.banner),
      ],
    );
  }
}
