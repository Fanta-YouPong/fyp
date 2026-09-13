/// Indirizzi degli store, per il messaggio d'invito.
///
/// **Perché esiste questo file.** L'invito a una lega privata deve poter
/// raggiungere anche chi l'app non ce l'ha. L'unico link ammesso nel messaggio
/// è quello che porta a **scaricare l'app**: non il sito, non una landing, non
/// un URL che trasporta il token. Il token viaggia come **codice**, che si
/// legge, si detta e si incolla senza dipendere da nessun dominio.
///
/// **L'App Store è la scheda che esisteva già.** Era `null` finché
/// l'identificativo numerico non era verificato: un link sbagliato è peggio di
/// un link assente. Ora lo è (App Store Connect, 2026-09-12): la scheda
/// «FantaYouPong», Apple ID 6751298249, è quella della vecchia app Adalo che
/// questa app aggiorna con lo stesso bundle `com.fantayoupong.ios`.
library;

/// Pacchetto di produzione, da `android/app/build.gradle.kts` (flavor `prod`).
const String kAndroidPackageProd = 'com.mav.fyp';

abstract final class StoreLinks {
  /// Play Store: l'indirizzo è **derivabile** dal package, non va chiesto a
  /// nessuno, e funziona anche prima della pubblicazione (mostra «app non
  /// trovata», non un errore).
  static const String playStore =
      'https://play.google.com/store/apps/details?id=$kAndroidPackageProd';

  /// App Store: la scheda esistente (Apple ID 6751298249).
  static const String appStore =
      'https://apps.apple.com/it/app/fantayoupong/id6751298249';

  /// Le righe «scarica l'app» da accodare a un messaggio condiviso.
  static List<String> righeDownload() => [
    'Android: $playStore',
    'iPhone: $appStore',
  ];
}
