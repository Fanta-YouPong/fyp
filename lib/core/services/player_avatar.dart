/// Costruzione dell'URL avatar DiceBear per un giocatore — logica PURA,
/// nessuna dipendenza da Firestore/UI (testabile in isolamento).
///
/// Stile `personas` (più sobrio di `avataaars`, adatto a un ranking sportivo
/// reale). Tre canali indipendenti di personalizzazione, scelti con l'utente:
/// - `hair`: pool di acconciature diverso per sesso (colpo d'occhio in lista)
/// - `clothingColor`: tavolozza abiti diversa per sesso
/// - `backgroundColor`: fisso per categoria (oro/argento/bronzo/grigio),
///   così le fasce di valore si riconoscono a vista nel mercato
///
/// Il seed resta il nome del giocatore: stabile tra un import e l'altro.
class PlayerAvatar {
  PlayerAvatar._();

  /// Sfondo per categoria: 1ª oro, 2ª argento, 3ª bronzo, 4ª grigio (Top 1000).
  static const Map<int, String> categoryBackground = {
    1: 'f5c518',
    2: 'c4c4c4',
    3: 'ce8946',
    4: '8a97a8',
  };

  /// Acconciature a lettura più femminile (pool ristretto, non esaustivo:
  /// `personas` ne offre 20 in totale — qui una selezione deliberata).
  static const List<String> femaleHair = [
    'long', 'pigtails', 'curlyBun', 'bobCut', 'bobBangs', 'curly',
    'straightBun', 'extraLong',
  ];

  /// Acconciature a lettura più maschile.
  static const List<String> maleHair = [
    'buzzcut', 'fade', 'sideShave', 'shortCombover', 'mohawk', 'beanie',
    'cap', 'shortComboverChops', 'curlyHighTop', 'bunUndercut',
  ];

  static const List<String> femaleClothingColor = ['be185d', '7c3aed', 'ea580c'];
  static const List<String> maleClothingColor = ['1d4ed8', '334155', '0f766e'];

  /// Costruisce l'URL avatar per [nome]/[sesso]/[categoria].
  static String urlFor({
    required String nome,
    required String sesso,
    required int categoria,
  }) {
    final isFemale = sesso.trim().toUpperCase() == 'F';
    final hair = isFemale ? femaleHair : maleHair;
    final clothing = isFemale ? femaleClothingColor : maleClothingColor;
    final background = categoryBackground[categoria] ?? categoryBackground[4]!;
    final facialHairProbability = isFemale ? 0 : 30;

    final seed = Uri.encodeComponent(nome);
    return 'https://api.dicebear.com/9.x/personas/png'
        '?seed=$seed'
        '&hair=${hair.join(',')}'
        '&clothingColor=${clothing.join(',')}'
        '&backgroundColor=$background'
        '&facialHairProbability=$facialHairProbability'
        '&size=128';
  }
}
