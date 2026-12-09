import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../constants/backend.dart';
import '../models/pronostici_errors.dart';
import '../models/pronostici_models.dart';
import 'sessione_sentinella.dart';

/// UNICA porta d'accesso alla scheda di pronostici delle Fantagiornate
/// Torneo (FYP-CONTRACT-TP-001).
///
/// TRUST BOUNDARY. Le domande si LEGGONO da
/// `fantagiornate/{gid}/domande` — le Security Rules le aprono a chi è
/// autenticato, perché vanno compilate — e la scheda si SCRIVE soltanto
/// attraverso la callable `savePronostici`. Il client non tocca mai
/// `users/{uid}/predictions/{gid}`: le rules glielo vietano, e la ragione è
/// il cuore del contratto. Una scheda scrivibile dal client sarebbe
/// compilabile a risultati noti, cioè il difetto peggiore possibile per un
/// sistema di pronostici. La deadline la applica il server (TP-001 §4); qui
/// la si mostra.
class PronosticiService {
  PronosticiService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _functionsIniettate = functions;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions? _functionsIniettate;

  /// PIGRO di proposito: `FirebaseFunctions.instanceFor` apre il canale col
  /// plugin, e costruirlo nel costruttore renderebbe il servizio impossibile
  /// da montare in un widget test — che non ha Firebase inizializzato e non
  /// arriverà mai a chiamare la callable.
  late final FirebaseFunctions _functions =
      _functionsIniettate ??
      FirebaseFunctions.instanceFor(region: kFunctionsRegion);

  /// Timeout esplicito sulla callable: stesso valore di [LeaguesService] e
  /// di `saveLineup`, per la stessa ragione — senza, un backend
  /// irraggiungibile lascia la UI in attesa fino a ~70 s.
  static const Duration callableTimeout = Duration(seconds: 20);

  // --- LETTURE -------------------------------------------------------------

  CollectionReference<Map<String, dynamic>> _domande(String giornataId) =>
      _firestore
          .collection('fantagiornate')
          .doc(giornataId)
          .collection('domande');

  /// Testi delle domande usati nelle pagelle. Esiti e soluzioni vengono
  /// dallo score pubblicato, che conserva i dati usati dal calcolo.
  Future<Map<String, String>> testiDomande(String giornataId) async {
    final snap = await _domande(giornataId).get();
    return {
      for (final doc in snap.docs)
        if (doc.data()['testo'] case final String testo)
          if (testo.trim().isNotEmpty) doc.id: testo,
    };
  }

  /// Le domande della giornata, già nell'ordine di presentazione del
  /// contratto (Standard, Intermedi, Premium).
  ///
  /// È uno stream e non una lettura sola perché una domanda può essere
  /// annullata o congelata dall'amministrazione mentre la scheda è aperta: chi
  /// sta compilando deve vederlo, non scoprirlo al salvataggio.
  Stream<List<DomandaPronostico>> domandeStream(String giornataId) {
    if (giornataId.isEmpty) return Stream.value(const []);
    return _domande(giornataId).snapshots().map(
      (snap) => ordinaDomande(
        snap.docs.map(DomandaPronostico.fromFirestore).toList(),
      ),
    );
  }

  /// La scheda dell'utente, o `null` se non ne ha mai salvata una.
  Stream<SchedaPronostici?> schedaStream(String uid, String giornataId) {
    if (uid.isEmpty || giornataId.isEmpty) return Stream.value(null);
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('predictions')
        .doc(giornataId)
        .snapshots()
        .map((doc) => doc.exists ? SchedaPronostici.fromFirestore(doc) : null);
  }

  // --- SCRITTURA -----------------------------------------------------------

  /// Salva la scheda via callable `savePronostici`.
  ///
  /// Il payload è quello del backend: `{giornataId, risposte}`, con
  /// `risposte` mappa `questionId → opzione`. Le voci vuote non partono — il
  /// server le scarterebbe comunque, e una domanda lasciata in bianco è una
  /// scelta legittima (TP-001 §3 prevede la scheda incompleta).
  Future<EsitoSalvataggioScheda> salvaScheda({
    required String giornataId,
    required Map<String, String> risposte,
  }) async {
    // Sessione già nota come scaduta: ci si ferma prima di partire, invece di
    // regalare un'attesa e poi un errore generico.
    SessioneSentinella.istanza.assicuraSessioneValida();
    final pulite = <String, String>{
      for (final e in risposte.entries)
        if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
    };
    try {
      final esito = await _functions
          .httpsCallable(
            'savePronostici',
            options: HttpsCallableOptions(timeout: callableTimeout),
          )
          .call<Map<String, dynamic>>({
            'giornataId': giornataId,
            'risposte': pulite,
          });
      SessioneSentinella.istanza.registraSuccesso();
      final dati = esito.data;
      return EsitoSalvataggioScheda(
        versione: (dati['versione'] as num?)?.toInt() ?? 0,
        domandeRisposte:
            (dati['domandeRisposte'] as num?)?.toInt() ?? pulite.length,
        totaleDomande:
            (dati['totaleDomande'] as num?)?.toInt() ??
            PronosticiRules.numDomande,
      );
    } on FirebaseFunctionsException catch (e) {
      SessioneSentinella.istanza.registraCodice(e.code);
      throw PronosticiException(
        pronosticiErrorMessage(e.code, e.message, e.details),
        codice: pronosticiErrorCode(e.details),
      );
    }
  }
}
