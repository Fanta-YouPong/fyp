import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/fantagiornata_model.dart';

/// Accesso al calendario delle fantagiornate (sola lettura lato client:
/// le scritture avvengono solo da admin/Cloud Function).
class SeasonService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Stream del calendario ordinato per data d'inizio. I documenti senza
  /// dataInizio non partecipano (orderBy li esclude; la logica pura di
  /// schieramento_window li ignorerebbe comunque).
  Stream<List<FantagiornataModel>> get giornateStream => _firestore
      .collection('fantagiornate')
      .orderBy('dataInizio')
      .snapshots()
      .map((snap) => snap.docs.map(FantagiornataModel.fromFirestore).toList());
}

/// Seleziona la giornata da mostrare in home. Funzione pura → testabile senza
/// Firestore. Priorità: giornata `aperta`; poi la `programmata` con scadenza
/// (deadline, o dataInizio se null) futura più vicina; altrimenti `null`.
FantagiornataModel? prossimaGiornata(
    List<FantagiornataModel> giornate, DateTime now) {
  for (final g in giornate) {
    if (g.stato == StatoGiornata.aperta) return g;
  }
  FantagiornataModel? best;
  DateTime? bestWhen;
  for (final g in giornate) {
    if (g.stato != StatoGiornata.programmata) continue;
    final when = g.deadline ?? g.dataInizio;
    if (when == null || !when.isAfter(now)) continue;
    if (bestWhen == null || when.isBefore(bestWhen)) {
      best = g;
      bestWhen = when;
    }
  }
  return best;
}
