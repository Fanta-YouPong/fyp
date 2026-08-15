import 'invite_link.dart';

/// Tiene insieme le due metà del contesto d'invito: quella che il router deve
/// poter leggere SUBITO (sincrona, in memoria) e quella che deve sopravvivere
/// alla chiusura dell'app (su disco, via [PendingInviteStore]).
///
/// IL PROBLEMA CHE RISOLVE. Chi apre un link d'invito quasi mai è nello stato
/// giusto per usarlo: non è autenticato, o non ha finito l'onboarding, o non è
/// ancora abbonato e deve passare dal sito. In tutti questi casi la guardia
/// del router lo porta altrove, e la rotta d'invito — con il suo token — sparisce.
/// Qui il token viene messo da parte prima che questo accada, e riproposto
/// quando l'utente torna in uno stato in cui l'invito ha senso.
///
/// NON è un'autorizzazione. È un promemoria: dice quale token riprovare, e
/// basta. Chi può entrare lo decide `resolveLeagueInvite`/`joinLeague` ogni
/// volta, sul server.
class PendingInviteCoordinator {
  PendingInviteCoordinator({PendingInviteStore? store})
    : _store = store ?? SharedPreferencesInviteStore();

  final PendingInviteStore _store;

  String? _pendente;

  /// Token da riproporre appena possibile. Sincrono di proposito: la guardia
  /// del router non può attendere un `Future` (girerebbe con il valore
  /// sbagliato e reindirizzerebbe a casa proprio mentre il disco risponde).
  String? get pendente => _pendente;

  /// Legge dal disco il contesto sopravvissuto a una chiusura dell'app.
  /// Da chiamare all'avvio, PRIMA che il router valuti la prima rotta.
  Future<void> ripristina() async {
    _pendente ??= (await _store.leggi())?.inviteId;
  }

  /// Osserva ogni rotta richiesta e cattura il token se ce n'è uno.
  ///
  /// Passa da qui sia il link aperto da fuori (deep link, ritorno dal sito)
  /// sia la navigazione interna: in entrambi i casi l'effetto giusto è lo
  /// stesso, e un solo punto di cattura significa nessuna via che sfugge.
  void osservaRotta(Uri uri) {
    final id = inviteIdFromUri(uri);
    if (id == null) return;
    _pendente = id;
    // Persistenza a colpo perso: se fallisce, in questa sessione il token
    // resta comunque in memoria. Non vale la pena bloccare una navigazione.
    _store.salva(id);
  }

  /// La guardia ha appena portato l'utente sulla pagina d'invito: l'intento di
  /// reindirizzamento è esaurito.
  ///
  /// Solo l'intento, non il contesto: il token resta su disco perché la pagina
  /// di conferma può ancora mandare l'utente a pagare, e al ritorno serve
  /// ancora. Senza questa distinzione l'utente resterebbe incollato alla
  /// pagina d'invito, incapace di navigare altrove.
  void redirectEseguito() {
    _pendente = null;
  }

  /// L'invito ha esaurito il suo scopo: ingresso riuscito, oppure l'utente ha
  /// deciso di non entrare. Da qui in poi non deve più riaffiorare.
  Future<void> consuma() async {
    _pendente = null;
    await _store.pulisci();
  }
}
