import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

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

/// Decide se l'app installata è troppo vecchia per essere usata.
///
/// ## Perché non è una rotta
///
/// Il muro dell'aggiornamento deve coprire anche `/login` e `/register`, e non
/// deve poter essere aggirato navigando. Le due forme già presenti nel
/// repository sono la rotta (manutenzione, account bloccato) e la
/// sovrapposizione ([ConnectionGate]). Qui vince la seconda: il gate della
/// manutenzione vive dentro `resolveRedirect`, che è una funzione pura e molto
/// collaudata, e infilarci un terzo stato globale significherebbe riscriverne
/// l'ordine delle decisioni. La sovrapposizione si aggiunge sopra il router
/// senza toccarlo, non produce cicli di navigazione e non ha una rotta che
/// qualcuno possa raggiungere per sbaglio.
///
/// ## FAIL OPEN, in senso stretto
///
/// **Si blocca solo su una soglia LETTA IN QUESTA SESSIONE.** Non esiste una
/// copia su disco, e non è una semplificazione mancata: una copia che blocca è
/// una copia che decide *senza* aver potuto verificare la politica corrente,
/// cioè esattamente il caso che il requisito vieta — l'impossibilità di
/// validare la politica di versione minima non deve creare un blocco.
///
/// Il rischio non è teorico. Il muro copre anche `/login`, e `config/appMode`
/// si legge solo da autenticati: chi fosse bloccato da una copia locale e nel
/// frattempo perdesse la sessione non potrebbe più rientrare, quindi non
/// potrebbe **mai** ricevere la notizia che la soglia è stata ritirata. Una
/// soglia pubblicata per sbaglio diventerebbe definitiva.
///
/// È anche la semantica che questo repository ha già scelto per lo **stesso
/// documento**: [AppModeNotifier] è dichiaratamente fail-safe — «un errore di
/// lettura o una modalità sconosciuta valgono `normal`, così un problema di
/// rete sul documento non blocca i giocatori» — e non tiene alcuna copia.
///
/// **Conseguenza dichiarata:** un client troppo vecchio e non ancora
/// autenticato non viene fermato, perché la soglia non è leggibile. Raggiunge
/// login e registrazione — le uniche schermate che può raggiungere — e viene
/// fermato appena si autentica. Le scritture restano comunque validate dal
/// server.
class UpdateGateNotifier extends ChangeNotifier implements AppReadiness {
  UpdateGateNotifier({
    required AppModeNotifier appMode,
    Future<DatiPacchetto> Function()? leggiPacchetto,
    this.budget = const Duration(seconds: 2),
  }) : _appMode = appMode,
       _leggiPacchetto = leggiPacchetto ?? _pacchettoDaPiattaforma {
    _appMode.addListener(_onAppMode);
  }

  final AppModeNotifier _appMode;
  final Future<DatiPacchetto> Function() _leggiPacchetto;

  /// Tempo massimo concesso alla lettura del pacchetto prima di sbloccare
  /// comunque l'avvio. Un canale di piattaforma che non risponde non deve
  /// tenere l'app sulla schermata d'avvio.
  final Duration budget;

  DatiPacchetto? _pacchetto;
  bool _pronto = false;
  bool _disposed = false;

  /// La soglia in vigore, o `null` se non se ne conosce una **adesso**.
  ///
  /// Viene dal documento, e solo da lì. `configLetta` distingue «non lo so
  /// ancora» da «lo so, e non c'è nulla»: senza quella differenza un documento
  /// non ancora arrivato e uno ripulito dall'admin sarebbero indistinguibili.
  UpdateRequirement? get requisito =>
      _appMode.configLetta ? _appMode.requisitoAggiornamento : null;

  /// **La** domanda: l'app installata è sotto il minimo?
  ///
  /// Su **web non blocca mai**, ed è una scelta. Il muro esiste per portare
  /// allo store; sul web uno store non c'è, e la pagina si aggiorna da sé al
  /// caricamento successivo. Bloccare lì sarebbe una schermata senza alcuna
  /// azione possibile — il «pulsante che non porta da nessuna parte» che
  /// questo lavoro evita ovunque.
  bool get deveAggiornare =>
      _pronto &&
      _pacchetto?.piattaforma != PiattaformaStore.altra &&
      aggiornamentoObbligatorio(
        versioneInstallata: _pacchetto?.versione,
        buildInstallata: _pacchetto?.build,
        requisito: requisito,
      );

  /// Indirizzo dello store da aprire, o `null` se non se ne conosce uno.
  String? get indirizzo => _pacchetto == null
      ? null
      : indirizzoStore(
          piattaforma: _pacchetto!.piattaforma,
          packageName: _pacchetto!.packageName,
          requisito: requisito,
        );

  /// Versione installata, per la riga tecnica del muro.
  String? get versioneInstallata => _pacchetto == null
      ? null
      : '${_pacchetto!.versione}+${_pacchetto!.build}';

  @override
  bool get initialized => _pronto;

  /// Legge l'identità del binario. Da chiamare una volta all'avvio.
  ///
  /// È una lettura locale e gira in parallelo ad autenticazione e
  /// precaricamento: il costo in tempo è il maggiore dei tre, non la somma.
  Future<void> avvia() async {
    try {
      _pacchetto = await _leggiPacchetto().timeout(budget);
    } catch (error) {
      // Senza sapere che versione si ha non si blocca nulla: il confronto di
      // una versione assente non decide, e chi non decide lascia passare.
      debugPrint('[update] pacchetto non determinato: $error');
    }
    if (_disposed) return;
    _pronto = true;
    notifyListeners();
  }

  /// Il requisito si legge direttamente dal notifier della modalità: non c'è
  /// nulla da copiare, quindi nulla che possa restare indietro.
  void _onAppMode() {
    if (!_disposed) notifyListeners();
  }

  /// Nuovo tentativo dal gate d'avvio: qui non c'è nulla da riprovare in rete,
  /// si rilegge il pacchetto.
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
