import 'package:flutter/foundation.dart';

import '../constants/store_links.dart';

/// Piattaforma su cui l'app gira, ridotta a ciò che serve per scegliere lo
/// store. Un enum nostro e non `TargetPlatform` perché questo file resti PURO:
/// il confronto di versioni deve essere verificabile senza binding Flutter.
enum PiattaformaStore { android, ios, altra }

/// Requisito di aggiornamento pubblicato dal backend.
///
/// **Tutti i campi sono facoltativi, e non per pigrizia.** Il gate è
/// *fail open*: finché il backend non dichiara un minimo, o lo dichiara in una
/// forma che non sappiamo leggere, l'app resta usabile. L'alternativa —
/// bloccare quando non si sa — trasformerebbe un errore di battitura nella
/// console admin, o un documento non ancora creato, nel blocco dell'intera
/// base utenti: un rischio molto più grande di quello che il controllo di
/// versione serve a coprire.
@immutable
class UpdateRequirement {
  const UpdateRequirement({
    this.minVersion,
    this.minBuild,
    this.titolo,
    this.messaggio,
    this.androidUrl,
    this.iosUrl,
    this.novita = const [],
  });

  /// Versione semantica minima ammessa, es. `"1.2.0"`.
  final String? minVersion;

  /// Numero di build minimo ammesso. È `versionCode` su Android e
  /// `CFBundleVersion` su iOS: entrambi derivano dallo stesso `+N` di
  /// `pubspec.yaml`, quindi è un intero unico e monotòno per le due
  /// piattaforme.
  final int? minBuild;

  /// Testi facoltativi: se mancano, il muro usa i propri.
  final String? titolo;
  final String? messaggio;

  /// Indirizzi di store dichiarati dal backend. Servono a coprire il caso in
  /// cui l'indirizzo derivato dal package name non sia quello giusto (per
  /// esempio su iOS, dove l'id numerico dell'App Store non è ricavabile dal
  /// bundle identifier).
  final String? androidUrl;
  final String? iosUrl;

  /// Righe «Cosa c'è di nuovo» scritte dal pannello (al massimo sei). Vuoto
  /// ⇒ la schermata non mostra il riquadro.
  final List<String> novita;

  /// `true` quando il documento non chiede nulla: nessuna soglia da
  /// confrontare, quindi nessun blocco possibile.
  bool get vuoto => minVersion == null && minBuild == null;

  /// Legge il requisito dal documento di configurazione.
  ///
  /// Nessun campo è obbligatorio e nessun valore malformato è fatale: un
  /// `minBuild` scritto come stringa (`"7"`) si legge lo stesso, uno scritto
  /// come `"presto"` si ignora. Un documento che non contiene nulla di
  /// riconoscibile produce `null`, cioè «nessun requisito».
  static UpdateRequirement? fromConfig(Map<String, dynamic>? data) {
    if (data == null) return null;

    final requisito = UpdateRequirement(
      // Una soglia che non si riesce a leggere NON è una soglia: si scarta
      // qui, così `vuoto` dice il vero e chi legge `requisito != null` sa che
      // esiste davvero una politica applicabile. Prima sopravviveva come
      // stringa, il confronto poi si rifiutava di decidere — stesso esito, ma
      // per due passaggi invece che per uno, e con un oggetto in giro che
      // sembrava una regola senza esserlo.
      // `minAppVersion` e' il nome che scrive il pannello admin (gestfyp
      // `adminSetAppMode`), che riscrive l'intero documento: senza leggerlo,
      // la soglia non si potrebbe mai impostare da li'. `minVersion` resta il
      // nome del contratto dell'app e, se ci sono entrambi, vince.
      minVersion:
          _versioneLeggibile(data['minVersion']) ??
          _versioneLeggibile(data['minAppVersion']),
      minBuild: _intero(data['minBuild']),
      titolo: _stringaNonVuota(data['updateTitolo']),
      messaggio: _stringaNonVuota(data['updateMessaggio']),
      androidUrl: _stringaNonVuota(data['androidStoreUrl']),
      iosUrl: _stringaNonVuota(data['iosStoreUrl']),
      novita: _righe(data['updateNovita']),
    );
    return requisito.vuoto ? null : requisito;
  }

  /// Forma serializzabile, speculare a [fromConfig]. La copia su disco che la
  /// usava e' stata tolta (fail open stretto): resta per la prova di andata e
  /// ritorno dei nomi dei campi.
  Map<String, dynamic> toJson() => {
    if (minVersion != null) 'minVersion': minVersion,
    if (minBuild != null) 'minBuild': minBuild,
    if (titolo != null) 'updateTitolo': titolo,
    if (messaggio != null) 'updateMessaggio': messaggio,
    if (androidUrl != null) 'androidStoreUrl': androidUrl,
    if (iosUrl != null) 'iosStoreUrl': iosUrl,
    if (novita.isNotEmpty) 'updateNovita': novita,
  };

  /// Una versione dichiarata, ma solo se è confrontabile.
  static String? _versioneLeggibile(Object? raw) {
    final testo = _stringaNonVuota(raw);
    return parseVersione(testo) == null ? null : testo;
  }

  static String? _stringaNonVuota(Object? raw) {
    if (raw is! String) return null;
    final pulita = raw.trim();
    return pulita.isEmpty ? null : pulita;
  }

  /// Righe di testo da una lista: si tengono le stringhe non vuote, al
  /// massimo sei. Qualunque altra forma vale «nessuna novità».
  static List<String> _righe(Object? raw) {
    if (raw is! List) return const [];
    return List.unmodifiable(
      raw.map(_stringaNonVuota).whereType<String>().take(6),
    );
  }

  static int? _intero(Object? raw) => switch (raw) {
    final int n => n,
    final num n => n.toInt(),
    final String s => int.tryParse(s.trim()),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is UpdateRequirement &&
      other.minVersion == minVersion &&
      other.minBuild == minBuild &&
      other.titolo == titolo &&
      other.messaggio == messaggio &&
      other.androidUrl == androidUrl &&
      other.iosUrl == iosUrl &&
      listEquals(other.novita, novita);

  @override
  int get hashCode => Object.hash(
    minVersion,
    minBuild,
    titolo,
    messaggio,
    androidUrl,
    iosUrl,
    Object.hashAll(novita),
  );
}

/// Riduce una versione a numeri confrontabili. PURA.
///
/// **Il suffisso di pre-release esiste davvero in questo progetto.** Il flavor
/// `beta` dichiara `versionNameSuffix = "-beta"` in
/// `android/app/build.gradle.kts`, quindi su beta `PackageInfo.version` vale
/// `"1.0.0-beta"`. Fermarsi al primo pezzo non numerico escluderebbe l'intera
/// base di collaudo dal proprio stesso controllo. Il suffisso si taglia: la
/// beta **è** quella versione, marcata.
///
/// Restituisce `null` quando non c'è nulla di numerico da confrontare: è il
/// segnale che il chiamante deve lasciar passare, non bloccare.
List<int>? parseVersione(String? raw) {
  if (raw == null) return null;
  var testo = raw.trim();
  if (testo.isEmpty) return null;

  // Si tiene solo il «core» semver: `1.2.3-beta+45` ⇒ `1.2.3`.
  for (final separatore in const ['-', '+', ' ']) {
    final taglio = testo.indexOf(separatore);
    if (taglio >= 0) testo = testo.substring(0, taglio);
  }
  if (testo.isEmpty) return null;

  final numeri = <int>[];
  for (final pezzo in testo.split('.')) {
    final n = int.tryParse(pezzo.trim());
    if (n == null || n < 0) return null;
    numeri.add(n);
  }
  return numeri.isEmpty ? null : numeri;
}

/// Confronta due versioni semantiche. PURA.
///
/// `< 0` se [a] precede [b], `0` se equivalenti, `> 0` se la segue. `null` se
/// una delle due non è leggibile — e allora non si decide nulla.
///
/// I livelli mancanti valgono zero, così `1.2` e `1.2.0` sono la stessa cosa:
/// il backend prima o poi scriverà `"1.2"`, e non deve diventare un caso a sé.
int? confrontaVersioni(String? a, String? b) {
  final sinistra = parseVersione(a);
  final destra = parseVersione(b);
  if (sinistra == null || destra == null) return null;

  final livelli = sinistra.length > destra.length
      ? sinistra.length
      : destra.length;
  for (var i = 0; i < livelli; i++) {
    final x = i < sinistra.length ? sinistra[i] : 0;
    final y = i < destra.length ? destra[i] : 0;
    if (x != y) return x < y ? -1 : 1;
  }
  return 0;
}

/// Decide se l'app installata è sotto il minimo richiesto. PURA.
///
/// Blocca solo quando lo SA: basta che una delle due soglie sia superata
/// perché blocchi, ma una soglia illeggibile — o una versione installata che
/// non si riesce a interpretare — non blocca nulla. È la stessa asimmetria del
/// documento di manutenzione: il dubbio lascia l'app aperta.
bool aggiornamentoObbligatorio({
  required String? versioneInstallata,
  required String? buildInstallata,
  required UpdateRequirement? requisito,
}) {
  if (requisito == null || requisito.vuoto) return false;

  final confrontoVersione = confrontaVersioni(
    versioneInstallata,
    requisito.minVersion,
  );
  if (confrontoVersione != null && confrontoVersione < 0) return true;

  final minBuild = requisito.minBuild;
  final buildCorrente = int.tryParse((buildInstallata ?? '').trim());
  if (minBuild != null && buildCorrente != null && buildCorrente < minBuild) {
    return true;
  }

  return false;
}

/// Indirizzo dello store da aprire, o `null` se non se ne conosce uno.
///
/// **Non inventa indirizzi**, e riusa quelli che il progetto ha già deciso in
/// [StoreLinks]. Quel file porta la regola con sé — «un link sbagliato è peggio
/// di un link assente» — ed è la stessa che vale qui, dove il pulsante è
/// l'unica via d'uscita da un muro:
///
/// - **Android prod**: l'indirizzo di Play deriva dal package di produzione,
///   quindi è noto anche prima della pubblicazione.
/// - **Android beta**: `com.mav.fyp.beta` è un'app SIDELOADED e non ha alcuna
///   scheda su Play. L'indirizzo di prod porterebbe a un'app *diversa*, ed è
///   esattamente il link sbagliato che quella regola vieta: qui non se ne
///   restituisce nessuno, e il muro mostra le istruzioni. Se il canale di
///   distribuzione beta avrà un indirizzo, il backend può dichiararlo.
/// - **iOS**: [StoreLinks.appStore], la scheda App Store esistente (Apple ID
///   6751298249) che questa app aggiorna.
///
/// Un indirizzo dichiarato dal backend ha sempre la precedenza: è la via per
/// correggere qualsiasi di questi casi senza un rilascio.
String? indirizzoStore({
  required PiattaformaStore piattaforma,
  required String? packageName,
  UpdateRequirement? requisito,
}) {
  final dichiarato = switch (piattaforma) {
    PiattaformaStore.android => requisito?.androidUrl,
    PiattaformaStore.ios => requisito?.iosUrl,
    PiattaformaStore.altra => null,
  };
  if (dichiarato != null) return dichiarato;

  return switch (piattaforma) {
    PiattaformaStore.android =>
      packageName?.trim() == kAndroidPackageProd ? StoreLinks.playStore : null,
    PiattaformaStore.ios => StoreLinks.appStore,
    PiattaformaStore.altra => null,
  };
}
