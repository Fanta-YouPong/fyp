import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../../core/models/account_deletion_errors.dart';
import '../../../core/account_status/account_status.dart';
import '../../../core/app_mode/app_mode_errors.dart';
import '../../../core/constants/backend.dart';
import '../../../core/models/player_model.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/models/user_model.dart';
import '../../../core/services/players_query.dart';
import '../../../core/services/regole_sentinella.dart';
import '../../../core/services/sessione_sentinella.dart';
import '../models/rimossi_dalla_rosa.dart';

String lineupSaveErrorMessage(String code, String? message, [Object? details]) {
  // Account sospeso/bannato: blocco personale, ha la precedenza su tutto.
  if (isUserBlockedDetails(details)) return kUserBlockedMessage;

  // La modalità operativa (readOnly/manutenzione) ha la precedenza: è una
  // sospensione temporanea, non un errore di composizione o di finestra.
  if (isAppModeBlockDetails(details)) return kAppModeBlockMessage;

  // Cancellazione in corso (#61): il gioco e' sospeso perche' l'utente ha
  // chiesto di eliminare l'account. Sta QUI, accanto al blocco di
  // moderazione, perche' e' la stessa specie di rifiuto — personale e non
  // rimediabile ritentando — ma DOPO, perche' un account sospeso che ha anche
  // chiesto la cancellazione deve leggere della sospensione: e' quella che
  // gli impedisce di annullare.
  //
  // Il messaggio dice che si puo' annullare dal profilo. NON dice «contatta
  // l'assistenza»: sarebbe mandare l'utente a chiedere a un umano un gesto
  // che puo' fare da solo in due tocchi.
  if (accountDeletionErrorCode(details) ==
      AccountDeletionErrorCodes.deletionPending) {
    return accountDeletionErrorMessage(code, message, details);
  }

  if (code == 'deadline-exceeded' || code == 'unavailable') {
    return 'Server non raggiungibile. Controlla la connessione e riprova.';
  }

  final technicalMessage = message?.toLowerCase() ?? '';
  final targetClosed =
      technicalMessage.contains('target') &&
      (technicalMessage.contains('programmata') ||
          technicalMessage.contains('non è aperta') ||
          technicalMessage.contains('non e aperta') ||
          technicalMessage.contains('not open') ||
          technicalMessage.contains('blocked') ||
          technicalMessage.contains('closed') ||
          technicalMessage.contains('chius'));
  final lineupClosed =
      technicalMessage.contains('lineup blocked') ||
      technicalMessage.contains('lineup window is closed') ||
      (technicalMessage.contains('finestra di schieramento') &&
          technicalMessage.contains('chius'));
  if (code == 'failed-precondition' && (targetClosed || lineupClosed)) {
    return kLineupWaitingCalcMessage;
  }

  return message ?? 'Salvataggio della formazione non riuscito. Riprova.';
}

class LineupService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Carica il roster dell'utente (lettura mirata per id, no scansione completa).
  Future<List<PlayerModel>> getRosterPlayers(String uid) async {
    final userDoc = await _firestore.collection('users').doc(uid).get();
    if (!userDoc.exists) throw Exception("Utente non trovato");

    final user = UserModel.fromFirestore(userDoc);
    return fetchPlayersByIds(_firestore, user.roster);
  }

  // Carica l'ultima formazione salvata (solo gli id), o null se non esiste.
  Future<({List<String> titolari, List<String> panchina})?> getSavedLineup(
    String uid,
  ) async {
    final doc = await _firestore
        .collection('users')
        .doc(uid)
        .collection('lineups')
        .doc('current')
        .get();
    if (!doc.exists) return null;
    final data = doc.data()!;
    return (
      titolari: List<String>.from(data['titolari'] ?? const []),
      panchina: List<String>.from(data['panchina'] ?? const []),
    );
  }

  /// `lineups/current` per l'editor della formazione: gli id e, se c'è, il
  /// campo `rimossiDallaRosa` scritto dal backend quando un atleta esce dalla
  /// rosa (#126). Il campo può mancare: la lettura lo tollera. Null se il
  /// documento non esiste.
  Future<FormazioneCorrente?> getCurrentLineup(String uid) async {
    final doc = await _firestore
        .collection('users')
        .doc(uid)
        .collection('lineups')
        .doc('current')
        .get();
    if (!doc.exists) return null;
    final data = doc.data()!;
    return FormazioneCorrente(
      titolari: List<String>.from(data['titolari'] ?? const []),
      panchina: List<String>.from(data['panchina'] ?? const []),
      rimossiDallaRosa: RimossiDallaRosa.daFirestore(data['rimossiDallaRosa']),
    );
  }

  /// Anagrafica di atleti qualsiasi, anche fuori rosa: serve a dare un nome
  /// agli atleti tolti dalla formazione (#126).
  Future<List<PlayerModel>> getPlayersByIds(List<String> ids) =>
      fetchPlayersByIds(_firestore, ids);

  /// Snapshot IMMUTABILE della formazione di una giornata
  /// (`lineups/{gid}`, congelato alla deadline). Serve al riepilogo Pagelle
  /// per i ruoli reali di quella giornata; null se non esiste.
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
    String uid,
    String gid,
  ) async {
    final doc = await _firestore
        .collection('users')
        .doc(uid)
        .collection('lineups')
        .doc(gid)
        .get();
    if (!doc.exists) return null;
    final data = doc.data()!;
    return (
      titolari: List<String>.from(data['titolari'] ?? const []),
      panchina: List<String>.from(data['panchina'] ?? const []),
    );
  }

  /// Stream della formazione salvata (null se non esiste ancora): alimenta
  /// il banner in home e si aggiorna da solo dopo il salvataggio via callable.
  Stream<({List<String> titolari, List<String> panchina})?> savedLineupStream(
    String uid,
  ) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('lineups')
        .doc('current')
        .snapshots()
        .map((doc) {
          if (!doc.exists) return null;
          final data = doc.data()!;
          return (
            titolari: List<String>.from(data['titolari'] ?? const []),
            panchina: List<String>.from(data['panchina'] ?? const []),
          );
        });
  }

  // Salvataggio SERVER-AUTHORITATIVE: la callable valida la composizione
  // (11=5+6, panchina 5, tutti in rosa) e scrive lei lineups/current (le
  // rules vietano la scrittura diretta dal client). [uid] resta in firma per
  // compatibilità: il server usa l'utente autenticato.
  /// Restituisce la formazione CONFERMATA dal server (BLK-07).
  ///
  /// Prima era `Future<void>` e la risposta della callable veniva scartata:
  /// il bloc non aveva modo di sapere cosa il server avesse davvero salvato e
  /// mostrava il proprio draft locale, che nel frattempo poteva essere
  /// cambiato. Se il server non echeggia il payload (deploy più vecchio) si
  /// ripiega su ciò che è stato inviato, che è comunque il contenuto scritto.
  Future<({List<String> titolari, List<String> panchina})> saveLineup(
    String uid,
    List<String> titolariIds,
    List<String> panchinaIds,
  ) async {
    // Vedi MarketService.saveUserDraft: una chiamata che sappiamo fallirà
    // non parte.
    SessioneSentinella.istanza.assicuraSessioneValida();
    try {
      final esito =
          await FirebaseFunctions.instanceFor(region: kFunctionsRegion)
              .httpsCallable(
                'saveLineup',
                // Timeout esplicito: un backend irraggiungibile deve fallire in
                // fretta con un messaggio chiaro, non bloccare la UI ~70s.
                options: HttpsCallableOptions(
                  timeout: const Duration(seconds: 20),
                ),
              )
              .call<Map<String, dynamic>>({
                'titolariIds': titolariIds,
                'panchinaIds': panchinaIds,
              });

      final dati = esito.data;
      // X-03: firma delle regole applicate dal server, allegata alla risposta
      // che stiamo già leggendo.
      RegoleSentinella.istanza.registra(dati['regoleFirma']);
      SessioneSentinella.istanza.registraSuccesso();
      final titolariConfermati = _idsDa(dati['titolari']) ?? titolariIds;
      final panchinaConfermata = _idsDa(dati['panchina']) ?? panchinaIds;
      return (titolari: titolariConfermati, panchina: panchinaConfermata);
    } on FirebaseFunctionsException catch (e) {
      SessioneSentinella.istanza.registraCodice(e.code);
      throw Exception(lineupSaveErrorMessage(e.code, e.message, e.details));
    }
  }

  /// Converte la lista di id restituita dalla callable, o null se assente.
  static List<String>? _idsDa(dynamic value) {
    if (value is! List) return null;
    return value.whereType<String>().toList();
  }
}
