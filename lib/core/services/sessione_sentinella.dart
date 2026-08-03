import 'package:flutter/foundation.dart';

/// Messaggio unico per la sessione scaduta.
///
/// Dice cosa fare, non cosa è successo: «token non valido» è vero e inutile.
const String kSessioneScadutaMessage =
    'La sessione è scaduta. Esci e rientra per continuare: i dati che vedi '
    'potrebbero non essere aggiornati.';

/// Errore sollevato quando un\'azione viene fermata PRIMA di partire perché
/// la sessione è già nota come scaduta.
class SessioneScadutaException implements Exception {
  const SessioneScadutaException();

  @override
  String toString() => kSessioneScadutaMessage;
}

/// SENTINELLA della sessione scaduta.
///
/// IL PROBLEMA. Con la persistenza offline di Firestore, un token non più
/// valido non produce una schermata di errore: le pagine si popolano dalla
/// CACHE e sembrano perfettamente funzionanti. L'utente vede la sua rosa, i
/// suoi punteggi, la classifica — tutto plausibile — e scopre che qualcosa
/// non va solo quando prova a salvare, e il salvataggio fallisce. È lo stesso
/// difetto del collaudo su un APK vecchio: sembra vero, non lo è.
///
/// LA SCELTA. I dati restano visibili: buttare fuori l'utente al primo
/// singhiozzo di rete sarebbe peggio del problema, e la cache è comunque
/// l'ultima cosa vera che abbiamo visto. Quello che cambia è che lo stato
/// diventa DICHIARATO — una striscia lo dice — e le azioni che richiedono il
/// server si fermano prima di partire, invece di presentarsi come pulsanti
/// che funzionano e poi non funzionano.
///
/// Perché globale: vale la stessa ragione di [RegoleSentinella]. La sessione
/// non appartiene a una schermata, e passarla di widget in widget
/// significherebbe attraversare mezzo albero. Resta azzerabile per i test e
/// per il rientro dopo un nuovo accesso.
class SessioneSentinella {
  SessioneSentinella._();

  static final SessioneSentinella istanza = SessioneSentinella._();

  final ValueNotifier<bool> scaduta = ValueNotifier(false);

  /// Codici di errore delle callable che significano «non sei più tu».
  ///
  /// `permission-denied` NON è qui: significa «sei tu ma non puoi», ed è la
  /// risposta legittima a un'operazione riservata. Confonderli manderebbe a
  /// rifare l'accesso chi ha semplicemente toccato qualcosa che non gli
  /// compete.
  static const Set<String> codiciScadenza = {'unauthenticated'};

  /// Registra l'esito di una chiamata al server.
  void registraCodice(String code) {
    _imposta(codiciScadenza.contains(code));
  }

  /// Una chiamata andata a buon fine prova che la sessione è viva.
  void registraSuccesso() => _imposta(false);

  void _imposta(bool valore) {
    // Assegnare sempre farebbe ricostruire il banner a ogni chiamata.
    if (scaduta.value != valore) scaduta.value = valore;
  }

  /// Ferma un'azione se la sessione è già nota come scaduta.
  ///
  /// Serve a non far partire una chiamata che sappiamo fallirà: l'utente
  /// riceve subito un messaggio che dice cosa fare, invece di un giro di
  /// attesa seguito da un errore generico.
  void assicuraSessioneValida() {
    if (scaduta.value) throw const SessioneScadutaException();
  }

  /// Azzera. Da chiamare dopo un accesso riuscito, e nei test.
  void reimposta() => _imposta(false);

  /// Testo da mostrare, o `null` se non c'è nulla da dire.
  String? get avviso => scaduta.value ? kSessioneScadutaMessage : null;
}
