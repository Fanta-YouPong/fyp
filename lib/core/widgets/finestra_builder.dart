import 'dart:async';
import 'package:flutter/material.dart';
import '../../features/bootstrap/app_prefetch.dart';
import '../models/aperture_personali.dart';
import '../models/fantagiornata_model.dart';
import '../models/schieramento_window.dart';
import '../models/stato_beta.dart';
import '../services/aperture_personali_service.dart';
import '../services/season_service.dart';

/// Ricalcola la [FinestraSchieramento] quando cambia il calendario, quando
/// cambiano i controlli beta, O quando passa il tempo (tick al minuto: il
/// termine è una soglia temporale, non un evento del database).
///
/// Prima del primo snapshot e su errore resta chiusa.
///
/// I controlli beta arrivano in tempo reale da `config/statoBeta`: se un
/// amministratore chiude la formazione mentre l'utente ha la pagina aperta,
/// questa si aggiorna da sola e i comandi si disattivano, senza attendere un
/// riavvio dell'app. Vale anche al contrario, in riapertura.
class FinestraBuilder extends StatefulWidget {
  final Widget Function(BuildContext context, FinestraSchieramento finestra)
  builder;
  final Stream<List<FantagiornataModel>>? giornateStream;

  /// Stream della proiezione pubblica dei controlli beta. Iniettabile nei
  /// test; in produzione arriva da [SeasonService].
  final Stream<StatoBeta>? statoBetaStream;

  /// Aperture per utente (deadline personale, formazione ristretta).
  /// Iniettabile nei test; in produzione arriva da [AperturePersonaliService].
  final Stream<AperturePersonali>? apertureStream;
  final DateTime Function() now;

  const FinestraBuilder({
    super.key,
    required this.builder,
    this.giornateStream,
    this.statoBetaStream,
    this.apertureStream,
    this.now = DateTime.now,
  });

  @override
  State<FinestraBuilder> createState() => _FinestraBuilderState();
}

class _FinestraBuilderState extends State<FinestraBuilder> {
  StreamSubscription<List<FantagiornataModel>>? _sub;
  StreamSubscription<StatoBeta>? _betaSub;
  StreamSubscription<AperturePersonali>? _apertureSub;
  AperturePersonali _aperture = AperturePersonali.assente;
  Timer? _tick;
  Timer? _deadlineRefresh;
  List<FantagiornataModel> _giornate = const [];
  StatoBeta _beta = StatoBeta.assente;
  bool _calendarReady = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Calendario letto durante la schermata d'avvio. Senza questo innesto la
    // card della prossima giornata mostrerebbe per un istante "Calendario in
    // arrivo. Nessuna giornata in programma": un messaggio sbagliato, non un
    // semplice stato di attesa.
    //
    // La guardia è `_calendarReady`, NON «l'ho già fatto una volta». Da quando
    // il precaricamento non trattiene più l'avvio, i suoi dati possono arrivare
    // DOPO il montaggio di questa schermata: con l'innesto una volta sola si
    // leggeva un `PrefetchScope` ancora vuoto, lo si dava per fatto, e la card
    // restava sul messaggio sbagliato fino al primo snapshot di Firestore.
    // Così invece si innesta appena il dato c'è, e non si sovrascrive mai un
    // calendario già arrivato dallo stream.
    if (_calendarReady) return;
    final prefetched = PrefetchScope.maybeOf(context)?.giornate;
    if (prefetched != null && prefetched.isNotEmpty) {
      _giornate = prefetched;
      // Il calendario prefetchato È il calendario: senza alzare anche questo
      // flag il render resterebbe bloccato sull'attesa (vedi build) e
      // l'innesto non servirebbe a nulla.
      _calendarReady = true;
    }
  }

  @override
  void initState() {
    super.initState();
    _sub = (widget.giornateStream ?? SeasonService().giornateStream).listen(
      (giornate) {
        if (mounted) {
          setState(() {
            _giornate = giornate;
            _calendarReady = true;
          });
          _scheduleDeadlineRefresh();
        }
      },
      onError: (_) {
        if (mounted) {
          _deadlineRefresh?.cancel();
          setState(() => _calendarReady = false);
        }
      },
    );
    _betaSub = (widget.statoBetaStream ?? SeasonService().statoBetaStream)
        .listen(
          (stato) {
            if (mounted) {
              setState(() => _beta = stato);
              _scheduleDeadlineRefresh();
            }
          },
          // La proiezione è informativa: se non arriva si prosegue senza
          // override, perché il permesso reale lo concede comunque il server.
          onError: (_) {
            if (mounted) setState(() => _beta = StatoBeta.assente);
          },
        );
    _apertureSub = (widget.apertureStream ?? AperturePersonaliService().stream)
        .listen(
          (a) {
            if (mounted) {
              setState(() => _aperture = a);
              _scheduleDeadlineRefresh();
            }
          },
          onError: (_) {
            if (mounted) setState(() => _aperture = AperturePersonali.assente);
          },
        );
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
        _scheduleDeadlineRefresh();
      }
    });
  }

  /// Modalità da applicare, ignorando un override già scaduto: il server la
  /// rimuoverà al tick successivo, ma mostrare un vincolo finito sarebbe
  /// solo confusione.
  BetaMode get _modo {
    if (!_beta.disponibile || _beta.scaduto(widget.now())) {
      return BetaMode.automatic;
    }
    return _beta.lineupMode;
  }

  void _scheduleDeadlineRefresh() {
    _deadlineRefresh?.cancel();
    if (!_calendarReady) return;

    final now = widget.now();
    final finestra = _calcola(now);
    // Due soglie, non una: la finestra si chiude al termine ma si apre
    // all'apertura, e anche l'apertura merita di essere colta all'istante
    // invece che al tick del minuto successivo.
    final soglia = finestra.aperta
        ? finestra.termine
        : finestra.motivo == MotivoFinestraSchieramento.nonAncoraAperta
        ? finestra.apertura
        : finestra.motivo == MotivoFinestraSchieramento.attesaCalcolo
        ? finestra.giornataTarget?.dataFine?.add(
            const Duration(milliseconds: 1),
          )
        : null;
    if (soglia == null) return;

    final delay = soglia.difference(now);
    if (delay <= Duration.zero) return;
    _deadlineRefresh = Timer(delay, () {
      if (!mounted) return;
      setState(() {});
      _scheduleDeadlineRefresh();
    });
  }

  /// Finestra con gli override applicati. Punto unico: il builder e il
  /// timer della deadline devono vedere lo stesso esito.
  ///
  /// Le aperture per utente vengono dopo, come in `saveLineup`: una deadline
  /// personale riapre la giornata, una formazione ristretta la chiude a chi
  /// non è ammesso.
  FinestraSchieramento _calcola(DateTime now) =>
      _aperture.applicaAllaFormazione(
        finestraSchieramento(
          _giornate,
          now,
          mode: _modo,
          giornataForzataId: _beta.targetGiornataId,
        ),
        _giornate,
        now,
      );

  @override
  void dispose() {
    _sub?.cancel();
    _betaSub?.cancel();
    _apertureSub?.cancel();
    _tick?.cancel();
    _deadlineRefresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finestra = _calendarReady
        ? _calcola(widget.now())
        : const FinestraSchieramento(
            aperta: false,
            motivo: MotivoFinestraSchieramento.indisponibile,
          );
    return widget.builder(context, finestra);
  }
}
