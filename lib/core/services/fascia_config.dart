/// Fasce di classifica UFFICIALI 2026/27 (follow-up 11/07/2026) e campi
/// tecnici di indicizzazione del listino.
///
/// La FASCIA (classificazione ufficiale, PER SESSO) è SEPARATA dalla
/// QUOTAZIONE (`player_pricing.dart`, provvisoria): il ricalcolo della
/// fascia non legge e non scrive MAI il prezzo salvato.
///
/// MIRROR JS: `functions/fasce.js` — tenere allineati (guardia nei test di
/// entrambi i lati).
library;

/// Una fascia ufficiale: etichetta (es. "2.3"), ordine nella tabella del
/// proprio sesso (1 = fascia più alta) e confini INCLUSIVI di ranking.
class FasciaDef {
  const FasciaDef(this.label, this.ordine, this.rankMin, this.rankMax);

  final String label;
  final int ordine;
  final int rankMin;
  final int rankMax;

  bool contains(int rank) => rank >= rankMin && rank <= rankMax;

  /// Categoria implicita nella fascia (primo segmento dell'etichetta).
  int get categoria => int.parse(label.split('.').first);
}

/// Tabelle fasce per sesso, con lookup e perimetro del listino.
class FasciaConfig {
  const FasciaConfig({required this.maschili, required this.femminili});

  /// 11 fasce, ordini 1-11, rank 1-1000.
  final List<FasciaDef> maschili;

  /// 9 fasce, ordini 1-9, rank 1-400.
  final List<FasciaDef> femminili;

  List<FasciaDef> tabellaFor(String sesso) =>
      sesso.trim().toUpperCase() == 'F' ? femminili : maschili;

  /// Ultimo rank ammesso a listino per il sesso (M 1000, F 400): i giocatori
  /// oltre questo limite NON vengono caricati.
  int maxRankFor(String sesso) => tabellaFor(sesso).last.rankMax;

  /// Fascia ufficiale per (sesso, rank); `null` se fuori perimetro.
  FasciaDef? fasciaFor({required String sesso, required int rank}) {
    for (final f in tabellaFor(sesso)) {
      if (f.contains(rank)) return f;
    }
    return null;
  }
}

/// Tabelle ufficiali della stagione 2026/27.
const FasciaConfig fasceUfficiali = FasciaConfig(
  maschili: [
    FasciaDef('1.1', 1, 1, 6),
    FasciaDef('1.2', 2, 7, 12),
    FasciaDef('2.1', 3, 13, 25),
    FasciaDef('2.2', 4, 26, 40),
    FasciaDef('2.3', 5, 41, 70),
    FasciaDef('2.4', 6, 71, 120),
    FasciaDef('3.1', 7, 121, 180),
    FasciaDef('3.2', 8, 181, 250),
    FasciaDef('3.3', 9, 251, 330),
    FasciaDef('3.4', 10, 331, 452),
    FasciaDef('4.1', 11, 453, 1000),
  ],
  femminili: [
    FasciaDef('1.1', 1, 1, 4),
    FasciaDef('1.2', 2, 5, 8),
    FasciaDef('2.1', 3, 9, 25),
    FasciaDef('2.2', 4, 26, 35),
    FasciaDef('2.3', 5, 36, 50),
    FasciaDef('3.1', 6, 51, 80),
    FasciaDef('3.2', 7, 81, 120),
    FasciaDef('3.3', 8, 121, 198),
    FasciaDef('4.1', 9, 199, 400),
  ],
);

/// Token di ricerca per prefissi: per ogni parola del nome, tutti i prefissi
/// di lunghezza 2..15 in minuscolo, deduplicati e ordinati (la UI richiede
/// query di almeno 2 caratteri).
List<String> searchTokensFor(String nome) {
  final tokens = <String>{};
  for (final w in nome.toLowerCase().split(RegExp(r'\s+'))) {
    final max = w.length < 15 ? w.length : 15;
    for (var len = 2; len <= max; len++) {
      tokens.add(w.substring(0, len));
    }
  }
  return tokens.toList()..sort();
}

/// Campi tecnici denormalizzati del documento player: fascia/ordineFascia
/// (classificazione ufficiale) + campi per filtri/ricerca (nomeLower, sc,
/// sf, searchTokens). NON contiene MAI il prezzo.
Map<String, Object> playerIndexFields({
  required String nome,
  required String sesso,
  required int categoria,
  required int rank,
}) {
  final s = sesso.trim().toUpperCase();
  final fascia = fasceUfficiali.fasciaFor(sesso: s, rank: rank);
  return {
    'nomeLower': nome.trim().toLowerCase(),
    'sc': '$s|$categoria',
    'searchTokens': searchTokensFor(nome),
    if (fascia != null) 'fascia': fascia.label,
    if (fascia != null) 'ordineFascia': fascia.ordine,
    if (fascia != null) 'sf': '$s|${fascia.label}',
  };
}
