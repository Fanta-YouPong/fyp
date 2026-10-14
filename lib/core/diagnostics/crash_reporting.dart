import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/environment.dart';

/// Se Crashlytics raccoglie in questa esecuzione. PURA.
///
/// ── LA DECISIONE ────────────────────────────────────────────────────────────
///
/// Il 2026-09-07 il titolare ha deciso di accendere Crashlytics **anche in
/// produzione** (decisione 6, issue #49; registrata in
/// `docs/release/crashlytics-produzione.md`). Fino a qui si attivava solo
/// nel flavor beta: un crash nell'app che gli iscritti usano davvero non
/// lasciava traccia da nessuna parte.
///
/// ── LE QUATTRO ESCLUSIONI ───────────────────────────────────────────────────
///
///   web     il plugin non lo supporta;
///   debug   `flutter run` sul telefono di chi sviluppa: ogni errore voluto o
///           a metà lavoro finirebbe mescolato ai crash veri, e in un progetto
///           di produzione. Profile e release invece raccolgono, perché sono
///           ciò che arriva a tester e utenti;
///   env     solo i due ambienti noti. Un valore imprevisto non raccoglie:
///           la guardia d'ambiente lo avrebbe già fermato, ma qui non si
///           presume;
///   utente  chi li ha spenti dal Profilo. La raccolta poggia sul legittimo
///           interesse, e l'art. 21 dà il diritto di opporsi: senza un modo
///           di esercitarlo su questo telefono, quel diritto esisteva solo
///           sulla carta (l'informativa dell'app lo diceva apertamente).
bool crashlyticsDaAttivare({
  required String env,
  required bool web,
  required bool debug,
  bool spentiDallUtente = false,
}) {
  if (web || debug || spentiDallUtente) return false;
  return env == kEnvBeta || env == kEnvProd;
}

/// La scelta dell'utente, salvata sul dispositivo.
///
/// Sul dispositivo e non sul profilo, perché è sul dispositivo che vive
/// Crashlytics: raccoglie per INSTALLAZIONE, con un identificativo che non è
/// quello dell'account. Una scelta legata al profilo spegnerebbe i rapporti
/// su un telefono dopo il login e li lascerebbe accesi prima — cioè proprio
/// nei primi secondi di avvio, dove i crash sono più probabili.
abstract interface class PreferenzaRapportiCrash {
  Future<bool> leggiSpenti();
  Future<void> scriviSpenti(bool spenti);
}

/// L'implementazione vera, su `shared_preferences`.
class SharedPrefsRapportiCrash implements PreferenzaRapportiCrash {
  const SharedPrefsRapportiCrash();

  /// Assente vale «accesi»: il default è quello deciso dal titolare, e chi
  /// non ha mai toccato l'interruttore non ha espresso un'opposizione.
  static const String chiave = 'diagnostica.rapporti_crash_spenti';

  @override
  Future<bool> leggiSpenti() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(chiave) ?? false;
  }

  @override
  Future<void> scriviSpenti(bool spenti) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(chiave, spenti);
  }
}

/// Ciò che l'avvio ha deciso, e che l'interruttore cambia a caldo.
class _Configurazione {
  _Configurazione({
    required this.env,
    required this.web,
    required this.debug,
    required this.istanza,
    required this.preferenza,
  });

  final String env;
  final bool web;
  final bool debug;
  final FirebaseCrashlytics istanza;
  final PreferenzaRapportiCrash preferenza;

  /// Letto dagli handler a ogni errore, quindi lo spegnimento vale subito e
  /// non al prossimo avvio.
  bool attiva = false;
  bool handlerInstallati = false;
}

_Configurazione? _configurazione;

/// La libreria con cui il framework firma gli errori di caricamento delle
/// immagini (`ImageStreamCompleter.reportError`).
const String libreriaImmagini = 'image resource service';

/// Se un errore del framework va registrato come NON FATALE. PURA.
///
/// ── PERCHE' ──────────────────────────────────────────────────────────────────
///
/// Un'immagine che non carica non chiude l'app: il framework intercetta
/// l'errore, lo passa a `FlutterError.onError` e il widget si disegna senza
/// immagine. Contarlo come arresto anomalo falsava «utenti senza arresti
/// anomali»: nella 2.0.1 le prime voci di Crashlytics, su Android e iOS, erano
/// tutte avatar di DiceBear — `429` (troppe richieste), `SocketException`
/// (telefono senza rete), `HttpException` (connessione chiusa a metà).
///
/// ── PERCHE' TUTTA LA LIBRERIA E NON L'ELENCO DELLE ECCEZIONI ────────────────
///
/// Qualunque cosa la firmi — rete, immagine corrotta, file mancante — ha la
/// stessa conseguenza: un'immagine assente, non un crash. L'errore NON si
/// perde: arriva a Crashlytics come non fatale, con la sua traccia, e se è un
/// bug vero lo si vede lo stesso. Tutto il resto resta fatale com'era.
bool erroreNonFatale(FlutterErrorDetails details) =>
    details.library == libreriaImmagini;

/// Accende (o spegne esplicitamente) Crashlytics e installa i due handler
/// globali degli errori.
///
/// ── PERCHE' ANCHE LO SPEGNIMENTO ESPLICITO ──────────────────────────────────
///
/// Il manifest Android e l'`Info.plist` tengono la raccolta spenta di default,
/// e resta cosi': e' il codice a decidere. Ma `setCrashlyticsCollectionEnabled`
/// e' PERSISTENTE sul dispositivo. Chi installa una build profile (che
/// raccoglie) e poi lancia `flutter run` in debug sullo stesso telefono si
/// ritroverebbe la raccolta accesa ereditata. Quindi nei casi esclusi si
/// spegne, invece di non toccare niente.
///
/// ── E I RAPPORTI GIA' SUL TELEFONO ──────────────────────────────────────────
///
/// Con la raccolta spenta, l'SDK nativo continua a scrivere su disco i crash
/// che intercetta: non li invia, ma li tiene per un eventuale invio manuale.
/// Per chi ha spento l'interruttore quei file non devono partire mai, quindi
/// si cancellano a ogni avvio in cui la raccolta è spenta.
///
/// ── SE LA PREFERENZA NON SI LEGGE ───────────────────────────────────────────
///
/// Non si raccoglie, per quella sessione. L'errore opposto — raccogliere
/// perché non si sa se l'utente si è opposto — è quello che non si può
/// rimediare dopo: un rapporto inviato non torna indietro.
///
/// ── I DUE HANDLER ───────────────────────────────────────────────────────────
///
///   `FlutterError.onError`              gli errori del framework: build,
///                                       layout, gesture;
///   `PlatformDispatcher.instance.onError`  tutto il resto che nessuno ha
///                                       intercettato, compresi i `Future`
///                                       falliti senza `catch`.
///
/// Senza il secondo, un'eccezione in una callback asincrona non arriva a
/// Crashlytics: e' la parte che si perde piu' spesso.
///
/// [crashlytics] e [preferenza] sono iniettabili solo per le prove.
Future<void> configuraCrashReporting({
  required String env,
  bool web = kIsWeb,
  bool debug = kDebugMode,
  FirebaseCrashlytics? crashlytics,
  PreferenzaRapportiCrash? preferenza,
}) async {
  if (web) {
    _configurazione = null;
    return;
  }
  final c = _Configurazione(
    env: env,
    web: web,
    debug: debug,
    istanza: crashlytics ?? FirebaseCrashlytics.instance,
    preferenza: preferenza ?? const SharedPrefsRapportiCrash(),
  );
  _configurazione = c;

  bool spenti;
  try {
    spenti = await c.preferenza.leggiSpenti();
  } catch (_) {
    spenti = true;
  }
  await _applica(
    c,
    attiva: crashlyticsDaAttivare(
      env: env,
      web: web,
      debug: debug,
      spentiDallUtente: spenti,
    ),
  );
}

/// Cambia la scelta dell'utente e la applica subito.
///
/// Prima si SALVA, poi si applica: se l'app si chiude fra le due cose, al
/// prossimo avvio vale comunque la scelta appena fatta. L'ordine inverso
/// lascerebbe una raccolta spenta per un minuto e riaccesa per sempre.
///
/// Chiamata prima di [configuraCrashReporting] (o su web) salva soltanto: la
/// preferenza sarà letta al prossimo avvio.
Future<void> impostaRapportiCrash(
  bool attivi, {
  PreferenzaRapportiCrash? preferenza,
}) async {
  final c = _configurazione;
  final pref = preferenza ?? c?.preferenza ?? const SharedPrefsRapportiCrash();
  await pref.scriviSpenti(!attivi);
  if (c == null) return;
  await _applica(
    c,
    attiva: crashlyticsDaAttivare(
      env: c.env,
      web: c.web,
      debug: c.debug,
      spentiDallUtente: !attivi,
    ),
  );
}

Future<void> _applica(_Configurazione c, {required bool attiva}) async {
  c.attiva = attiva;
  await c.istanza.setCrashlyticsCollectionEnabled(attiva);
  if (!attiva) {
    await c.istanza.deleteUnsentReports();
    return;
  }
  if (c.handlerInstallati) return;
  c.handlerInstallati = true;

  // Gli handler si installano UNA volta e guardano `attiva` a ogni errore:
  // riassegnarli a ogni cambio lascerebbe, per un istante, un errore senza
  // nessuno che lo presenti.
  FlutterError.onError = (details) {
    if (c.attiva) {
      if (erroreNonFatale(details)) {
        c.istanza.recordFlutterError(details);
      } else {
        c.istanza.recordFlutterFatalError(details);
      }
    } else {
      FlutterError.presentError(details);
    }
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    if (!c.attiva) return false;
    c.istanza.recordError(error, stack, fatal: true);
    return true;
  };
}

/// Registra un guasto NON FATALE: l'app prosegue, ma la traccia non si perde.
///
/// Serve dove il codice DEGRADA invece di cadere — un documento remoto di
/// forma inattesa che viene assorbito con un default (#50). Un degrado muto
/// e' peggio di un crash: il crash almeno si vede, il default no, e il dato
/// sbagliato viene mostrato all'utente come se fosse vero.
///
/// Passa dalla stessa configurazione dei due handler globali, quindi rispetta
/// da sola le quattro esclusioni: web, debug, ambiente ignoto e soprattutto
/// l'interruttore del Profilo. Prima dell'avvio (o con la raccolta spenta)
/// non fa nulla e non solleva.
///
/// Chi chiama non deve MAI passare valori dei campi: quelli sono dati di un
/// utente e non hanno motivo di lasciare il telefono.
/// ── PERCHE' DUE RETI E NON UNA ──────────────────────────────────────────────
///
/// `recordError` e' `async`: il suo Future viene scartato qui, e un guasto del
/// canale (`MissingPluginException`, `PlatformException`) diventerebbe un
/// errore asincrono non intercettato. Quello finisce in
/// `PlatformDispatcher.onError`, che richiama `recordError` con `fatal: true`
/// — cioe' il guasto del canale rientrerebbe nel canale guasto. Il `catchError`
/// copre il fallimento asincrono, il `try` quello sincrono al momento della
/// chiamata: una segnalazione diagnostica non deve poter rompere l'app che sta
/// diagnosticando.
void registraNonFatale(Object errore, {StackTrace? stack}) {
  final c = _configurazione;
  if (c == null || !c.attiva) return;
  try {
    c.istanza
        .recordError(errore, stack ?? StackTrace.current, fatal: false)
        .catchError((_) {});
  } catch (_) {
    // Volutamente muto: qui non c'e' nessun posto migliore dove andare.
  }
}

/// Solo per le prove: dimentica la configurazione dell'avvio.
@visibleForTesting
void azzeraCrashReportingPerProve() => _configurazione = null;

/// Ciò che l'interruttore del Profilo legge e cambia.
///
/// Interfaccia a sé perché la sezione del Profilo si possa provare senza
/// Firebase e senza `shared_preferences`, come le altre sezioni della pagina.
abstract interface class ControlloRapportiCrash {
  Future<bool> attivi();
  Future<void> imposta(bool attivi);
}

/// L'implementazione vera: la preferenza salvata e [impostaRapportiCrash].
class ControlloRapportiCrashPredefinito implements ControlloRapportiCrash {
  const ControlloRapportiCrashPredefinito({
    this.preferenza = const SharedPrefsRapportiCrash(),
  });

  final PreferenzaRapportiCrash preferenza;

  @override
  Future<bool> attivi() async => !(await preferenza.leggiSpenti());

  @override
  Future<void> imposta(bool attivi) =>
      impostaRapportiCrash(attivi, preferenza: preferenza);
}
