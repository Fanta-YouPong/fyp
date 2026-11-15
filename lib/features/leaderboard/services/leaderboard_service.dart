import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/classifica_entry.dart';
import '../../../core/models/fantagiornata_model.dart';

/// Righe lette per ogni pagina della classifica.
const int kPaginaClassifica = 200;

/// La lista pubblica si ferma alla 50ª posizione (dense ranking).
const int kUltimaPosizioneVisibile = 50;

/// Risultato di una classifica denormalizzata (generale o di giornata).
class ClassificaResult {
  final List<ClassificaEntry> entries;

  /// Riga dell'utente autenticato quando è oltre le righe mostrate.
  final ClassificaEntry? mia;

  /// true se esistono posizioni oltre [kUltimaPosizioneVisibile].
  final bool troncata;

  const ClassificaResult({
    required this.entries,
    this.mia,
    required this.troncata,
  });
}

/// Accesso alle classifiche REALI pubblicate dalla pipeline. Nessun
/// fallback su dati mock/utenti senza punteggio: prima del primo calcolo
/// la Classifica è "chiusa" (v. LeaderboardBloc).
class LeaderboardService {
  LeaderboardService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Giornate CALCOLATE (pubblicate): alimentano le chip e determinano se
  /// la Classifica è aperta. Vuoto ⇒ Classifica ancora chiusa.
  Future<List<FantagiornataModel>> getGiornateCalcolate() async {
    final snap = await _firestore
        .collection('fantagiornate')
        .where('stato', isEqualTo: 'calcolata')
        .orderBy('dataInizio')
        .get();
    return snap.docs.map(FantagiornataModel.fromFirestore).toList();
  }

  /// Classifica denormalizzata `classifiche/{classificaId}/entries`
  /// (dense ranking precalcolato dalla publish): righe fino alla posizione
  /// [kUltimaPosizioneVisibile], a pagine. I pari merito al 50° posto restano
  /// inclusi. La riga dell'utente oltre si recupera a parte. Restituisce null se
  /// non esiste ancora (nessuna pubblicazione). NB: NESSUNA lettura di
  /// formazioni o dettaglio score.
  ///
  Future<ClassificaResult?> getClassifica(
    String classificaId,
    String currentUserId,
  ) async {
    final col = _firestore
        .collection('classifiche')
        .doc(classificaId)
        .collection('entries');

    final docs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    var troncata = false;
    while (true) {
      // Il cursore e' il DOCUMENTO, non il solo rank: Firestore aggiunge da
      // se' l'id all'ordinamento, cosi' la pagina riprende esattamente dopo
      // l'ultima riga anche in mezzo a un pari merito.
      Query<Map<String, dynamic>> q = col
          .where('rank', isLessThanOrEqualTo: kUltimaPosizioneVisibile)
          .orderBy('rank');
      if (docs.isNotEmpty) q = q.startAfterDocument(docs.last);
      final pagina = await q.limit(kPaginaClassifica).get();
      docs.addAll(pagina.docs);
      if (pagina.docs.length < kPaginaClassifica) break;
    }
    if (docs.isEmpty) return null;

    final generale = classificaId == 'generale';
    final entries = docs
        .map((doc) => ClassificaEntry.fromFirestore(doc, generale: generale))
        .toList();

    final oltre = await col
        .where('rank', isGreaterThan: kUltimaPosizioneVisibile)
        .orderBy('rank')
        .limit(1)
        .get();
    troncata = oltre.docs.isNotEmpty;

    ClassificaEntry? mia;
    if (!entries.any((e) => e.uid == currentUserId)) {
      final mio = await col.doc(currentUserId).get();
      if (mio.exists) {
        mia = ClassificaEntry.fromFirestore(mio, generale: generale);
      }
    }

    return ClassificaResult(entries: entries, mia: mia, troncata: troncata);
  }

  /// Posizione dell'utente nella GENERALE (dense ranking reale scritto
  /// dalla publish). `null` se non esiste ancora una classifica pubblicata
  /// o l'utente non vi compare ⇒ la Home mostra "-" (mai una posizione
  /// inventata da utenti senza punteggio).
  Future<int?> getGeneraleRank(String uid) => getRank('generale', uid);

  /// Posizione dell'utente in una classifica (`generale` o di giornata,
  /// per id), con le stesse regole di [getGeneraleRank]. La Home la scrive
  /// accanto al verdetto della giornata («83 punti · 11° in classifica»).
  Future<int?> getRank(String classificaId, String uid) async {
    final doc = await _firestore
        .collection('classifiche')
        .doc(classificaId)
        .collection('entries')
        .doc(uid)
        .get();
    if (!doc.exists) return null;
    final rank = doc.data()?['rank'];
    return rank is num ? rank.toInt() : null;
  }
}
