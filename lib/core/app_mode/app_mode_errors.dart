/// Contratto d'errore della modalità operativa (Fase 8/9), lato client.
///
/// Quando l'app NON è in `normal` (readOnly/manutenzione/emergenza) il backend
/// rifiuta le scritture utente (`saveRoster`/`saveLineup`) con
/// `failed-precondition` e mette il codice macchina in `details.codice`. La UI
/// deve ragionare su QUEL codice, non sul testo del messaggio: la stringa è per
/// gli umani e può cambiare, il codice è il contratto stabile.
library;

/// Codice che il backend inserisce in `details.codice` quando blocca una
/// scrittura per via della modalità operativa. Deve combaciare con
/// `APP_MODE_BLOCK` in gestfyp `functions/index.js`.
const String kAppModeBlockCode = 'APP_MODE_BLOCK';

/// Messaggio mostrato al giocatore quando una scrittura è sospesa dalla
/// modalità operativa. Definito lato client così non dipende dalla stringa del
/// server (che resta comunque un fallback leggibile).
const String kAppModeBlockMessage =
    'Modifiche momentaneamente sospese: l\'app è in sola lettura o '
    'manutenzione. Riprova più tardi.';

/// `true` se il `details` di una `FirebaseFunctionsException` indica il blocco
/// da modalità operativa. Prende `Object?` (non l'eccezione) per restare PURA e
/// testabile senza inizializzare i plugin Firebase.
bool isAppModeBlockDetails(Object? details) =>
    details is Map && details['codice'] == kAppModeBlockCode;
