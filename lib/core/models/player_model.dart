import 'package:cloud_firestore/cloud_firestore.dart';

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
  });

  factory PlayerModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    
    // SAFE PARSING: Previene i crash se Firestore restituisce tipi inattesi (es. int come double o Timestamp come String)
    return PlayerModel(
      id: doc.id,
      nome: data['nome']?.toString() ?? 'Sconosciuto',
      categoria: int.tryParse(data['categoria']?.toString() ?? '') ?? 1,
      rank: int.tryParse(data['rank']?.toString() ?? '') ?? 999,
      prezzo: int.tryParse(data['prezzo']?.toString() ?? '') ?? 1,
      punteggioMedio: double.tryParse(data['punteggioMedio']?.toString() ?? '') ?? 0.0,
      sesso: data['sesso']?.toString() ?? 'M',
      // Gestione sicura del Timestamp
      dataNascita: data['dataNascita'] is Timestamp 
          ? (data['dataNascita'] as Timestamp).toDate() 
          : DateTime.now(),
      isActive: data['isActive'] ?? true,
      avatarUrl: data['avatarUrl']?.toString() ?? '',
    );
  }

  // Costruttore CSV invariato...
  factory PlayerModel.fromCsvRow(Map<String, dynamic> csvData) {
    final nome = csvData['Nome'].toString();
    final sesso = csvData['Sesso'].toString().trim().toUpperCase();
    final encodedName = Uri.encodeComponent(nome);
    
    String extraParams = sesso == 'F' ? '&facialHairProbability=0' : '&facialHairProbability=30';
    final avatar = 'https://api.dicebear.com/9.x/avataaars/png?seed=$encodedName$extraParams&backgroundColor=1D4ED8&size=128';

    return PlayerModel(
      id: '', 
      nome: nome,
      categoria: int.tryParse(csvData['Categoria'].toString()) ?? 1,
      rank: int.tryParse(csvData['Rank'].toString()) ?? 999,
      prezzo: int.tryParse(csvData['Prezzo'].toString()) ?? 1,
      punteggioMedio: double.tryParse(csvData['Punteggio medio'].toString()) ?? 0.0,
      sesso: sesso,
      dataNascita: _parseCsvDate(csvData['Data di nascita'].toString().trim()), 
      isActive: true,
      avatarUrl: avatar,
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