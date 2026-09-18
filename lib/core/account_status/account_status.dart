import 'package:cloud_firestore/cloud_firestore.dart';

/// Stato di moderazione dell'account del giocatore (Fase 9c/10), lato client.
///
/// SPECCHIO di `functions/user_status.js` (backend) e di `gestfyp`
/// `moderazione.dart`: qui si decide solo COSA MOSTRARE. L'enforcement è
/// AUTOREVOLE lato server (le callable rifiutano le scritture di un utente
/// sospeso/bannato). `statoEffettivo` replica la scadenza della sospensione,
/// così un utente rientrato non resta bloccato nella UI.

/// Codice macchina che il backend mette in `details.codice` quando rifiuta una
/// scrittura perché l'account è sospeso/bannato. Deve combaciare con
/// `USER_BLOCKED` in gestfyp `functions/index.js`. La UI vi reagisce senza
/// confrontare stringhe traducibili (cfr. `APP_MODE_BLOCK`).
const String kUserBlockedCode = 'USER_BLOCKED';

/// Messaggio mostrato quando una scrittura è rifiutata perché l'account è
/// sospeso/bannato. Definito lato client, indipendente dal testo del server.
const String kUserBlockedMessage =
    'Il tuo account è sospeso o bloccato: non puoi partecipare ora.';

/// `true` se il `details` di una `FirebaseFunctionsException` indica il blocco
/// dell'account. Prende `Object?` (non l'eccezione) per restare PURA e
/// testabile senza inizializzare i plugin Firebase.
bool isUserBlockedDetails(Object? details) =>
    details is Map && details['codice'] == kUserBlockedCode;

/// Record di moderazione dell'utente (dalla mappa `users/{uid}.moderazione`).
class ModerazioneUtente {
  const ModerazioneUtente({required this.stato, this.motivo, this.fineAt});

  /// Stato GREZZO come salvato dal backend: attivo | sospeso | bannato.
  final String stato;
  final String? motivo;

  /// Solo per le sospensioni: quando scade. Null = ban / indeterminata.
  final DateTime? fineAt;

  static ModerazioneUtente? fromMap(Map<String, dynamic>? m) {
    final stato = m?['stato']?.toString();
    if (m == null || stato == null || stato.isEmpty) return null;
    final fine = m['fineAt'];
    return ModerazioneUtente(
      stato: stato,
      motivo: m['motivo']?.toString(),
      fineAt: fine is Timestamp
          ? fine.toDate()
          : (fine is DateTime ? fine : null),
    );
  }

  /// Stato EFFETTIVO al tempo [now]: una sospensione scaduta vale "attivo".
  String statoEffettivo(DateTime now) {
    if (stato == 'bannato') return 'bannato';
    if (stato == 'sospeso') {
      if (fineAt == null) return 'sospeso';
      return now.isBefore(fineAt!) ? 'sospeso' : 'attivo';
    }
    return 'attivo';
  }
}

/// Il campo `moderazione` di un documento utente come mappa, oppure `null`
/// se manca o non e' una mappa (#50.5). Il dato remoto puo' avere qualunque
/// forma, e questa lettura avviene dentro un listener di stream: un `as` che
/// fallisce li' non viene raccolto da `onError` e diventa un crash asincrono.
Map<String, dynamic>? moderazioneDa(Object? raw) {
  if (raw is! Map) return null;
  return {for (final e in raw.entries) e.key.toString(): e.value};
}

/// Stato effettivo da una mappa `moderazione` grezza (assente ⇒ "attivo").
String statoModerazioneEffettivo(Map<String, dynamic>? m, DateTime now) =>
    ModerazioneUtente.fromMap(m)?.statoEffettivo(now) ?? 'attivo';

/// `true` se lo stato effettivo impedisce la partecipazione (schermata blocco).
bool accountBloccato(String statoEffettivo) =>
    statoEffettivo == 'sospeso' || statoEffettivo == 'bannato';
