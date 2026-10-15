import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/classifica_entry.dart';
import '../../../core/models/fantagiornata_model.dart';

/// Righe lette per ogni pagina della classifica.
const int kPaginaClassifica = 200;

/// Tetto di righe mostrate. Con la classifica intera una lettura costa una
/// riga per squadra: il tetto tiene il costo limitato quando gli iscritti
/// saranno migliaia, e oltre si torna alla riga «tua posizione» in fondo.
const int kMaxRigheClassifica = 1000;

/// Risultato di una classifica denormalizzata (generale o di giornata).
class ClassificaResult {
  final List<ClassificaEntry> entries;

  /// Riga dell'utente autenticato quando è oltre le righe mostrate.
  final ClassificaEntry? mia;

  /// true se la lista si ferma al tetto ([kMaxRigheClassifica]) e non
  /// rappresenta tutte le squadre.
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
  /// (dense ranking precalcolato dalla publish): TUTTE le righe, a pagine
  /// di [kPaginaClassifica], fino a [kMaxRigheClassifica]; la riga
  /// dell'utente si recupera a parte solo se resta oltre. Restituisce null se
  /// non esiste ancora (nessuna pubblicazione). NB: NESSUNA lettura di
  /// formazioni o dettaglio score.
  ///
  /// Fino alla 2.1.0 leggeva solo le prime 50 righe: con il dense ranking 50
  /// righe non sono 50 posizioni, e il 14/10/2026 le ultime squadre a pari
  /// merito (54 squadre, ultima posizione la 40ª) non comparivano.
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
      Query<Map<String, dynamic>> q = col.orderBy('rank');
      if (docs.isNotEmpty) q = q.startAfterDocument(docs.last);
      final pagina = await q.limit(kPaginaClassifica).get();
      docs.addAll(pagina.docs);
      if (pagina.docs.length < kPaginaClassifica) break;
      if (docs.length >= kMaxRigheClassifica) {
        // Pagina piena proprio al tetto: c'e' davvero qualcuno oltre?
        final oltre = await col
            .orderBy('rank')
            .startAfterDocument(docs.last)
            .limit(1)
            .get();
        troncata = oltre.docs.isNotEmpty;
        break;
      }
    }
    if (docs.isEmpty) return null;

    final entries = docs
        .take(kMaxRigheClassifica)
        .map(ClassificaEntry.fromFirestore)
        .toList();

    ClassificaEntry? mia;
    if (!entries.any((e) => e.uid == currentUserId)) {
      final mio = await col.doc(currentUserId).get();
      if (mio.exists) mia = ClassificaEntry.fromFirestore(mio);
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
