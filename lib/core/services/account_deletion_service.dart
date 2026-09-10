import 'package:cloud_functions/cloud_functions.dart';

import '../constants/backend.dart';
import '../models/account_deletion_errors.dart';

/// LA CANCELLAZIONE DELL'ACCOUNT, lato client.
///
/// Contratto server: gestfyp `functions/account_deletion.js`, regione
/// `us-east1`, App Check, **nessun parametro** — le due callable agiscono
/// sull'utente autenticato e non accettano un uid, così un client modificato
/// non può chiedere la cancellazione di qualcun altro.
///
/// ── PERCHE' NON PIU' `user.delete()` ────────────────────────────────────────
///
/// Prima il dialogo del profilo chiamava `user.delete()` e un trigger lato
/// server cancellava i dati. Immediato e irreversibile: chi toccava il
/// pulsante per sbaglio, o cambiava idea dieci minuti dopo, non aveva NIENTE
/// da fare — l'account non esisteva più. La decisione del titolare del
/// 2026-09-07 introduce 30 giorni di ripensamento, e quel periodo esiste solo
/// se la cancellazione passa da qui.
///
/// ── L'ANNULLAMENTO E' AUTOMATICO AL LOGIN, E IL PERCHE' ─────────────────────
///
/// La pagina pubblica `/elimina-account` promette, e lo promette OGGI in
/// produzione: «per 30 giorni dalla richiesta basta accedere di nuovo all'app
/// con lo stesso indirizzo: la richiesta viene annullata e l'account resta
/// tuo». Non «accedi e poi confermi»: **accedi**.
///
/// Quindi [annullaCancellazione] viene chiamata dalla pagina di accesso a ogni
/// login riuscito, e non da un pulsante. La callable è fatta per essere
/// chiamata sempre: senza una richiesta pendente risponde `annullata: false`
/// SENZA errore.
///
/// Il rischio di annullare per sbaglio è basso, e non per fortuna: quando la
/// richiesta viene registrata il backend REVOCA le sessioni aperte
/// (`account_deletion.js:292-297`) senza disabilitare l'account Auth. Il
/// prossimo accesso non è quindi un'app riaperta in tasca — è una password
/// ridigitata, cioè un gesto deliberato.
class AccountDeletionService {
  AccountDeletionService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: kFunctionsRegion);

  final FirebaseFunctions _functions;

  /// Chiede la cancellazione dell'account autenticato.
  ///
  /// Idempotente per contratto: una seconda chiamata NON sposta la scadenza e
  /// risponde `giaRichiesta: true` con la data originale. Il dialogo può
  /// quindi essere premuto due volte senza allungare l'attesa.
  Future<EsitoRichiestaCancellazione> chiediCancellazione() async {
    final dati = await _chiama('requestAccountDeletion');
    return EsitoRichiestaCancellazione(
      giaRichiesta: dati['giaRichiesta'] == true,
      giorni: _intero(dati['giorni']) ?? kGiorniRipensamentoPredefiniti,
      executeAt: _data(dati['executeAt']),
    );
  }

  /// Annulla una richiesta pendente, se c'è.
  ///
  /// Sicura da chiamare a ogni accesso: senza richiesta pendente risponde
  /// `annullata: false` e non solleva.
  Future<bool> annullaCancellazione() async {
    final dati = await _chiama('cancelAccountDeletion');
    return dati['annullata'] == true;
  }

  Future<Map<String, dynamic>> _chiama(String nome) async {
    try {
      final res = await _functions
          .httpsCallable(nome)
          .call<Map<String, dynamic>>();
      return Map<String, dynamic>.from(res.data);
    } on FirebaseFunctionsException catch (e) {
      throw AccountDeletionException(
        accountDeletionErrorMessage(e.code, e.message, e.details),
        codice: accountDeletionErrorCode(e.details),
      );
    }
  }

  static int? _intero(Object? v) =>
      v is int ? v : int.tryParse(v?.toString() ?? '');

  /// Le date arrivano dalle callable come stringhe ISO o millisecondi.
  ///
  /// Torna `null` invece di sollevare: la data serve al TESTO del messaggio,
  /// e un messaggio con i giorni ma senza la data esatta e' comunque vero,
  /// mentre un'eccezione qui farebbe fallire una cancellazione che il server
  /// ha gia' registrato.
  static DateTime? _data(Object? v) {
    if (v is String) return DateTime.tryParse(v);
    final ms = _intero(v);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }
}

/// Giorni di ripensamento usati se il server non li dichiara.
///
/// Il valore AUTOREVOLE è quello che risponde la callable, che a sua volta lo
/// specchia da `fyp-site/src/config/retention.ts`
/// (`ACCOUNT_DELETION_GRACE_DAYS`), cioè dallo stesso posto da cui lo legge la
/// pagina pubblica. Questo è solo il ripiego se il campo manca: 30 è la
/// decisione del titolare del 2026-09-07.
const int kGiorniRipensamentoPredefiniti = 30;

/// Esito della richiesta di cancellazione.
class EsitoRichiestaCancellazione {
  const EsitoRichiestaCancellazione({
    required this.giaRichiesta,
    required this.giorni,
    this.executeAt,
  });

  /// `true` se una richiesta esisteva già: la scadenza NON è stata spostata.
  final bool giaRichiesta;

  /// Giorni di ripensamento dichiarati dal server.
  final int giorni;

  /// Quando la cancellazione diventa definitiva, se il server l'ha detto.
  final DateTime? executeAt;
}
