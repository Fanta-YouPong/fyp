import 'package:cloud_firestore/cloud_firestore.dart';

/// Documento informativo mostrato nel Profilo (regolamento, privacy, termini).
class DocumentoInformativo {
  const DocumentoInformativo({
    required this.titolo,
    required this.testo,
    this.aggiornatoAl,
    this.versione,
  });

  final String titolo;
  final String testo;
  final DateTime? aggiornatoAl;
  final String? versione;

  bool get pubblicato => testo.trim().isNotEmpty;
}

/// Chiavi dei documenti dentro `config/documenti`.
enum TipoDocumento { regolamento, privacy, termini }

extension TipoDocumentoX on TipoDocumento {
  String get chiave => switch (this) {
    TipoDocumento.regolamento => 'regolamento',
    TipoDocumento.privacy => 'privacy',
    TipoDocumento.termini => 'termini',
  };

  String get titolo => switch (this) {
    TipoDocumento.regolamento => 'Regolamento',
    TipoDocumento.privacy => 'Informativa privacy',
    TipoDocumento.termini => 'Termini di servizio',
  };
}

/// Lettura dei testi informativi e del contatto di supporto.
///
/// I testi stanno in Firestore (`config/documenti`) e NON nel codice, per due
/// motivi diversi. Privacy e termini sono documenti legali: cambiano senza che
/// cambi l'app, e legarli a un rilascio significherebbe pubblicare una
/// versione vecchia a ogni ritardo dello store. Il regolamento cambia a ogni
/// delibera, e la stessa cosa vale.
///
/// Finché un documento non è stato pubblicato, [DocumentoInformativo.testo] è
/// vuoto: la voce nel Profilo lo dice esplicitamente invece di aprire una
/// pagina bianca, che sembrerebbe un guasto.
class DocumentiService {
  DocumentiService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _firestore.collection('config').doc('documenti');

  /// Contenuto di un documento. Assente ⇒ documento non ancora pubblicato.
  Future<DocumentoInformativo> documento(TipoDocumento tipo) async {
    final snap = await _doc.get();
    final dati = snap.data() ?? const <String, dynamic>{};
    final voce = dati[tipo.chiave];
    if (voce is! Map) {
      return DocumentoInformativo(titolo: tipo.titolo, testo: '');
    }
    final agg = voce['aggiornatoAl'];
    return DocumentoInformativo(
      titolo: voce['titolo']?.toString() ?? tipo.titolo,
      testo: voce['testo']?.toString() ?? '',
      versione: voce['versione']?.toString(),
      aggiornatoAl: agg is Timestamp ? agg.toDate() : null,
    );
  }

  /// Contatto di supporto (email). Vuoto ⇒ non configurato.
  Future<String> emailSupporto() async {
    final snap = await _doc.get();
    return (snap.data() ?? const {})['supportEmail']?.toString() ?? '';
  }
}
