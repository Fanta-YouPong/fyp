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

/// Informativa privacy DELL'APP. Dichiarata anche in Play Console e in App
/// Store Connect come «Privacy Policy URL».
///
/// Non `/privacy`: quella è l'informativa del SITO, e dice testualmente di non
/// descrivere i trattamenti dell'app. `/privacy/app` è il documento proprio
/// dell'app, scelto dal titolare il 2026-09-13 (fyp-site#26). La release che
/// porta questo indirizzo si invia agli store solo dopo che quella pagina è
/// online: prima sarebbe un link morto.
const String kUrlPrivacy = '$kSitoPubblico/privacy/app';

/// Indirizzo di supporto, se `config/documenti.supportEmail` manca.
///
/// È il recapito di supporto già deciso per il sito (iscrizione, pagamento,
/// recupero dell'accesso), scelto per l'app il 2026-09-13. Serve come
/// ripiego perché il documento Firestore può mancare — in produzione è
/// mancato fino alla 2.0.1 — e un dialogo «Supporto» che dice «non ancora
/// pubblicato» lascia senza contatto proprio chi ne ha bisogno.
const String kEmailSupporto = 'support@fantayoupong.it';

/// Termini di servizio DELL'APP.
///
/// Non `/termini`: quelli regolano l'iscrizione sul sito e parlano del
/// contributo, cioè di ciò che l'app non può mostrare (regola del titolare del
/// 2026-09-07). `/termini/app` è il documento proprio dell'app, scelto il
/// 2026-09-13 (fyp-site#26), e come per la privacy la release che lo porta si
/// invia solo dopo che la pagina è online.
const String kUrlTermini = '$kSitoPubblico/termini/app';

/// Regolamento di gioco, versionato.
///
/// La versione `/app` è lo stesso regolamento senza il menu del sito: da lì,
/// con un tocco, si arriverebbe alle pagine dell'iscrizione.
const String kUrlRegolamento = '$kSitoPubblico/regolamento/app';

/// Pagina pubblica di cancellazione account e dati.
///
/// Google Play la pretende come URL dedicato nella scheda Data Safety, e Apple
/// vuole che la cancellazione sia possibile e documentata. Esiste dal
/// 2026-09-10 (fyp-site #18); la versione `/app`, senza menu del sito, è
/// quella dichiarata agli store dal 2026-09-14.
const String kUrlEliminaAccount = '$kSitoPubblico/elimina-account/app';
