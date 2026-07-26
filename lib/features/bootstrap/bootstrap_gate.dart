import 'dart:async';

import 'package:flutter/material.dart';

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
    setState(() {
      if (widget.readiness.initialized && _phase == _GatePhase.failed) {
        // È arrivato comunque: torniamo al loader invece di lasciare l'errore.
        _phase = _GatePhase.loading;
      }
    });
  }

  void _onExitPointReached() {
    if (!mounted || _phase != _GatePhase.loading) return;
    _timeout?.cancel();
    setState(() => _phase = _GatePhase.fading);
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
                setState(() => _phase = _GatePhase.done);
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
