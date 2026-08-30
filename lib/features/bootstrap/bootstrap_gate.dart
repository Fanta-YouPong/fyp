import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/animations/fyp_loader/fyp_loader_spec.dart';
import '../../core/router/auth_notifier.dart';
import 'bootstrap_error_view.dart';
import 'fyp_startup_screen.dart';
import 'startup.dart';

/// Copre l'app con la schermata d'avvio finché il bootstrap reale non è
/// concluso, poi si dissolve una volta sola.
///
/// Sta dentro il `builder` di `MaterialApp.router`, quindi il router esiste già
/// e sotto alla copertura ha il tempo di raggiungere la destinazione
/// definitiva: quando la dissolvenza finisce, l'app è **già** sulla rotta
/// giusta.
///
/// ## L'uscita non aspetta più nulla
///
/// Prima la copertura era l'animazione nativa, e il gate era costretto a
/// lasciarla finire: quella coreografia non ha pose stabili intermedie, quindi
/// uscire a metà avrebbe tagliato un ribaltamento in corso. Il risultato era
/// un minimo di circa 875 ms a schermo (la scena intera, accelerata di 1,6×)
/// anche quando il bootstrap si chiudeva in 340 ms — cioè mezzo secondo di
/// attesa fabbricata sopra un'attesa reale già conclusa.
///
/// Ora la copertura è ferma ([FypStartupScreen]) e si può togliere in
/// qualunque istante: appena [AppReadiness.initialized] è vero parte la
/// dissolvenza, e nient'altro. **Nessun tempo minimo, nessun timer di
/// comodo**: la durata della schermata d'avvio è esattamente quella del
/// lavoro che serviva davvero.
///
/// Responsabilità separate: qui vivono attesa, tempo massimo ed errore; la
/// [FypStartupScreen] sottostante non sa nulla di autenticazione, e
/// l'[AppReadiness] non sa nulla di come è dipinta.
class FypBootstrapGate extends StatefulWidget {
  const FypBootstrapGate({
    super.key,
    required this.readiness,
    required this.child,
  });

  /// Sorgente che dichiara quando lo stato iniziale è risolto. In produzione è
  /// l'`AuthNotifier`; nei test una qualsiasi implementazione del contratto.
  final AppReadiness readiness;

  final Widget child;

  @override
  State<FypBootstrapGate> createState() => _FypBootstrapGateState();
}

enum _GatePhase { loading, fading, done, failed }

class _FypBootstrapGateState extends State<FypBootstrapGate> {
  _GatePhase _phase = _GatePhase.loading;
  Timer? _timeout;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    widget.readiness.addListener(_onAuthChanged);
    // Il bootstrap può essere già concluso al momento del mount (avvio a
    // freddo velocissimo, o rimontaggio): senza questa valutazione non
    // arriverebbe mai una notifica e la copertura resterebbe a schermo.
    if (widget.readiness.initialized) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onAuthChanged();
      });
    }
    _armTimeout();
  }

  @override
  void dispose() {
    _timeout?.cancel();
    widget.readiness.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _armTimeout() {
    _timeout?.cancel();
    _timeout = Timer(FypLoaderSpec.hardTimeout, () {
      if (!mounted || _phase != _GatePhase.loading) return;
      if (widget.readiness.initialized) return;
      logBootstrap('Tempo massimo superato in attesa dello stato di auth');
      setState(() => _phase = _GatePhase.failed);
    });
  }

  void _onAuthChanged() {
    if (!mounted) return;
    _applica(() {
      if (!widget.readiness.initialized) return;
      if (_phase == _GatePhase.failed) {
        // È arrivato comunque, dopo il tempo massimo: si riprende da dove si
        // era, cioè scoprendo l'app.
        _phase = _GatePhase.fading;
        _timeout?.cancel();
        return;
      }
      if (_phase == _GatePhase.loading) {
        _timeout?.cancel();
        _phase = _GatePhase.fading;
      }
    });
  }

  /// Applica una modifica di stato al momento giusto.
  ///
  /// Una notifica che arriva mentre il framework sta costruendo i widget fa
  /// fallire l'intero frame con "setState() called during build", coprendo la
  /// schermata di rosso. Succede davvero: le sorgenti di readiness sono
  /// stream, e un ascoltatore aggiunto da una schermata figlia durante il
  /// proprio `didChangeDependencies` puo' innescarne l'emissione in piena
  /// build. In quel caso il `setState` va rimandato a frame concluso.
  void _applica(VoidCallback muta) {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(muta);
      });
      return;
    }
    setState(muta);
  }

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    logBootstrap('Nuovo tentativo di risoluzione del profilo');
    await widget.readiness.retryResolution();
    if (!mounted) return;
    setState(() {
      _retrying = false;
      if (!widget.readiness.initialized) {
        _phase = _GatePhase.failed;
      } else {
        _phase = _GatePhase.fading;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _GatePhase.done) return widget.child;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        // Il loader è opaco e copre tutto: l'app sotto può navigare senza che
        // nulla sia visibile. AbsorbPointer impedisce tocchi accidentali.
        AbsorbPointer(
          absorbing: _phase != _GatePhase.failed,
          child: AnimatedOpacity(
            opacity: _phase == _GatePhase.fading ? 0 : 1,
            duration: FypLoaderSpec.handoffFade,
            onEnd: () {
              if (mounted && _phase == _GatePhase.fading) {
                _applica(() => _phase = _GatePhase.done);
              }
            },
            child: _phase == _GatePhase.failed
                ? BootstrapErrorView(
                    failure: BootstrapFailure.timeout,
                    onRetry: _retry,
                    retrying: _retrying,
                  )
                : const FypStartupScreen(),
          ),
        ),
      ],
    );
  }
}
