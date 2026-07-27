import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/animations/fyp_loader/fyp_loader_animation.dart';
import '../../core/animations/fyp_loader/fyp_loader_spec.dart';
import '../../core/router/auth_notifier.dart';
import 'bootstrap_error_view.dart';
import 'startup.dart';

/// Copre l'app con il loader finché il bootstrap reale non è concluso, poi si
/// dissolve una volta sola.
///
/// Sta dentro il `builder` di `MaterialApp.router`, quindi il router esiste già
/// e sotto al loader ha il tempo di raggiungere la destinazione definitiva:
/// quando la dissolvenza finisce, l'app è **già** sulla rotta giusta.
///
/// Responsabilità separate: qui vivono attesa, tempo massimo ed errore; il
/// [FypLoaderAnimation] sottostante non sa nulla di autenticazione, e
/// l'[AppReadiness] non sa nulla dell'animazione.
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
    // Il momento dell'uscita lo decide il loader: a noi basta propagargli il
    // nuovo valore di `ready`.
    //
    // Il `setState` serve ANCHE quando la fase non cambia: e' la ricostruzione
    // che porta al loader il nuovo valore di `ready`. Non si puo' quindi
    // uscire prima, come verrebbe naturale vedendo un setState "a vuoto".
    _applica(() {
      if (widget.readiness.initialized && _phase == _GatePhase.failed) {
        // È arrivato comunque: torniamo al loader invece di lasciare l'errore.
        _phase = _GatePhase.loading;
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

  void _onExitPointReached() {
    if (!mounted || _phase != _GatePhase.loading) return;
    _timeout?.cancel();
    // Arriva DURANTE la build: `FypLoaderAnimation.didUpdateWidget` valuta
    // l'uscita appena `ready` diventa vero e invoca questo callback in modo
    // sincrono, mentre il framework sta costruendo l'AnimatedOpacity che lo
    // contiene. Nei test non si vedeva perché quel percorso richiede gli
    // asset già caricati; sul device lo sono, e l'app si copriva di rosso.
    _applica(() => _phase = _GatePhase.fading);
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
        _phase = _GatePhase.loading;
        _armTimeout();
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
                : FypLoaderAnimation(
                    ready: widget.readiness.initialized,
                    onExitPointReached: _onExitPointReached,
                  ),
          ),
        ),
      ],
    );
  }
}
