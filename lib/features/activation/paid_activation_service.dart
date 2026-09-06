import 'package:cloud_functions/cloud_functions.dart';

import '../../core/constants/backend.dart';
import '../../core/models/activation_errors.dart';
import '../../core/services/sessione_sentinella.dart';

/// UNICA porta d'accesso all'attivazione di chi ha pagato sul sito.
///
/// ── IL CLIENT NON NOMINA IL PAGAMENTO ───────────────────────────────────────
///
/// È l'invariante che rende sicuro tutto il resto, e vive per metà qui. Il
/// server trova il diritto partendo da `request.auth.uid` e pretende
/// `claim.firebaseUid == request.auth.uid`; il client, per parte sua, non
/// manda NIENTE con cui potrebbe indicare un pagamento diverso dal proprio.
///
/// Fuori dal payload restano, deliberatamente:
///
///   email            l'unica che conta è quella del gettone verificato, e la
///                    legge il server. Mandarla da qui aprirebbe la ricerca
///                    del diritto per email scelta dal client — cioè
///                    l'attivazione dell'account di qualcun altro;
///   claimId, orderRef, season, amountCents, stripePriceId
///                    sono il verbale del pagamento. Un campo che il client
///                    sceglie è un campo su cui il client può mentire;
///   firebaseUid, claimedUid, entitlement, state
///                    sono l'esito, non la richiesta. Li scrive il server, in
///                    transazione, e nessun client può proporli.
///
/// [ArgomentiAttivazione] esiste per rendere questa regola una PROPRIETÀ DEL
/// TIPO invece di una raccomandazione: non c'è nessun punto in cui questo
/// servizio costruisca una mappa libera da spedire.
///
/// ── COSA NON FA ─────────────────────────────────────────────────────────────
///
/// Non legge `sitePayment_paidClaims` (le rules la chiudono a ogni client),
/// non decide se qualcuno ha pagato, non scrive `entitlement`, non crea rose e
/// non tocca `rosterCompletato`. Trasporta una richiesta e traduce un esito.
/// Il contratto minimo di cui la pagina di attivazione ha bisogno.
///
/// Tenerlo separato dall'implementazione permette di provare la schermata
/// senza Firebase inizializzato, nello stesso stile di `AppReadiness` e
/// `PrefetchReader`.
abstract interface class PaidActivationApi {
  Future<EsitoAttivazione> sonda();
  Future<EsitoAttivazione> attiva({
    required String username,
    required String teamName,
  });
}

class PaidActivationService implements PaidActivationApi {
  PaidActivationService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: kFunctionsRegion);

  final FirebaseFunctions _functions;

  /// Nome della callable in gestfyp (`functions/index.js`).
  static const String callableName = 'claimPaidActivation';

  /// Timeout esplicito, come per leghe e mercato: senza, un backend
  /// irraggiungibile lascia la UI in attesa fino a ~70s.
  static const Duration callableTimeout = Duration(seconds: 20);

  /// La SONDA: «ho un acquisto da attivare? cosa ti serve?».
  ///
  /// Payload vuoto, e non è una semplificazione: il server distingue la sonda
  /// dal tentativo proprio dall'assenza dei nomi, e a una sonda risponde
  /// `needs_profile` SENZA consumare il diritto. Una sonda che consumasse un
  /// pagamento sarebbe il difetto peggiore di tutto questo percorso.
  @override
  Future<EsitoAttivazione> sonda() =>
      _chiama(const ArgomentiAttivazione.sonda());

  /// L'attivazione vera, con i soli due nomi di gioco.
  ///
  /// Da chiamare SOLO dopo che la sonda ha risposto `needs_profile`: chiedere
  /// i nomi prima significherebbe farli scrivere anche a chi riceverà
  /// `NO_PAID_CLAIM`.
  @override
  Future<EsitoAttivazione> attiva({
    required String username,
    required String teamName,
  }) => _chiama(
    ArgomentiAttivazione.conNomi(username: username, teamName: teamName),
  );

  Future<EsitoAttivazione> _chiama(ArgomentiAttivazione argomenti) async {
    // Sessione già nota come scaduta: ci si ferma prima di partire, invece di
    // regalare un'attesa e poi un errore generico. Stessa disciplina delle
    // leghe.
    SessioneSentinella.istanza.assicuraSessioneValida();
    try {
      final res = await _functions
          .httpsCallable(
            callableName,
            options: HttpsCallableOptions(timeout: callableTimeout),
          )
          .call<Map<String, dynamic>>(argomenti.payload);
      SessioneSentinella.istanza.registraSuccesso();
      return EsitoAttivazione.fromMap(Map<String, dynamic>.from(res.data));
    } on FirebaseFunctionsException catch (e) {
      SessioneSentinella.istanza.registraCodice(e.code);
      throw ActivationException(
        activationErrorMessage(e.code, e.message, e.details),
        codice: activationErrorCode(e.details),
      );
    }
  }
}

/// Il payload della callable, come TIPO CHIUSO.
///
/// Due sole forme possibili, e nessun costruttore che accetti una mappa
/// arbitraria. È qui che «il client non nomina il pagamento» smette di essere
/// una convenzione e diventa qualcosa che si può verificare con una prova:
/// [payload] non può contenere altre chiavi perché non c'è codice che ce le
/// possa mettere.
class ArgomentiAttivazione {
  /// Sonda: nessun nome, nessuna scrittura sul server.
  const ArgomentiAttivazione.sonda() : username = null, teamName = null;

  /// Attivazione con i nomi di gioco.
  const ArgomentiAttivazione.conNomi({
    required String this.username,
    required String this.teamName,
  });

  final String? username;
  final String? teamName;

  bool get eSonda => username == null && teamName == null;

  /// Le UNICHE chiavi che questo client può spedire.
  static const Set<String> chiaviAmmesse = {'username', 'teamName'};

  Map<String, dynamic> get payload => eSonda
      ? const <String, dynamic>{}
      : <String, dynamic>{'username': username, 'teamName': teamName};
}

/// Esito riuscito della callable, come lo dichiara `paid_claim.js` (`ESITI`).
enum StatoAttivazione {
  /// Diritto valido, ma manca il profilo: servono i nomi di gioco.
  serveProfilo,

  /// Il diritto è stato consumato adesso (o il profilo appena creato).
  attivato,

  /// Era già tutto a posto: nessuna scrittura. È l'esito del ritentativo.
  giaAttivo;

  /// `null` per un valore che questo client non conosce: si tratta come un
  /// esito non riuscito invece di indovinare.
  static StatoAttivazione? daStringa(String? raw) => switch (raw) {
    'needs_profile' => StatoAttivazione.serveProfilo,
    'activated' => StatoAttivazione.attivato,
    'already_active' => StatoAttivazione.giaAttivo,
    _ => null,
  };
}

/// Risposta di `claimPaidActivation`.
class EsitoAttivazione {
  const EsitoAttivazione({
    required this.stato,
    required this.season,
    required this.needsOnboarding,
  });

  /// `null` se il server ha risposto uno stato che questo client non conosce.
  final StatoAttivazione? stato;
  final String? season;

  /// Lo dice il SERVER, sulla base di `rosterCompletato`: la rosa è il vero
  /// passo successivo, e non è una cosa che il client possa dedurre.
  final bool needsOnboarding;

  /// `true` quando il profilo di gioco esiste ormai di sicuro lato server.
  bool get profiloCreato =>
      stato == StatoAttivazione.attivato || stato == StatoAttivazione.giaAttivo;

  static EsitoAttivazione fromMap(Map<String, dynamic> data) =>
      EsitoAttivazione(
        stato: StatoAttivazione.daStringa(data['status']?.toString()),
        season: data['season']?.toString(),
        // Fail-safe a `true`: davanti a una risposta monca è meglio far vedere
        // l'onboarding una volta di troppo che saltarlo a chi non ha ancora
        // una rosa e finirebbe in una home vuota.
        needsOnboarding: data['needsOnboarding'] != false,
      );
}
