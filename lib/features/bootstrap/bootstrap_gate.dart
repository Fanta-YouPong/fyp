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
/// ## L'uscita: il lavoro vero, con un pavimento
///
/// Prima la copertura era l'animazione nativa, e il gate era costretto a
/// lasciarla finire: quella coreografia non ha pose stabili intermedie, quindi
/// uscire a metà avrebbe tagliato un ribaltamento in corso. Il risultato era
/// un minimo di circa 875 ms a schermo (la scena intera, accelerata di 1,6×)
/// anche quando il bootstrap si chiudeva in 340 ms — un'attesa fabbricata
/// sopra un'attesa reale già conclusa.
///
/// Ora la copertura è ferma ([FypStartupScreen]) e si può togliere in
/// qualunque istante, quindi la sua durata la decide il bootstrap. Sopra a
/// questo c'è **un solo pavimento**, [durataMinima]: su iPhone con rete
/// veloce l'avvio si chiudeva in poche centinaia di millisecondi e la
/// schermata si percepiva come uno sfarfallio, non come un avvio (#117).
///
/// Il pavimento è un **minimo, non un massimo**, e non è un'attesa in coda: è
/// un timer che parte al mount, in parallelo al bootstrap. Se l'avvio dura di
/// più, il timer è già scattato quando la prontezza arriva e la dissolvenza
/// parte subito — un avvio lento non diventa lento due volte.
///
/// Responsabilità separate: qui vivono attesa, tempo massimo ed errore; la
/// [FypStartupScreen] sottostante non sa nulla di autenticazione, e
/// l'[AppReadiness] non sa nulla di come è dipinta.
class FypBootstrapGate extends StatefulWidget {
  const FypBootstrapGate({
    super.key,
    required this.readiness,
    required this.child,
    this.durataMinima = FypLoaderSpec.durataMinimaSchermataAvvio,
  });

  /// Sorgente che dichiara quando lo stato iniziale è risolto. In produzione è
  /// l'`AuthNotifier`; nei test una qualsiasi implementazione del contratto.
  final AppReadiness readiness;

  final Widget child;

  /// Tempo minimo a schermo della copertura d'avvio, contato dal mount.
  ///
  /// Parametro — e non costante letta qui dentro — così i test che non
  /// riguardano la soglia possono azzerarla invece di far scorrere due secondi
  /// e mezzo di tempo simulato a ogni caso.
  final Duration durataMinima;

  @override
  State<FypBootstrapGate> createState() => _FypBootstrapGateState();
}

enum _GatePhase { loading, fading, done, failed }

class _FypBootstrapGateState extends State<FypBootstrapGate> {
  _GatePhase _phase = _GatePhase.loading;
  Timer? _timeout;

  /// Rete di sicurezza della consegna: vedi [_avviaDissolvenza].
  Timer? _consegna;

  /// Timer e stato del pavimento di [FypBootstrapGate.durataMinima].
  Timer? _minimo;
  bool _minimoTrascorso = false;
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
    _armaMinimo();
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _consegna?.cancel();
    _minimo?.cancel();
    widget.readiness.removeListener(_onAuthChanged);
    super.dispose();
  }

  /// Entra nella dissolvenza, e garantisce che se ne esca.
  ///
  /// `AnimatedOpacity.onEnd` scatta solo se l'opacita' CAMBIA davvero. Entrare
  /// in `fading` da uno stato in cui e' gia' zero — cosa che una scrittura
  /// distratta puo' produrre — non muove alcun controller, quindi `onEnd` non
  /// arriverebbe mai e la fase resterebbe `fading` per sempre: l'app si
  /// vedrebbe e si animerebbe normalmente, ma l'`AbsorbPointer` trasparente
  /// sopra il router si mangerebbe ogni tocco, fino alla chiusura del
  /// processo. Un timer di pari durata rende quell'uscita indipendente
  /// dall'animazione.
  void _avviaDissolvenza() {
    if (!_minimoTrascorso) {
      // Il lavoro è finito, il pavimento no: si resta sulla copertura e sarà
      // il timer del minimo a ripassare di qui. Il tempo massimo NON si
      // annulla — finché si aspetta, la rete di sicurezza deve restare tesa.
      _phase = _GatePhase.loading;
      return;
    }
    _timeout?.cancel();
    _phase = _GatePhase.fading;
    _consegna?.cancel();
    _consegna = Timer(FypLoaderSpec.handoffFade, () {
      if (mounted && _phase == _GatePhase.fading) {
        _applica(() => _phase = _GatePhase.done);
      }
    });
  }

  /// Fa partire il pavimento della copertura d'avvio.
  ///
  /// Parte al mount, cioè nell'istante in cui la schermata Flutter compare, e
  /// corre **insieme** al bootstrap: è questo che lo rende un minimo e non
  /// un'attesa in coda. Alla scadenza ripassa da [_onAuthChanged], che scopre
  /// l'app solo se nel frattempo la prontezza è arrivata.
  ///
  /// Una durata nulla non arma alcun timer: il pavimento è già trascorso e il
  /// gate si comporta esattamente come prima di #117. Serve ai test che non
  /// riguardano la soglia.
  void _armaMinimo() {
    if (widget.durataMinima <= Duration.zero) {
      _minimoTrascorso = true;
      return;
    }
    _minimo = Timer(widget.durataMinima, () {
      if (!mounted) return;
      _minimoTrascorso = true;
      _onAuthChanged();
    });
  }

  void _armTimeout() {
    _timeout?.cancel();
    _timeout = Timer(FypLoaderSpec.hardTimeout, () {
      if (!mounted || _phase != _GatePhase.loading) return;
      if (widget.readiness.initialized) {
        // Pronti, ma ancora coperti a tempo scaduto: la transizione è
        // andata persa (una notifica mancata). Prima qui si usciva senza
        // fare nulla, e nessun altro ripassava: la copertura restava per
        // sempre sopra un'app già pronta. Il pavimento è trascorso da un
        // pezzo (2,5 s contro 12), quindi si scopre e basta.
        logBootstrap('Tempo massimo: pronti ma ancora coperti, scopro l\'app');
        _minimoTrascorso = true;
        _applica(_avviaDissolvenza);
        return;
      }
      logBootstrap('Tempo massimo superato in attesa dello stato di auth');
      setState(() => _phase = _GatePhase.failed);
    });
  }

  void _onAuthChanged() {
    if (!mounted) return;
    _applica(() {
      if (!widget.readiness.initialized) return;
      // È arrivato: si scopre l'app. Da `failed` significa che il tempo
      // massimo era scaduto ma il dato è poi arrivato lo stesso.
      if (_phase == _GatePhase.failed || _phase == _GatePhase.loading) {
        _avviaDissolvenza();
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
      // La fase può essere cambiata DURANTE l'attesa: `retryResolution`
      // notifica, `_onAuthChanged` avvia la dissolvenza, e quella può essere
      // già finita quando si torna qui. Riscriverla senza guardare sarebbe un
      // guasto grave e invisibile: da `done` si tornerebbe a `fading` con
      // l'opacità già a zero, quindi `onEnd` non scatterebbe più, la fase
      // resterebbe `fading` per sempre e l'`AbsorbPointer` sopra il router —
      // trasparente — si mangerebbe ogni tocco dell'app.
      if (_phase == _GatePhase.done || _phase == _GatePhase.fading) return;
      if (!widget.readiness.initialized) {
        _phase = _GatePhase.failed;
      } else {
        _avviaDissolvenza();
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
        // Chi può toccare, e quando.
        //
        // `loading`: la copertura è opaca e l'app sotto sta ancora navigando
        // verso la rotta definitiva. Si ASSORBE: un tocco su un'interfaccia
        // invisibile finirebbe su un bersaglio che l'utente non ha scelto.
        //
        // `fading`: il bootstrap è **concluso**, la rotta è quella giusta e
        // l'app è usabile. Qui si IGNORA, così i tocchi passano sotto: la
        // dissolvenza è solo una transizione visiva e non deve allungare il
        // tempo di prima interazione. Assorbire anche qui — come si faceva —
        // significava 200 ms di app visibile ma sorda, cioè esattamente
        // l'attesa fabbricata che questo lavoro elimina, spostata dal loader
        // alla consegna.
        //
        // `failed`: la schermata d'errore deve ricevere il tocco su «Riprova»,
        // quindi né assorbe né ignora.
        AbsorbPointer(
          absorbing: _phase == _GatePhase.loading,
          child: IgnorePointer(
            ignoring: _phase == _GatePhase.fading,
            child: AnimatedOpacity(
              opacity: _phase == _GatePhase.fading ? 0 : 1,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : FypLoaderSpec.handoffFade,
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
        ),
      ],
    );
  }
}
