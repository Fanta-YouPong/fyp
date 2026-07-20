import 'package:flutter/material.dart';

/// Chiude la tastiera togliendo il focus al campo attivo.
///
/// Unico punto in cui l'app "abbandona" un campo di testo: averlo qui evita
/// che ogni schermata reinventi la propria chiamata, con l'esito prevedibile
/// che alcune la dimenticano.
void chiudiTastiera() => FocusManager.instance.primaryFocus?.unfocus();

/// Chiude la tastiera al tap fuori da un campo di testo.
///
/// Va montato UNA volta sopra l'intera app (vedi `MaterialApp.builder` in
/// main.dart), non schermata per schermata: la regola vale ovunque, e
/// ripeterla a mano è esattamente il modo in cui una schermata nuova se ne
/// dimentica.
///
/// [HitTestBehavior.translucent] fa sì che il tap raggiunga comunque ciò che
/// sta sotto: pulsanti e liste continuano a funzionare normalmente, perché
/// nell'arena dei gesti il riconoscitore del figlio vince su quello
/// dell'antenato. Qui arrivano solo i tap che nessun altro ha raccolto.
class DismissKeyboard extends StatelessWidget {
  const DismissKeyboard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: chiudiTastiera,
      behavior: HitTestBehavior.translucent,
      // Nessun nodo semantico per questo gesto: è un comportamento di
      // contorno, e annunciarlo sotto ogni schermata renderebbe più rumorosa
      // la navigazione con screen reader senza offrire nulla di utile.
      excludeFromSemantics: true,
      child: child,
    );
  }
}

/// Chiude la tastiera a ogni cambio di rotta.
///
/// Serve perché il focus non appartiene alla pagina ma all'app: navigando via
/// da una schermata con un campo attivo, la tastiera restava aperta sopra la
/// pagina nuova, che spesso nemmeno ha campi. Vale anche per l'apertura di
/// dialog e bottom sheet, che sono rotte a tutti gli effetti.
class KeyboardDismissOnRouteChange extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    chiudiTastiera();
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    chiudiTastiera();
    super.didPop(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    chiudiTastiera();
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}
