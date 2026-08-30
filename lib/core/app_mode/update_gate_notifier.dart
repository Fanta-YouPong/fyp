import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../router/auth_notifier.dart';
import 'app_mode_notifier.dart';
import 'update_requirement.dart';

/// Identità del binario installato, ridotta a ciò che serve al confronto.
typedef DatiPacchetto = ({
  String versione,
  String build,
  String packageName,
  PiattaformaStore piattaforma,
});

/// Memoria su disco dell'ultimo requisito conosciuto.
///
/// Esiste per un motivo preciso e non per prestazioni: le regole di Firestore
/// su `config/{docId}` richiedono `isSignedIn()`, quindi **da sloggati il
/// requisito non è leggibile**. Senza una copia locale, chi apre una versione
/// troppo vecchia potrebbe registrarsi e usare le schermate di autenticazione
/// prima che qualcuno gli dica che deve aggiornare. Con la copia, dal secondo
/// avvio in poi il muro c'è subito — anche sloggati, anche senza rete.
abstract interface class ArchivioRequisito {
  Future<UpdateRequirement?> leggi();
  Future<void> scrivi(UpdateRequirement? requisito);
}

/// Implementazione su [SharedPreferences], già dipendenza del progetto.
class ArchivioRequisitoPrefs implements ArchivioRequisito {
  ArchivioRequisitoPrefs({SharedPreferences? prefs}) : _override = prefs;

  static const chiave = 'fyp.aggiornamento.requisito';

  /// Chiave del momento in cui la copia e' stata scritta.
  static const chiaveData = 'fyp.aggiornamento.salvatoIl';

  /// Oltre questo tempo la copia scade e vale come «nessun requisito».
  ///
  /// E' la valvola di sicurezza del *fail open*, e serve a un caso preciso.
  /// Il muro copre anche `/login`, e `config/appMode` si legge solo da
  /// autenticati: chi resta bloccato e nel frattempo perde la sessione non
  /// puo' piu' rientrare, quindi non puo' nemmeno ricevere la notizia che
  /// l'admin ha RITIRATO la soglia. Senza scadenza una soglia pubblicata per
  /// sbaglio resterebbe addosso per sempre. Con la scadenza, il blocco decade
  /// da solo e l'app torna usabile.
  ///
  /// Sette giorni: abbastanza perche' un aggiornamento vero non venga
  /// aggirato semplicemente aspettando, abbastanza poco perche' un errore non
  /// diventi definitivo.
  static const scadenza = Duration(days: 7);

  final SharedPreferences? _override;

  Future<SharedPreferences> get _prefs async =>
      _override ?? await SharedPreferences.getInstance();

  @override
  Future<UpdateRequirement?> leggi() async {
    final prefs = await _prefs;
    final grezzo = prefs.getString(chiave);
    if (grezzo == null || grezzo.isEmpty) return null;

    final salvatoIl = prefs.getInt(chiaveData);
    if (salvatoIl == null) return null; // copia senza data: non ci si fida
    final eta = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(salvatoIl),
    );
    // Anche una data nel FUTURO scarta la copia: l'orologio del telefono non
    // e' attendibile, e nel dubbio si lascia l'app aperta.
    if (eta.isNegative || eta > scadenza) return null;

    try {
      final decodificato = jsonDecode(grezzo);
      if (decodificato is! Map) return null;
      return UpdateRequirement.fromConfig(
        Map<String, dynamic>.from(decodificato),
      );
    } catch (_) {
      // Copia illeggibile: vale come "nessun requisito". Non si blocca l'app
      // per un file di preferenze corrotto.
      return null;
    }
  }

  @override
  Future<void> scrivi(UpdateRequirement? requisito) async {
    final prefs = await _prefs;
    if (requisito == null) {
      await prefs.remove(chiave);
      await prefs.remove(chiaveData);
      return;
    }
    await prefs.setString(chiave, jsonEncode(requisito.toJson()));
    await prefs.setInt(chiaveData, DateTime.now().millisecondsSinceEpoch);
  }
}

/// Decide se l'app installata è troppo vecchia per essere usata.
///
/// ## Perché non è una rotta
///
/// Il muro dell'aggiornamento deve coprire anche `/login` e `/register`, cioè
/// deve valere da sloggati, e non deve poter essere aggirato navigando. Le due
/// forme già presenti nel repository sono la rotta (manutenzione, account
/// bloccato) e la sovrapposizione ([ConnectionGate]). Qui vince la seconda: il
/// gate della manutenzione vive dentro `resolveRedirect`, che è una funzione
/// pura e molto collaudata, e infilarci un terzo stato globale significherebbe
/// riscrivere l'ordine delle sue decisioni. La sovrapposizione invece si
/// aggiunge sopra il router senza toccarlo, non produce cicli di navigazione e
/// non ha una rotta che qualcuno possa raggiungere per sbaglio.
///
/// ## Fail open, sempre
///
/// Non sapere non è mai motivo di blocco: niente requisito, requisito
/// illeggibile, disco non disponibile, utente sloggato al primo avvio ⇒ l'app
/// si usa. Il controllo di versione protegge il backend da client incompatibili;
/// se il controllo stesso non funziona, il danno di lasciar passare è molto
/// minore del danno di bloccare tutti.
class UpdateGateNotifier extends ChangeNotifier implements AppReadiness {
  UpdateGateNotifier({
    required AppModeNotifier appMode,
    Future<DatiPacchetto> Function()? leggiPacchetto,
    ArchivioRequisito? archivio,
    this.budget = const Duration(seconds: 2),
  }) : _appMode = appMode,
       _leggiPacchetto = leggiPacchetto ?? _pacchettoDaPiattaforma,
       _archivio = archivio ?? ArchivioRequisitoPrefs() {
    _appMode.addListener(_onAppMode);
  }

  final AppModeNotifier _appMode;
  final Future<DatiPacchetto> Function() _leggiPacchetto;
  final ArchivioRequisito _archivio;

  /// Tempo massimo concesso alla lettura locale (pacchetto + disco) prima di
  /// sbloccare comunque l'avvio. Una `SharedPreferences` che non risponde non
  /// deve tenere l'app sul loader.
  final Duration budget;

  DatiPacchetto? _pacchetto;
  UpdateRequirement? _requisito;
  bool _pronto = false;
  bool _disposed = false;

  /// Requisito attualmente in vigore, dal documento o dalla copia su disco.
  UpdateRequirement? get requisito => _requisito;

  /// **La** domanda: l'app installata è sotto il minimo?
  ///
  /// Su **web non blocca mai**, ed è una scelta, non una dimenticanza. Il muro
  /// esiste per portare l'utente allo store; sul web uno store non c'è, e la
  /// pagina si aggiorna da sé al caricamento successivo. Bloccare lì
  /// significherebbe mostrare una schermata senza alcuna azione possibile —
  /// esattamente il «pulsante che non porta da nessuna parte» che questo
  /// lavoro evita ovunque. Fuori dal muro non cambia nulla: la validazione
  /// vera delle scritture resta comunque server-side.
  bool get deveAggiornare =>
      _pronto &&
      _pacchetto?.piattaforma != PiattaformaStore.altra &&
      aggiornamentoObbligatorio(
        versioneInstallata: _pacchetto?.versione,
        buildInstallata: _pacchetto?.build,
        requisito: _requisito,
      );

  /// Indirizzo dello store da aprire, o `null` se non se ne conosce uno.
  String? get indirizzo => _pacchetto == null
      ? null
      : indirizzoStore(
          piattaforma: _pacchetto!.piattaforma,
          packageName: _pacchetto!.packageName,
          requisito: _requisito,
        );

  /// Versione installata, per la riga tecnica del muro.
  String? get versioneInstallata => _pacchetto == null
      ? null
      : '${_pacchetto!.versione}+${_pacchetto!.build}';

  @override
  bool get initialized => _pronto;

  /// Legge pacchetto e copia su disco. Da chiamare una volta all'avvio.
  ///
  /// Entrambe le letture sono locali e girano in parallelo con
  /// autenticazione e prefetch: il costo in tempo è il maggiore dei tre, non
  /// la somma.
  Future<void> avvia() async {
    // Il guasto si assorbe SU CIASCUNA lettura, non sulla coppia: le due
    // partono insieme, e un errore su quella che finisce per prima resterebbe
    // altrimenti senza gestore mentre si attende l'altra — cioè un errore
    // asincrono non catturato, che in un test fa fallire il caso e in
    // produzione finisce nel log come guasto non gestito.
    final pacchettoFuture = _leggiPacchetto().then<DatiPacchetto?>(
      (v) => v,
      onError: (Object e) {
        debugPrint('[update] pacchetto non leggibile: $e');
        return null;
      },
    );
    final archivioFuture = _archivio.leggi().then<UpdateRequirement?>(
      (v) => v,
      onError: (Object e) {
        debugPrint('[update] requisito ricordato non leggibile: $e');
        return null;
      },
    );

    try {
      // `Future.wait` e non `Future(() async {...})`: quest'ultimo passa da
      // `Timer.run`, che sotto il tempo finto dei widget test scatta solo se
      // qualcuno pompa un frame — e `avvia()` si attende, non si pompa.
      final letture = await Future.wait<Object?>([
        pacchettoFuture,
        archivioFuture,
      ]).timeout(budget);
      _pacchetto = letture[0] as DatiPacchetto?;
      _requisito = letture[1] as UpdateRequirement?;
    } on TimeoutException {
      // Nessun requisito noto ⇒ nessun blocco. Vedi «Fail open, sempre».
      debugPrint('[update] letture locali oltre il budget: proseguo aperto');
    }
    if (_disposed) return;
    _pronto = true;
    notifyListeners();
    // Il documento potrebbe essere già arrivato mentre si leggeva il disco.
    _onAppMode();
  }

  /// Il documento è la verità; il disco è solo la sua memoria.
  ///
  /// Si adotta il valore remoto **solo quando uno snapshot è davvero
  /// arrivato**: adottare l'assenza di requisito da un notifier che non ha
  /// ancora letto nulla (o che si è azzerato al logout) cancellerebbe la copia
  /// locale, cioè proprio la cosa che serve da sloggati.
  ///
  /// Adottare `null` a documento letto invece è giusto e necessario: è così
  /// che un blocco si TOGLIE quando l'admin ritira la soglia.
  void _onAppMode() {
    if (!_appMode.configLetta) return;
    final remoto = _appMode.requisitoAggiornamento;
    if (remoto == _requisito) return;
    _requisito = remoto;
    unawaited(_archivio.scrivi(remoto).catchError((Object _) {}));
    if (!_disposed) notifyListeners();
  }

  /// Nuovo tentativo dal gate d'avvio: qui non c'è nulla da riprovare in rete,
  /// si rilegge il locale.
  @override
  Future<void> retryResolution() async {
    _pronto = false;
    await avvia();
  }

  @override
  void dispose() {
    _disposed = true;
    _appMode.removeListener(_onAppMode);
    super.dispose();
  }
}

Future<DatiPacchetto> _pacchettoDaPiattaforma() async {
  final info = await PackageInfo.fromPlatform();
  return (
    versione: info.version,
    build: info.buildNumber,
    packageName: info.packageName,
    piattaforma: _piattaforma(),
  );
}

PiattaformaStore _piattaforma() {
  if (kIsWeb) return PiattaformaStore.altra;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => PiattaformaStore.android,
    TargetPlatform.iOS => PiattaformaStore.ios,
    _ => PiattaformaStore.altra,
  };
}
