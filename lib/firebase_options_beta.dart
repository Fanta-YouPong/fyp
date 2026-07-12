import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

/// SEGNAPOSTO per le opzioni del progetto Firebase BETA (piano v3 B0/B2).
///
/// Quando il progetto beta esiste, rigenera questo file con:
/// `flutterfire configure --project=ID_BETA`
/// `--out=lib/firebase_options_beta.dart --platforms=android`
/// (l'API pubblica resta identica, quindi main.dart non va toccato).
///
/// Finché il file è questo segnaposto, un build con FYP_ENV=beta fallisce
/// all'avvio in modo esplicito invece di puntare silenziosamente alla
/// produzione: è la variante client della doppia guardia anti-produzione.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'Opzioni Firebase beta non ancora generate: crea il progetto -beta e '
      'lancia flutterfire configure --project=<id-beta> '
      '--out=lib/firebase_options_beta.dart --platforms=android',
    );
  }
}
