/// Indirizzi degli store, per il messaggio d'invito.
///
/// **Perché esiste questo file.** L'invito a una lega privata deve poter
/// raggiungere anche chi l'app non ce l'ha. L'unico link ammesso nel messaggio
/// è quello che porta a **scaricare l'app**: non il sito, non una landing, non
/// un URL che trasporta il token. Il token viaggia come **codice**, che si
/// legge, si detta e si incolla senza dipendere da nessun dominio.
///
/// **Perché l'App Store è `null` e non un indirizzo plausibile.** Lo stesso
/// principio di `applinks.invalid`: un link sbagliato è peggio di un link
/// assente. L'identificativo numerico di App Store esiste solo dopo che l'app
/// è stata creata su App Store Connect, e non è inventabile. Finché è `null`
/// quella riga semplicemente non compare nel messaggio — che resta corretto e
/// utile, perché il codice c'è comunque.
library;

/// Pacchetto di produzione, da `android/app/build.gradle.kts` (flavor `prod`).
const String kAndroidPackageProd = 'com.mav.fyp';

abstract final class StoreLinks {
  /// Play Store: l'indirizzo è **derivabile** dal package, non va chiesto a
  /// nessuno, e funziona anche prima della pubblicazione (mostra «app non
  /// trovata», non un errore).
  static const String playStore =
      'https://play.google.com/store/apps/details?id=$kAndroidPackageProd';

  /// App Store: **da compilare quando l'app esiste su App Store Connect**.
  /// La forma è `https://apps.apple.com/it/app/fantayoupong/id<numero>`.
  /// Lasciarlo `null` non rompe nulla: la riga non viene scritta.
  static const String? appStore = null;

  /// Le righe «scarica l'app» da accodare a un messaggio condiviso.
  ///
  /// Vuoto se nessuno store è noto: meglio un messaggio con il solo codice che
  /// un messaggio con un invito a scaricare da nessuna parte.
  static List<String> righeDownload() => [
    'Android: $playStore',
    if (appStore != null) 'iPhone: $appStore',
  ];
}
