import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Riga unificata della pagina "Migliori giocatori": costruibile sia
/// dalla vista pubblica `fantagiornate/{gid}/results/{pid}` (chip
/// "Migliori della giornata") sia da `players/{pid}` con le statistiche
/// aggregate dalla publish (altre chip).
class TopPlayerRow extends Equatable {
  final String id;
  final String nome;
  final String sesso;
  final int categoria;
  final String? fascia;
  final int prezzo;
  final String avatarUrl;

  /// Voto nella giornata selezionata (null = S.V. o non pertinente).
  final double? votoGiornata;

  /// Variazione rispetto alla giornata precedente (se calcolabile).
  final double? variazione;

  final double? media;
  final int presenzeAVoto;
  final int acquisti;
  final int schierati;

  const TopPlayerRow({
    required this.id,
    required this.nome,
    required this.sesso,
    required this.categoria,
    this.fascia,
    required this.prezzo,
    required this.avatarUrl,
    this.votoGiornata,
    this.variazione,
    this.media,
    this.presenzeAVoto = 0,
    this.acquisti = 0,
    this.schierati = 0,
  });

  factory TopPlayerRow.fromResultDoc(DocumentSnapshot doc) {
    final m = doc.data() as Map<String, dynamic>? ?? {};
    final presente = m['presente'] == true;
    return TopPlayerRow(
      id: doc.id,
      nome: m['nome']?.toString() ?? '',
      sesso: m['sesso']?.toString() ?? 'M',
      categoria: int.tryParse(m['categoria']?.toString() ?? '') ?? 0,
      fascia: m['fascia']?.toString(),
      prezzo: int.tryParse(m['prezzo']?.toString() ?? '') ?? 0,
      avatarUrl: m['avatarUrl']?.toString() ?? '',
      votoGiornata:
          presente ? (m['votoFinale'] as num?)?.toDouble() : null,
      presenzeAVoto:
          int.tryParse(m['presenzeAVoto']?.toString() ?? '') ?? 0,
    );
  }

  factory TopPlayerRow.fromPlayerDoc(DocumentSnapshot doc) {
    final m = doc.data() as Map<String, dynamic>? ?? {};
    final stats = (m['stats'] as Map<String, dynamic>?) ?? const {};
    return TopPlayerRow(
      id: doc.id,
      nome: m['nome']?.toString() ?? '',
      sesso: m['sesso']?.toString() ?? 'M',
      categoria: int.tryParse(m['categoria']?.toString() ?? '') ?? 0,
      fascia: m['fascia']?.toString(),
      prezzo: int.tryParse(m['prezzo']?.toString() ?? '') ?? 0,
      avatarUrl: m['avatarUrl']?.toString() ?? '',
      votoGiornata: (stats['votoUltima'] as num?)?.toDouble(),
      media: (stats['media'] as num?)?.toDouble(),
      presenzeAVoto:
          int.tryParse(stats['presenzeAVoto']?.toString() ?? '') ?? 0,
      acquisti: int.tryParse(stats['acquisti']?.toString() ?? '') ?? 0,
      schierati:
          int.tryParse(stats['schieratiUltima']?.toString() ?? '') ?? 0,
    );
  }

  TopPlayerRow conVariazione(double? v) => TopPlayerRow(
        id: id,
        nome: nome,
        sesso: sesso,
        categoria: categoria,
        fascia: fascia,
        prezzo: prezzo,
        avatarUrl: avatarUrl,
        votoGiornata: votoGiornata,
        variazione: v,
        media: media,
        presenzeAVoto: presenzeAVoto,
        acquisti: acquisti,
        schierati: schierati,
      );

  @override
  List<Object?> get props => [
        id, nome, sesso, categoria, fascia, prezzo, avatarUrl,
        votoGiornata, variazione, media, presenzeAVoto, acquisti, schierati,
      ];
}
