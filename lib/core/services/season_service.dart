import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/fantagiornata_model.dart';
import '../models/stato_beta.dart';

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

  /// Stream della proiezione pubblica dei controlli beta.
  ///
  /// In tempo reale e non a singola lettura: quando un amministratore apre o
  /// chiude, l'app deve aggiornarsi subito anche con la pagina Formazione
  /// già a schermo, altrimenti l'utente continuerebbe a comporre una
  /// formazione che il server rifiuterà.
  ///
  /// Un errore di lettura non deve rompere la pagina: si ripiega su
  /// [StatoBeta.assente], cioè "nessun override noto". È sicuro perché la
  /// proiezione non concede permessi — quelli li ricalcola il server a ogni
  /// salvataggio.
  Stream<StatoBeta> get statoBetaStream => _firestore
      .collection('config')
      .doc('statoBeta')
      .snapshots()
      .map(StatoBeta.fromFirestore)
      .handleError((_) => StatoBeta.assente);
}

// NB: la selezione della "prossima giornata" e lo stato di schierabilità
// sono UNIFICATI nella finestra di schieramento date-based:
// vedi finestraSchieramento() in core/models/schieramento_window.dart
// (la vecchia prossimaGiornata stato-based è stata rimossa).
