import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/stato_beta.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/finestra_builder.dart';
import '../../../core/widgets/status_banner.dart';
import '../../bootstrap/app_prefetch.dart';
import '../../team/services/lineup_service.dart';
import '../reminder_selector.dart';

/// Formazione salvata, nella forma in cui la restituisce il servizio.
typedef FormazioneSalvata = ({List<String> titolari, List<String> panchina});

/// **L'unico** promemoria d'azione della Home.
///
/// Sostituisce due avvisi che convivevano senza sapere l'uno dell'altro: quello
/// sulla rosa incompleta, scritto in linea nella pagina, e la CTA sulla
/// formazione, che esisteva come widget ma non era montata da nessuna parte.
/// Chi decide quale dei due mostrare — e che non se ne mostrino due — è
/// [scegliPromemoria], che è una funzione pura e sta fuori da qui: qui c'è solo
/// la raccolta degli ingressi e il disegno.
///
/// Gli ingressi arrivano tutti da fonti che l'app già ha: il profilo dallo
/// stream della Home, lo stato del mercato dallo stream che la Home già
/// ascolta, la finestra da [FinestraBuilder], la formazione salvata dallo
/// stream di [LineupService] — **innestato** con il dato del precaricamento,
/// così alla prima apertura il promemoria è già deciso invece di comparire un
/// istante dopo.
class HomeReminder extends StatefulWidget {
  const HomeReminder({
    super.key,
    required this.uid,
    required this.onboardingVisto,
    required this.rosaCompletata,
    required this.mancantiRosa,
    required this.mercatoAperto,
    this.lineupStream,
    this.giornateStream,
    this.statoBetaStream,
  });

  final String uid;
  final bool onboardingVisto;
  final bool rosaCompletata;
  final int mancantiRosa;

  /// Tri-stato, come in [scegliPromemoria]: `null` = non ancora saputo.
  final bool? mercatoAperto;

  /// Iniettabile nei test, come per gli altri stream della Home.
  final Stream<FormazioneSalvata?>? lineupStream;

  /// Passati a [FinestraBuilder], che senza di essi legge da Firestore.
  /// Servono ai test, con la stessa forma che usa gia' NextMatchdayCard.
  final Stream<List<FantagiornataModel>>? giornateStream;
  final Stream<StatoBeta>? statoBetaStream;

  @override
  State<HomeReminder> createState() => _HomeReminderState();
}

class _HomeReminderState extends State<HomeReminder> {
  /// Sottoscrizione creata una sola volta (mai in `build`): è il pattern
  /// anti-risottoscrizione che vale in tutta la Home.
  StreamSubscription<FormazioneSalvata?>? _lineupSub;

  FormazioneSalvata? _formazione;

  /// Se la formazione salvata sia NOTA. Non si ricava dallo stato dello
  /// `StreamBuilder`: `hasData` è falso anche quando è arrivato un `null`
  /// legittimo (il documento della formazione può non esistere), e
  /// `connectionState` passa da `active` a `done` appena lo stream si chiude —
  /// a quel punto un promemoria già mostrato sparirebbe da solo. Qui l'unica
  /// domanda è «è arrivato qualcosa?», e la si tiene da sé.
  bool _formazioneNota = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Formazione letta durante la schermata d'avvio: copre l'attesa della
    // prima emissione, così il promemoria è già deciso alla prima apertura
    // invece di comparire un istante dopo.
    //
    // La guardia è «non lo so ancora», non «l'ho già fatto una volta»: da
    // quando il precaricamento non trattiene più l'avvio, il dato può arrivare
    // dopo il montaggio, e un innesto una volta sola leggerebbe uno scope
    // ancora vuoto e lo darebbe per fatto. Appena lo stream emette, vince lui:
    // `_formazioneNota` diventa vero e da lì in poi non si innesta più nulla.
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
  void didUpdateWidget(HomeReminder oldWidget) {
    super.didUpdateWidget(oldWidget);
    // La rosa si completa mentre la Home è aperta: da quel momento la
    // formazione serve, e l'ascolto va aperto adesso.
    if (oldWidget.uid != widget.uid ||
        !identical(oldWidget.lineupStream, widget.lineupStream)) {
      _lineupSub?.cancel();
      _lineupSub = null;
      _formazione = null;
      _formazioneNota = false;
    }
    _ascoltaSeServe();
  }

  /// Apre l'ascolto della formazione **solo quando può servire**.
  ///
  /// Senza rosa completa non esiste alcuna formazione da schierare — la pagina
  /// Squadra non la mostra nemmeno — quindi tenere aperto un listener Firestore
  /// su `lineups/current` sarebbe una lettura viva per un dato che non si può
  /// nemmeno usare. Chi sta ancora componendo la rosa è per definizione chi ha
  /// l'app aperta più a lungo su questa schermata.
  void _ascoltaSeServe() {
    if (_lineupSub != null || !widget.rosaCompletata) return;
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
              // Lettura fallita: si resta nel «non so», che non produce avvisi.
              // Un promemoria mostrato per un errore di rete inviterebbe a
              // rifare una cosa che potrebbe essere già stata fatta.
              onError: (Object _) {},
            );
  }

  @override
  void dispose() {
    _lineupSub?.cancel();
    super.dispose();
  }

  /// `null` finché non si sa. Vedi il tri-stato di [scegliPromemoria].
  bool? get _formazioneCompleta {
    if (!_formazioneNota) return null;
    final formazione = _formazione;
    if (formazione == null) return false; // il documento può non esistere
    return formazione.titolari.length == FypRules.totalTitolari &&
        formazione.panchina.length == FypRules.maxPanchina;
  }

  @override
  Widget build(BuildContext context) {
    // La rosa non dipende né dalla finestra né dalla formazione: quando è lei a
    // vincere si decide subito, senza aspettare uno stream che non serve.
    if (!widget.rosaCompletata) {
      return _disegna(
        scegliPromemoria(
          onboardingVisto: widget.onboardingVisto,
          rosaCompletata: false,
          mancantiRosa: widget.mancantiRosa,
          mercatoAperto: widget.mercatoAperto,
          finestraAperta: false,
          formazioneCompleta: null,
        ),
      );
    }

    return FinestraBuilder(
      giornateStream: widget.giornateStream,
      statoBetaStream: widget.statoBetaStream,
      builder: (context, finestra) => _disegna(
        scegliPromemoria(
          onboardingVisto: widget.onboardingVisto,
          rosaCompletata: true,
          mancantiRosa: 0,
          mercatoAperto: widget.mercatoAperto,
          // `formazioneAperta` e non `aperta`: nelle Fantagiornate Torneo la
          // finestra e' aperta, ma si compila la scheda dei pronostici
          // (TP-001 §1). Una formazione «incompleta» li' non manda perso
          // niente, e l'avviso sarebbe un invito a fare la cosa sbagliata.
          finestraAperta: finestra.formazioneAperta,
          formazioneCompleta: _formazioneCompleta,
        ),
      ),
    );
  }

  Widget _disegna(Promemoria? promemoria) {
    if (promemoria == null) return const SizedBox.shrink();
    return switch (promemoria.tipo) {
      TipoPromemoria.rosaIncompleta => _rosa(promemoria),
      TipoPromemoria.formazioneIncompleta => _bannerFormazione(),
    };
  }

  Widget _rosa(Promemoria promemoria) {
    final mancanti = promemoria.mancantiRosa ?? 0;
    return StatusBanner(
      key: const ValueKey('home-roster-incomplete'),
      kind: promemoria.mercatoAperto == false
          ? StatusKind.warning
          : StatusKind.info,
      icon: Icons.storefront_rounded,
      // Con lo stato del mercato ancora ignoto non si afferma nulla: l'invito a
      // completare la rosa vale comunque, perché la prima rosa si può creare
      // anche a mercato chiuso.
      title: switch (promemoria.mercatoAperto) {
        true => 'Mercato aperto',
        false => 'Ultima possibilità',
        null => 'Completa la tua rosa',
      },
      message: _messaggioRosa(mancanti),
      actionLabel: 'Vai al mercato',
      onAction: () => context.go('/market'),
    );
  }

  Widget _bannerFormazione() {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: StatusBanner(
        key: const ValueKey('home-lineup-incomplete'),
        kind: StatusKind.info,
        icon: Icons.groups_rounded,
        title: 'Formazione da schierare',
        message:
            'La tua rosa è pronta: schiera ${FypRules.totalTitolari} titolari '
            'e ${FypRules.maxPanchina} panchinari prima del blocco.',
        actionLabel: 'Schiera',
        onAction: () => context.go('/team'),
      ),
    );
  }

  /// «Ogni divieto porta il suo motivo, con i numeri» — e l'accordo di numero
  /// vale anche a 1. Con un roster vuoto il conteggio non aggiunge nulla e si
  /// scrive la frase piena.
  static String _messaggioRosa(int mancanti) {
    if (mancanti <= 0 || mancanti >= FypRules.totalRosterSize) {
      return 'Devi ancora completare i ${FypRules.totalRosterSize} slot '
          'obbligatori della rosa: senza, non ricevi punti.';
    }
    final atleti = mancanti == 1 ? 'atleta' : 'atleti';
    return 'Ti manca${mancanti == 1 ? '' : 'no'} $mancanti $atleti: la rosa '
        'non è ancora confermabile e non ricevi punti.';
  }
}
