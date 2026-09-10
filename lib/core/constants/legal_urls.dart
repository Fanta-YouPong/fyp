/// GLI INDIRIZZI PUBBLICI DEI DOCUMENTI LEGALI.
///
/// Fonte unica, e serve che sia unica per un motivo preciso: gli stessi
/// indirizzi vanno dichiarati in Play Console (Data Safety, privacy policy e
/// URL di cancellazione dati) e in App Store Connect. Se l'app puntasse a un
/// posto e la scheda del negozio a un altro, la differenza la scoprirebbe un
/// revisore, non noi.
///
/// ── PERCHE' UN LINK E NON SOLO IL TESTO IN APP ──────────────────────────────
///
/// I documenti si leggono anche dentro l'app, da `config/documenti` su
/// Firestore (`DocumentoPage`). Quelli sono una COPIA di servizio: comoda
/// offline, ma una copia. Le versioni pubblicate e versionate vivono sul sito,
/// ed e' quello che il sito mostra a chi paga e quello che i documenti legali
/// citano. Due fonti per lo stesso documento divergono sempre, e la sola
/// difesa che costi poco e' rendere visibile QUALE versione si sta leggendo e
/// dove sta l'originale.
library;

/// Dominio pubblico. Deciso il 2026-09-07, lo stesso di `fypAppLinkHost`
/// (Android) e `FYP_APPLINK_HOST` (iOS).
const String kSitoPubblico = 'https://fantayoupong.it';

/// Informativa privacy. Dichiarata anche in Play Console e in App Store
/// Connect come «Privacy Policy URL».
const String kUrlPrivacy = '$kSitoPubblico/privacy';

/// Termini di servizio.
const String kUrlTermini = '$kSitoPubblico/termini';

/// Regolamento di gioco, versionato.
const String kUrlRegolamento = '$kSitoPubblico/regolamento';

/// Pagina pubblica di cancellazione account e dati.
///
/// Google Play la pretende come URL dedicato nella scheda Data Safety, e Apple
/// vuole che la cancellazione sia possibile e documentata. Esiste dal
/// 2026-09-10 (fyp-site #18).
const String kUrlEliminaAccount = '$kSitoPubblico/elimina-account';
