/// Guardia di ambiente fail-fast (BLK-02).
///
/// Il flavor Gradle e il define `FYP_ENV` erano due selettori indipendenti:
/// `--flavor beta` senza `--dart-define=FYP_ENV=beta` produceva un'app
/// marchiata "FYP Beta", installata come `com.mav.fyp.beta`, che inizializzava
/// Firebase **produzione**. Il Profilo mostrava l'ambiente leggendo il define,
/// quindi confermava "prod" e nemmeno l'ispezione manuale se ne accorgeva.
///
/// La fonte canonica non può essere un secondo define, perché sarebbe
/// altrettanto omissibile. È il `packageName` a runtime: deriva da
/// `applicationIdSuffix` del flavor, quindi descrive come l'APK è stato
/// effettivamente costruito e non è falsificabile dal comando di build.
library;

/// Suffisso applicato dal flavor `beta` in `android/app/build.gradle.kts`.
const String kBetaPackageSuffix = '.beta';

const String kEnvBeta = 'beta';
const String kEnvProd = 'prod';

/// Ambiente degli emulatori locali fuori da Android (in pratica: il web di
/// sviluppo). Non si dichiara con `FYP_ENV`: discende solo da
/// `USE_FIREBASE_EMULATORS`, vedi [resolveFypEnvironment].
const String kEnvEmulator = 'emulatore';

/// Progetto degli emulatori: lo stesso con cui gestfyp avvia gli emulatori e
/// gira i test delle Functions. Il prefisso `demo-` impedisce all'SDK
/// qualsiasi contatto con Google, e le sue opzioni non hanno chiavi vere.
const String kEmulatorProjectId = 'demo-fyp';

/// Commit da cui è stata costruita la build, iniettato dalla riga di comando:
/// `--dart-define=GIT_SHA=$(git rev-parse --short HEAD)`.
///
/// REL-02/DAT-02: senza questo, una segnalazione di un tester riportava solo
/// "v0.1.0 (build 1)" e non era collegabile a un commit immutabile. Vuoto
/// quando non passato, così le build locali non mentono dichiarando uno SHA
/// che non hanno.
const String kGitSha = String.fromEnvironment('GIT_SHA');

/// Etichetta dello SHA per la UI diagnostica.
String get gitShaLabel => kGitSha.isEmpty ? 'non tracciato' : kGitSha;

/// Progetto Firebase ammesso per ciascun ambiente. Una build beta può
/// inizializzare solo `fanta-youpong-beta`, una build prod solo
/// `fanta-youpong`.
const Map<String, String> _projectIdPerEnv = {
  kEnvBeta: 'fanta-youpong-beta',
  kEnvProd: 'fanta-youpong',
  kEnvEmulator: kEmulatorProjectId,
};

/// Ambienti che `FYP_ENV` può dichiarare. L'emulatore non c'è di proposito.
const Set<String> _ambientiDichiarabili = {kEnvBeta, kEnvProd};

/// Sollevata prima di `Firebase.initializeApp` quando la combinazione
/// flavor/define/piattaforma non è ammessa. Non va catturata: una build
/// incoerente deve morire subito, non ripiegare su un ambiente arbitrario.
class EnvironmentMismatchError extends Error {
  EnvironmentMismatchError(this.message);

  final String message;

  @override
  String toString() => 'EnvironmentMismatchError: $message';
}

/// Project ID Firebase ammesso per [env].
String expectedProjectId(String env) {
  final id = _projectIdPerEnv[env];
  if (id == null) {
    throw EnvironmentMismatchError('Ambiente sconosciuto: "$env".');
  }
  return id;
}

/// Valida la combinazione fra il binario realmente costruito ([packageName]),
/// l'ambiente dichiarato ([declaredEnv]) e la piattaforma, e restituisce
/// l'ambiente canonico da usare.
///
/// Funzione pura: tutta la logica è qui perché sia testabile senza Firebase,
/// senza platform channel e senza device.
String resolveFypEnvironment({
  required String packageName,
  required String declaredEnv,
  required bool isAndroid,
  required bool useEmulators,
}) {
  if (!_ambientiDichiarabili.contains(declaredEnv)) {
    throw EnvironmentMismatchError(
      'FYP_ENV="$declaredEnv" non è un ambiente valido. '
      'Ammessi: $kEnvBeta, $kEnvProd.',
    );
  }

  // REL-04: la beta è Android-only. `firebase_options_beta` lancia comunque
  // UnsupportedError, ma quel messaggio parla di FlutterFire e non della
  // decisione di prodotto; meglio fallire prima e dirlo chiaramente.
  if (declaredEnv == kEnvBeta && !isAndroid) {
    throw EnvironmentMismatchError(
      'La beta è Android-only: FYP_ENV=beta non è supportato su questa '
      'piattaforma. Nessun fallback su produzione.',
    );
  }

  // Il confronto col packageName ha senso solo su Android, dove i flavor
  // esistono e `applicationIdSuffix` distingue beta da prod. Su web/desktop
  // non c'è flavor da contraddire: lì l'unica regola è quella sopra, che
  // esclude la beta. Applicare il confronto ovunque romperebbe prod web,
  // dove package_info_plus non espone un application id equivalente.
  if (isAndroid) {
    // Senza packageName non si può sapere quale flavor è stato costruito:
    // fail-closed invece di dedurre dall'unica fonte omissibile.
    if (packageName.isEmpty) {
      throw EnvironmentMismatchError(
        'packageName non determinabile su Android: impossibile verificare '
        'che il flavor corrisponda a FYP_ENV="$declaredEnv". '
        'Build rifiutata.',
      );
    }

    final flavorEnv = packageName.endsWith(kBetaPackageSuffix)
        ? kEnvBeta
        : kEnvProd;

    if (flavorEnv != declaredEnv) {
      throw EnvironmentMismatchError(
        'Ambiente incoerente: il pacchetto "$packageName" è del flavor '
        '"$flavorEnv" ma FYP_ENV="$declaredEnv" punterebbe a '
        '"${expectedProjectId(declaredEnv)}". '
        'Usa: --flavor $flavorEnv --dart-define=FYP_ENV=$flavorEnv',
      );
    }
  }

  // Fuori da Android gli emulatori hanno un ambiente loro, con le opzioni
  // fittizie di `demo-fyp`: le opzioni di produzione non vengono mai
  // inizializzate, quindi il rischio sotto non si pone. Prima qui si cadeva
  // nella regola Android e il web contro gli emulatori — l'unico uso
  // documentato del web — non partiva mai, perché la beta è Android-only.
  if (useEmulators && !isAndroid) return kEnvEmulator;

  // Gli emulatori venivano attivati DOPO aver inizializzato le opzioni
  // dell'ambiente dichiarato: con FYP_ENV=prod si apriva la connessione a
  // produzione e solo dopo si rimandava agli emulatori. Se quel redirect
  // fallisce o è parziale, le write finiscono in produzione.
  if (useEmulators && declaredEnv != kEnvBeta) {
    throw EnvironmentMismatchError(
      'USE_FIREBASE_EMULATORS è ammesso solo con FYP_ENV=beta. '
      'Con FYP_ENV="$declaredEnv" le opzioni di produzione verrebbero '
      'inizializzate prima del redirect agli emulatori.',
    );
  }

  return declaredEnv;
}
