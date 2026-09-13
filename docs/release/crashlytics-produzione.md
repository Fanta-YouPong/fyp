# Crashlytics in produzione

**Decisione del titolare: 2026-09-07** (decisione 6 delle 28 di lancio, issue
#49). Registrata qui il 2026-09-12, insieme al codice che la applica.

## La decisione

Crashlytics raccoglie i crash **anche in produzione**, non solo in beta.

Fino al 2026-09-12 la raccolta si accendeva solo nel flavor beta
(`lib/main.dart`, `env == kEnvBeta`). La release 2.0.0 sul test chiuso di Play
non registrava nessun crash, e un'eccezione Dart non intercettata in
produzione non aveva un handler globale.

## Chi raccoglie

| | beta | produzione |
|---|---|---|
| profile / release su Android e iOS | sì | **sì** |
| debug (`flutter run`) | no, e la raccolta viene **spenta** | no, e la raccolta viene **spenta** |
| web | no, il plugin non esiste | no |

E in nessun caso **chi li ha spenti** dal Profilo, sezione «Diagnostica»,
voce «Rapporti sui crash» (aggiunta il 2026-09-13). La raccolta poggia sul
legittimo interesse, e quell'interruttore è il modo di esercitare
l'opposizione (art. 21) su un singolo telefono. Vale per l'installazione, non
per l'account, come Crashlytics. Spegnendolo si cancellano anche i rapporti
rimasti sul telefono e non ancora inviati; se la scelta salvata non si riesce a
leggere, in quella sessione non si raccoglie.

Le regole e i motivi stanno in `lib/core/diagnostics/crash_reporting.dart`.
Il manifest Android e l'`Info.plist` tengono la raccolta spenta di default: è
il codice che la accende.

## Cosa arriva a Crashlytics

- i crash nativi (Android, iOS) che il SDK intercetta da solo;
- gli errori del framework Flutter (`FlutterError.onError`);
- ogni altro errore Dart non intercettato, compresi i `Future` falliti senza
  `catch` (`PlatformDispatcher.instance.onError`).

Tutti come **fatali**. Gli errori già gestiti dall'app e scritti con
`debugPrint` (pulizia al logout, notifiche) **non** arrivano: sono scelte di
gestione, non crash, e renderli visibili è un lavoro a sé.

## Decisione collegata: nessun offuscamento

Il 2026-09-07 è stato deciso anche **nessun minify e nessun `--obfuscate`**
per la prima release (#52), anche per questo motivo: le tracce Dart arrivano
leggibili senza caricare file di simboli.

## Cosa manca, e in che ordine

Il codice su `main` non raccoglie niente finché una build che lo contiene non
arriva sui telefoni. Prima di **caricare su Play** la prossima release:

1. **Data Safety** su Play Console: dichiarare «Log degli arresti anomali» e
   «Diagnostica» come dati raccolti (#14). Play pretende che la dichiarazione
   corrisponda a ciò che l'app fa.
2. **Informativa privacy del sito** (`fyp-site`, `src/app/privacy`): oggi cita
   Firebase solo per l'autenticazione.

E prima del **primo archive iOS distribuito** (#47):

3. la fase di build che carica i **dSYM**. Senza, i crash nativi iOS arrivano
   senza simboli; gli errori Dart restano leggibili. I dSYM di una build già
   uscita si possono caricare anche dopo.
