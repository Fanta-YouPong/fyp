import 'package:shared_preferences/shared_preferences.dart';

/// Il «già visto» dell'avviso sugli atleti tolti dalla formazione (#126).
///
/// **Perché in locale e non su Firestore.** Le rules non permettono al client
/// di scrivere su `lineups`, e il campo `rimossiDallaRosa` sparisce da solo al
/// successivo `saveLineup`. Resta solo da non ripetere l'avviso a ogni
/// apertura: è un fatto di questo dispositivo, come gli utenti bloccati, e
/// `shared_preferences` è già una dipendenza dell'app.
abstract interface class AvvisoRimossiStore {
  /// `true` se l'evento [chiave] è già stato mostrato a [uid] qui.
  Future<bool> giaVisto(String uid, String chiave);

  /// Registra che l'evento [chiave] è stato mostrato a [uid].
  Future<void> segnaVisto(String uid, String chiave);
}

/// L'implementazione vera, su `shared_preferences`.
///
/// Una chiave per utente, con dentro l'ULTIMO evento visto: gli eventi si
/// susseguono (ogni `saveRoster` riscrive il campo), quindi non serve
/// conservare lo storico.
class SharedPrefsAvvisoRimossiStore implements AvvisoRimossiStore {
  const SharedPrefsAvvisoRimossiStore();

  static const String prefisso = 'formazione.rimossi_dalla_rosa.visto.';

  @override
  Future<bool> giaVisto(String uid, String chiave) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$prefisso$uid') == chiave;
  }

  @override
  Future<void> segnaVisto(String uid, String chiave) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$prefisso$uid', chiave);
  }
}
