import 'dart:async';
import 'dart:io';

/// Verifica che Internet sia davvero raggiungibile, non solo che esista
/// un'interfaccia di rete attiva.
///
/// `connectivity_plus` risponde alla domanda sbagliata: dice che il Wi-Fi è
/// connesso, non che i pacchetti arrivino da qualche parte. Un hotspot senza
/// credito, un captive portal d'albergo o una rete domestica col router giù
/// risultano tutti "connessi", e l'app proverebbe a parlare con Firebase
/// restando in attesa fino al timeout.
///
/// Si risolve l'host di Firestore perché è quello che serve davvero all'app:
/// se non si risolve quello, poco importa che il resto del mondo risponda.
///
/// Un captive portal che dirotta il DNS può comunque farla passare. È un
/// limite noto e accettato: distinguerlo richiederebbe una richiesta HTTP con
/// verifica del contenuto, cioè una dipendenza in più per un caso che il
/// timeout delle callable già gestisce.
Future<bool> raggiungeInternet() async {
  try {
    final risultato = await InternetAddress.lookup(
      'firestore.googleapis.com',
    ).timeout(const Duration(seconds: 5));
    return risultato.isNotEmpty && risultato.first.rawAddress.isNotEmpty;
  } on SocketException {
    return false;
  } on TimeoutException {
    // Rete che accetta la connessione ma non risponde: per l'utente è
    // indistinguibile dall'essere offline, e va trattata allo stesso modo.
    return false;
  }
}
