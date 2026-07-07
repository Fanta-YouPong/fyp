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

// NB: la selezione della "prossima giornata" e lo stato di schierabilità
// sono UNIFICATI nella finestra di schieramento date-based:
// vedi finestraSchieramento() in core/models/schieramento_window.dart
// (la vecchia prossimaGiornata stato-based è stata rimossa).
