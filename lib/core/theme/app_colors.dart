import 'package:flutter/material.dart';

/// Token colore di FantaYouPong.
///
/// Il file ha due sezioni:
/// - **token semantici** (ruoli: a cosa serve il colore, non che colore è):
///   sono la base del design system e li usa `buildAppTheme()`;
/// - **alias legacy**: la palette Tailwind con cui sono scritte le schermate
///   attuali. Restano ai loro valori originali per non alterare la resa delle
///   pagine finché non vengono migrate una a una.
class AppColors {
  // Impedisce l'istanza della classe
  AppColors._();

  // --- Brand (palette storica: blu profondo + blu medio) ---
  /// Inchiostro di brand: titoli, numeri importanti, superfici di enfasi.
  static const Color brandDark = Color(0xFF042E65);

  /// Blu d'azione: bottoni primari, link, elementi interattivi.
  static const Color brandBlue = Color(0xFF0F64A6);

  /// Variante scura del blu d'azione (pressed/hover).
  static const Color brandBlueDark = Color(0xFF0A4A7E);

  /// Fondo tinto di brand per stati selezionati/evidenze leggere.
  static const Color brandBlueSoft = Color(0xFFE8F1F8);

  // --- Neutri (scala slate) ---
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Colors.white;
  static const Color surfaceDim = Color(0xFFF1F5F9);
  static const Color border = Color(0xFFE2E8F0);
  static const Color divider = Color(0xFFE2E8F0);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textDisabled = Color(0xFF94A3B8);

  // --- Semantici (contrasto AA su fondo chiaro) ---
  static const Color success = Color(0xFF15803D);
  static const Color successSoft = Color(0xFFEAF6EF);
  static const Color warning = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFDF4E7);
  static const Color error = Color(0xFFE11D48);
  static const Color errorSoft = Color(0xFFFDEDF1);
  static const Color info = brandBlue;
  static const Color infoSoft = brandBlueSoft;

  // --- Podio classifica ---
  static const Color gold = Color(0xFFB45309);
  static const Color goldSoft = Color(0xFFFEF3C7);
  static const Color silver = Color(0xFF64748B);
  static const Color silverSoft = Color(0xFFF1F5F9);
  static const Color bronze = Color(0xFF92400E);
  static const Color bronzeSoft = Color(0xFFFBEEE3);

  // --- Categorie giocatore ---
  // Stesse tinte con cui `PlayerAvatar.categoryBackground` colora lo sfondo
  // degli avatar (1ª oro, 2ª argento, 3ª bronzo, 4ª ardesia): filtro e lista
  // parlano così la stessa lingua e la categoria si riconosce a colpo d'occhio.
  // Qui i valori sono le versioni "da inchiostro" (contrasto AA sul soft
  // corrispondente), non gli esadecimali dell'avatar, che sono pensati per
  // fare da fondo a un'illustrazione.
  static const Color cat4 = Color(0xFF475569); // slate-600
  static const Color cat4Soft = Color(0xFFE8EDF2);

  /// Tinta della categoria [c] (1-4). Fuori intervallo ⇒ 4ª.
  static Color categoria(int c) => switch (c) {
    1 => gold,
    2 => silver,
    3 => bronze,
    _ => cat4,
  };

  /// Fondo tenue della categoria [c] (1-4). Fuori intervallo ⇒ 4ª.
  static Color categoriaSoft(int c) => switch (c) {
    1 => goldSoft,
    2 => silverSoft,
    3 => bronzeSoft,
    _ => cat4Soft,
  };

  // --- Stato selezionato (linguaggio condiviso mercato/formazione) ---
  static const Color selected = success;
  static const Color selectedSoft = successSoft;

  // --- Token delle fasce di voto ---
  // REGOLA DI GIOCO: la mappatura punteggio→colore è UNICA e vive in
  // score_colors.dart. Non modificare i valori senza decisione di prodotto.
  static const Color voteRed = error; //                  voto <= 4
  static const Color voteOrange = Color(
    0xFFEA580C,
  ); //   4 < voto < 6  (orange-600)
  static const Color voteYellow = Color(
    0xFFD97706,
  ); //   6 <= voto < 8 (amber-600)
  static const Color voteGreen = Color(
    0xFF16A34A,
  ); //    8 <= voto < 10 (green-600)
  static const Color voteDarkGreen = Color(
    0xFF166534,
  ); // voto >= 10   (green-800)
  static const Color voteGrey = Color(
    0xFF64748B,
  ); //     SV            (slate-500)

  /// Accento delle classifiche di giornata, per distinguerle a colpo d'occhio
  /// dalla generale (che usa il blu di brand). Era un Color(0xFF7C3AED)
  /// dichiarato in cima a leaderboard_page.dart.
  static const Color accentGiornata = Color(0xFF7C3AED);

  // --- Genere (la rosa ha vincoli distinti per M e F) ---
  // Il maschile usa il blu di BRAND e non il blu Material 0xFF2196F3, che
  // accostato al brandBlue leggeva come un secondo blu incoerente.
  static const Color genderM = brandBlue;
  static const Color genderF = Color(0xFFBE185D);

  // --- Inchiostri sui chip di voto ---
  // Testo scuro sopra i fondi tenui prodotti da scoreColor(). I valori sono
  // quelli gia' in uso: sono accoppiati al fondo per il contrasto AA, quindi
  // non vanno "semplificati" verso un token esistente senza rimisurarlo.
  static const Color inkBonus = Color(0xFF14532D); // su verde
  static const Color inkMalus = Color(0xFF881337); // su rosso
  static const Color inkNeutro = Color(0xFF334155); // su grigio

  // --- Gradienti di stato (superfici piene con testo bianco sopra) ---
  // Nominati per STATO, non per schermata: la card della prossima giornata
  // e' oggi l'unica a usarli, ma la semantica e' quella dei banner.
  // Prima erano otto valori esadecimali dentro il widget, e le urgenze non
  // combaciavano con i colori semantici dell'app: il rosso "ultimi minuti"
  // era 0xFFDC2626 mentre error e' 0xFFE11D48, quindi lo stesso concetto
  // aveva due colori a seconda di dove lo si guardava.
  static const List<Color> gradientInfo = [brandBlue, brandDark];
  static const List<Color> gradientWarning = [Color(0xFFD97706), warning];
  static const List<Color> gradientError = [error, Color(0xFF9F1239)];
  static const List<Color> gradientNeutral = [silver, Color(0xFF334155)];

  /// Stato bloccato: distinto da [gradientNeutral], che indica "non ancora
  /// aperto". Nessun equivalente semantico esistente, quindi resta viola.
  static const List<Color> gradientLocked = [
    Color(0xFF7C3AED),
    Color(0xFF5B21B6),
  ];

  // --- ALIAS LEGACY (palette Tailwind) ---
  // DA MIGRARE verso i token semantici sopra, una schermata alla volta.
  // I valori restano quelli originali: cambiarli qui ridipingerebbe di colpo
  // ~25 file senza revisione. Non aggiungere nuovi usi di questi alias.
  static const Color darkBg = Color(0xFF0B1121);
  static const Color electricBlue = Color(0xFF1D4ED8);
  static const Color rubberRed = Color(0xFFE11D48);
  static const Color metallicGold = Color(0xFFFBBF24);
  // Sfondo del loader di avvio. Campionati da fyp_loader_fallback.png, che
  // porta con sé il blu ufficiale dell'animazione: è più scuro e desaturato di
  // electricBlue, quindi non è derivabile dai token esistenti. Lo stesso
  // loaderBgEdge è replicato negli splash nativi (Android, iOS, web) perché la
  // transizione avvenga senza salti di colore.
  static const Color loaderBgCenter = Color(0xFF043373);
  static const Color loaderBgEdge = Color(0xFF012452);

  static Color glassBackground = Colors.white.withValues(alpha: 0.05);
  static Color glassBorder = Colors.white.withValues(alpha: 0.1);
}
