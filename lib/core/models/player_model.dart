import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/player_avatar.dart';

class PlayerModel {
  final String id;
  final String nome;
  final int categoria;
  final int rank;
  final int prezzo;
  final double punteggioMedio;
  final String sesso;
  final DateTime dataNascita;
  final bool isActive;
  final String avatarUrl;

  /// Fascia ufficiale (es. "2.3") e suo ordine nella tabella del sesso
  /// (M 1-11, F 1-9). Assenti sui documenti non ancora migrati.
  final String? fascia;
  final int? ordineFascia;

  /// Media VIVA dei voti (da `stats.media`, scritta dalla publish: S.V.
  /// esclusi da somma e denominatore). `null` = mai sceso in campo a voto.
  /// NON confondere con [punteggioMedio] (campo legacy statico del seed).
  final double? media;

  /// Presenze a voto (da `stats.presenzeAVoto`): contestualizza la media.
  final int presenzeAVoto;

  PlayerModel({
    required this.id,
    required this.nome,
    required this.categoria,
    required this.rank,
    required this.prezzo,
    required this.punteggioMedio,
    required this.sesso,
    required this.dataNascita,
    this.isActive = true,
    required this.avatarUrl,
    this.fascia,
    this.ordineFascia,
    this.media,
    this.presenzeAVoto = 0,
  });

  factory PlayerModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final stats = data['stats'] is Map
        ? Map<String, dynamic>.from(data['stats'] as Map)
        : const <String, dynamic>{};

    // SAFE PARSING: Previene i crash se Firestore restituisce tipi inattesi (es. int come double o Timestamp come String)
    return PlayerModel(
      id: doc.id,
      nome: data['nome']?.toString() ?? 'Sconosciuto',
      categoria: int.tryParse(data['categoria']?.toString() ?? '') ?? 1,
      rank: int.tryParse(data['rank']?.toString() ?? '') ?? 999,
      prezzo: int.tryParse(data['prezzo']?.toString() ?? '') ?? 1,
      punteggioMedio:
          double.tryParse(data['punteggioMedio']?.toString() ?? '') ?? 0.0,
      sesso: data['sesso']?.toString() ?? 'M',
      // Gestione sicura del Timestamp
      dataNascita: data['dataNascita'] is Timestamp
          ? (data['dataNascita'] as Timestamp).toDate()
          : DateTime.now(),
      isActive: data['isActive'] ?? true,
      avatarUrl: data['avatarUrl']?.toString() ?? '',
      fascia: data['fascia']?.toString(),
      ordineFascia: int.tryParse(data['ordineFascia']?.toString() ?? ''),
      media: double.tryParse(stats['media']?.toString() ?? ''),
      presenzeAVoto:
          int.tryParse(stats['presenzeAVoto']?.toString() ?? '') ?? 0,
    );
  }

  factory PlayerModel.fromCsvRow(Map<String, dynamic> csvData) {
    final nome = csvData['Nome'].toString();
    final sesso = csvData['Sesso'].toString().trim().toUpperCase();
    final categoria = int.tryParse(csvData['Categoria'].toString()) ?? 1;

    return PlayerModel(
      id: '',
      nome: nome,
      categoria: categoria,
      rank: int.tryParse(csvData['Rank'].toString()) ?? 999,
      prezzo: int.tryParse(csvData['Prezzo'].toString()) ?? 1,
      punteggioMedio:
          double.tryParse(csvData['Punteggio medio'].toString()) ?? 0.0,
      sesso: sesso,
      dataNascita: _parseCsvDate(csvData['Data di nascita'].toString().trim()),
      isActive: true,
      avatarUrl: PlayerAvatar.urlFor(
        nome: nome,
        sesso: sesso,
        categoria: categoria,
      ),
    );
  }

  static DateTime _parseCsvDate(String dateStr) {
    if (dateStr.isEmpty) return DateTime.now();
    final parsed = DateTime.tryParse(dateStr);
    if (parsed != null) return parsed;
    try {
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        final year = parts[0];
        final month = parts[1].padLeft(2, '0');
        final day = parts[2].padLeft(2, '0');
        return DateTime.parse('$year-$month-$day');
      }
    } catch (_) {}
    return DateTime.now();
  }

  Map<String, dynamic> toMap() {
    return {
      'nome': nome,
      'categoria': categoria,
      'rank': rank,
      'prezzo': prezzo,
      'punteggioMedio': punteggioMedio,
      'sesso': sesso,
      'dataNascita': Timestamp.fromDate(dataNascita),
      'isActive': isActive,
      'avatarUrl': avatarUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
