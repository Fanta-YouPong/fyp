import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/classifica_entry.dart';
import '../../../core/models/fantagiornata_model.dart';

/// Risultato di una classifica denormalizzata (generale o di giornata).
class ClassificaResult {
  final List<ClassificaEntry> entries;

  /// Riga dell'utente autenticato quando è fuori dalla Top 50.
  final ClassificaEntry? mia;

  /// true se la pagina è piena: la lista mostra SOLO la Top 50 e non
  /// rappresenta tutti gli utenti.
  final bool top50Pieno;

  const ClassificaResult({
    required this.entries,
    this.mia,
    required this.top50Pieno,
  });
}

/// Accesso alle classifiche REALI pubblicate dalla pipeline. Nessun
/// fallback su dati mock/utenti senza punteggio: prima del primo calcolo
/// la Classifica è "chiusa" (v. LeaderboardBloc).
class LeaderboardService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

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
  /// (dense ranking precalcolato dalla publish): Top 50 + riga dell'utente
  /// recuperata a parte se fuori dalla Top 50. Restituisce null se non
  /// esiste ancora (nessuna pubblicazione). NB: NESSUNA lettura di
  /// formazioni o dettaglio score.
  Future<ClassificaResult?> getClassifica(
    String classificaId,
    String currentUserId,
  ) async {
    final col = _firestore
        .collection('classifiche')
        .doc(classificaId)
        .collection('entries');

    final top = await col.orderBy('rank').limit(50).get();
    if (top.docs.isEmpty) return null;

    final entries = top.docs.map(ClassificaEntry.fromFirestore).toList();

    ClassificaEntry? mia;
    if (!entries.any((e) => e.uid == currentUserId)) {
      final mio = await col.doc(currentUserId).get();
      if (mio.exists) mia = ClassificaEntry.fromFirestore(mio);
    }

    return ClassificaResult(
      entries: entries,
      mia: mia,
      top50Pieno: entries.length >= 50,
    );
  }

  /// Posizione dell'utente nella GENERALE (dense ranking reale scritto
  /// dalla publish). `null` se non esiste ancora una classifica pubblicata
  /// o l'utente non vi compare ⇒ la Home mostra "-" (mai una posizione
  /// inventata da utenti senza punteggio).
  Future<int?> getGeneraleRank(String uid) async {
    final doc = await _firestore
        .collection('classifiche')
        .doc('generale')
        .collection('entries')
        .doc(uid)
        .get();
    if (!doc.exists) return null;
    final rank = doc.data()?['rank'];
    return rank is num ? rank.toInt() : null;
  }
}
