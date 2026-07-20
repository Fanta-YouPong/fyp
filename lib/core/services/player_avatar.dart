/// Costruzione dell'URL avatar DiceBear per un giocatore — logica PURA,
/// nessuna dipendenza da Firestore/UI (testabile in isolamento).
///
/// Stile `personas` (più sobrio di `avataaars`, adatto a un ranking sportivo
/// reale). Canali di personalizzazione, scelti con l'utente:
/// - `hair`: pool "normale" (niente stravaganze o copricapi), diverso per sesso
/// - `clothingColor`: tavolozza abiti diversa per sesso
/// - `backgroundColor`: fisso per categoria (oro/argento/bronzo/grigio),
///   così le fasce di valore si riconoscono a vista nel mercato
/// - `eyes`/`mouth`/`nose`/`facialHair`: ristretti a tratti sereni e sobri —
///   occhi sempre aperti (con una minoranza in occhiali normali, mai da
///   sole), espressioni serene, niente rughe, barbe non caricaturali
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

  /// Acconciature femminili "normali": niente stili stravaganti né copricapi.
  static const List<String> femaleHair = [
    'long',
    'bobCut',
    'curly',
    'curlyBun',
    'bobBangs',
    'straightBun',
    'extraLong',
  ];

  /// Acconciature maschili "normali": niente stili stravaganti né copricapi.
  static const List<String> maleHair = [
    'shortCombover',
    'buzzcut',
    'fade',
    'balding',
    'bald',
  ];

  static const List<String> femaleClothingColor = [
    'be185d',
    '7c3aed',
    'ea580c',
  ];
  static const List<String> maleClothingColor = ['1d4ed8', '334155', '0f766e'];

  /// Occhi: sempre aperti; `glasses` (occhiali normali, mai da sole) compare
  /// una sola volta su un pool di 6 → ~17% dei giocatori li porta.
  static const List<String> eyes = [
    'open',
    'open',
    'open',
    'open',
    'open',
    'glasses',
  ];

  /// Bocca: solo espressioni serene/sorridenti (niente ciuccio, imbronciato
  /// o sorpreso).
  static const List<String> mouth = ['smile', 'bigSmile', 'smirk', 'lips'];

  /// Naso: niente rughe.
  static const List<String> nose = ['mediumRound', 'smallRound'];

  /// Barba/baffi (si applica solo agli uomini, 30% di probabilità): solo
  /// stili normali, niente barbe caricaturali (piramide, tricheco).
  static const List<String> facialHair = [
    'beardMustache',
    'goatee',
    'shadow',
    'soulPatch',
  ];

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
        '&eyes=${eyes.join(',')}'
        '&mouth=${mouth.join(',')}'
        '&nose=${nose.join(',')}'
        '&facialHair=${facialHair.join(',')}'
        '&facialHairProbability=$facialHairProbability'
        '&size=128';
  }
}
