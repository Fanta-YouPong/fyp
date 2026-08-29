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

  // --- Sopra le superfici navy ---
  // Il navy e' l'UNICA superficie scura ammessa per schermata. Sopra di esso
  // il bianco pieno e' il primo livello; questi sono il secondo e il terzo.
  // NON si ottengono con `Colors.white70`: un bianco trasparente cambia tinta
  // col fondo e non e' misurabile.
  /// Etichette e metadati sopra il navy.
  static const Color onBrandMuted = Color(0xFFB8CCE2);

  /// Terzo livello sopra il navy. Mai per testo lungo.
  static const Color onBrandFaint = Color(0xFF7FB2E5);

  /// Velatura chiara sopra il navy: caselle, pastiglie di stato, tracce.
  /// Il design system ammette il bianco al 10-16% e nient'altro.
  static Color onBrandVeil = Colors.white.withValues(alpha: 0.14);

  /// Verde vivo che si legge SOLO sopra il navy.
  ///
  /// `--fyp-success-bright`. Sul bianco non ha contrasto sufficiente e non va
  /// mai usato li': esiste perche' [successInk], che sul bianco e' corretto,
  /// sopra `brandDark` sparisce. E' la coppia speculare di [successInk], non
  /// una seconda tinta di riuscita.
  static const Color successBright = Color(0xFF4ADE9E);

  // --- Neutri (scala slate) ---
  /// Fondo pagina: freddo, sceglie di STACCARE le card bianche invece di
  /// sfumarci dentro. Era 0xFFF8FAFC, a un soffio dal bianco delle card.
  static const Color background = Color(0xFFEEF1F5);
  static const Color surface = Colors.white;
  static const Color surfaceDim = Color(0xFFF1F5F9);
  static const Color border = Color(0xFFE2E8F0);
  static const Color divider = Color(0xFFE2E8F0);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);

  /// Etichette e didascalie: più chiaro di [textSecondary] ma ancora AA su
  /// bianco. Introdotto dal redesign 2026 per non usare [textDisabled] come
  /// "grigio chiaro" generico: quello indica SOLO un controllo disabilitato, e
  /// riusarlo per un'etichetta viva fa sembrare spento ciò che è attivo.
  static const Color textTertiary = Color(0xFF64748B);

  static const Color textDisabled = Color(0xFF94A3B8);

  /// Velo dietro dialog, foglietti e drawer.
  ///
  /// Non e' un nero: e' [textPrimary] al 45%. Un nero puro spegne i colori
  /// sotto e fa leggere il velo come un buco; il navy li desatura restando
  /// dello stesso freddo del resto della palette. 0x73 = 45% di 255.
  static const Color scrim = Color(0x730F172A);

  // --- Semantici (contrasto AA su fondo chiaro) ---
  /// Verde di riuscita, ruolo TINTA: tratti e velature con alpha.
  ///
  /// NON e' un colore da testo. Misura WCAG: 3.18:1 sul bianco e 2.83:1 su
  /// [successSoft] — sotto la soglia AA del testo (4.5) e, sul soft, perfino
  /// sotto quella degli elementi non testuali (3.0). Per qualunque glifo, e
  /// per qualunque superficie piena con testo bianco sopra, si usa
  /// [successInk].
  static const Color success = Color(0xFF0FA47A);
  static const Color successSoft = Color(0xFFE3F6F0);

  /// Verde di riuscita, ruolo INCHIOSTRO: cifre, etichette, icone, e le
  /// superfici piene con testo bianco sopra (le SnackBar).
  ///
  /// 5.31:1 sul bianco e 4.73:1 su [successSoft]: entrambi MIGLIORI del
  /// 5.02/4.52 che dava il verde unico precedente. Tenere i due ruoli
  /// separati e' quello che permette alla tinta di essere piu' viva senza
  /// che il testo diventi illeggibile.
  static const Color successInk = Color(0xFF0F7A5A);
  static const Color warning = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFEF3E4);

  /// Ambra d'avviso, ruolo INCHIOSTRO: `--fyp-warning-ink`. Il testo lungo
  /// dentro un avviso si scrive con questo; [warning] resta la TINTA che fa
  /// bordo, icona e titolo.
  static const Color warningInk = Color(0xFF8A5A08);
  static const Color error = Color(0xFFE11D48);
  static const Color errorSoft = Color(0xFFFDECEF);

  /// Rosso d'errore, ruolo INCHIOSTRO: `--fyp-error-ink`.
  ///
  /// Esiste per lo stesso motivo di [successInk]: [error] su [errorSoft] misura
  /// 4.12:1, sotto la soglia AA del testo. Questo token e' dichiarato dal
  /// design system e viene usato dai componenti NUOVI (chip di delta negativo,
  /// banner) dove il testo sta sopra il fondo tenue.
  ///
  /// **Non riclassifica i chiamanti esistenti di [error]**: quella e' la
  /// bonifica registrata come debito aperto in `docs/design-deviations.md` e
  /// va fatta caso per caso, distinguendo testo da tratto.
  static const Color errorInk = Color(0xFFBE123C);
  static const Color info = brandBlue;

  /// Fondo tenue dell'informazione. NON e' piu' un alias di
  /// [brandBlueSoft]: erano lo stesso colore per comodita', ma sono due
  /// ruoli diversi — uno segnala uno STATO, l'altro una SELEZIONE — e
  /// tenerli uguali rendeva indistinguibile un avviso da una riga scelta.
  static const Color infoSoft = Color(0xFFF7FAFD);

  /// Blu d'informazione, ruolo INCHIOSTRO: `--fyp-info-ink`.
  static const Color infoInk = Color(0xFF0F4E82);

  // --- Categorie atleta: oro / argento / bronzo / ardesia ---
  // ATTENZIONE: questi NON sono i colori del podio di classifica, che ha i
  // suoi (vedi sotto). Coincidevano, e la coincidenza ha confuso due cose
  // diverse: la 1ª categoria e' un ATTRIBUTO PERMANENTE dell'atleta, il primo
  // posto e' un ESITO che cambia ogni giornata. Un token solo per entrambi
  // significa che ritoccare il podio ridipinge le categorie.
  static const Color gold = Color(0xFFB45309);
  static const Color goldSoft = Color(0xFFFEF3C7);
  static const Color silver = Color(0xFF64748B);
  static const Color silverSoft = Color(0xFFF1F5F9);
  static const Color bronze = Color(0xFF92400E);
  static const Color bronzeSoft = Color(0xFFFBEEE3);

  // --- Podio classifica (1º, 2º, 3º posto) ---
  // Sono INCHIOSTRI: nascono per essere letti come cifra o etichetta sopra una
  // superficie chiara, quindi sono piu' scuri delle tinte di categoria. Il
  // bronzo coincide con quello di categoria; oro e argento no, ed e'
  // esattamente il motivo per cui la famiglia esiste separata.
  static const Color podiumGold = Color(0xFF8A5A08);
  static const Color podiumGoldSoft = Color(0xFFFEF3C7);
  static const Color podiumSilver = Color(0xFF475569);
  static const Color podiumSilverSoft = Color(0xFFF1F5F9);
  static const Color podiumBronze = Color(0xFF92400E);
  static const Color podiumBronzeSoft = Color(0xFFFBEEE3);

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

  // --- Inchiostri di categoria ---
  // Terzo ruolo della tripletta: la TINTA fa il dorso della riga, il SOFT il
  // fondo dell'avatar e della sigla, l'INCHIOSTRO il testo che ci sta sopra.
  // Mancavano, e la sigla di categoria veniva scritta con la tinta — che sul
  // proprio fondo tenue non regge il contrasto AA.
  //
  // Due valori coincidono con tinte di altre categorie (`cat1Ink` col bronzo,
  // `cat2Ink` con la 4ª): è così nel design system, e non è una svista da
  // «semplificare» riusando l'altro token. Sono ruoli diversi.
  static const Color cat1Ink = Color(0xFF92400E);
  static const Color cat2Ink = Color(0xFF475569);
  static const Color cat3Ink = Color(0xFF7A4A12);
  static const Color cat4Ink = Color(0xFF334155);

  /// Inchiostro della categoria [c] (1-4). Fuori intervallo ⇒ 4ª.
  static Color categoriaInk(int c) => switch (c) {
    1 => cat1Ink,
    2 => cat2Ink,
    3 => cat3Ink,
    _ => cat4Ink,
  };

  // --- Riga gia' scelta / gia' in rosa ---
  // `--fyp-owned-*`. NON coincide con la coppia success/successSoft: il verde
  // di riuscita annuncia un ESITO ("salvato", "valido"), questo descrive uno
  // STATO PERMANENTE della riga ("ce l'hai gia'"). Tenerli uguali faceva
  // leggere ogni riga della rosa come una conferma appena avvenuta.
  static const Color ownedSoft = Color(0xFFF0FAF6);
  static const Color ownedBorder = Color(0xFF9FDCC6);

  /// Bordo dell'avviso informativo. `--fyp-info-soft` e' quasi bianco: senza
  /// un bordo proprio il banner info non avrebbe alcun perimetro visibile.
  static const Color infoBorder = Color(0xFFBBD3EA);

  /// Traccia neutra dell'anello di completamento rosa, su fondo chiaro.
  static const Color ringTrack = Color(0xFFD3DAE3);

  // --- Stato selezionato (linguaggio condiviso mercato/formazione) ---
  // Stessi tre ruoli del verde di riuscita, stessi vincoli di contrasto:
  // [selected] fa i tratti, [selectedInk] i glifi e i fondi pieni.
  static const Color selected = success;
  static const Color selectedSoft = successSoft;
  static const Color selectedInk = successInk;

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

  // --- Pastiglia del voto: fondo tenue + inchiostro per ogni fascia ---
  // Il redesign 2026 disaccoppia i tre ruoli che prima erano un solo colore con
  // opacità diverse: la TINTA fa il bordo, il FONDO TENUE la superficie,
  // l'INCHIOSTRO la cifra. L'alpha calcolato non regge il contrasto AA su tutte
  // e sei le fasce, questi valori sì (sono misurati, non derivati).
  //
  // La fascia 6-8 qui si chiama `Yellow` come nel resto del repo; l'export la
  // chiama "amber". Stesso esadecimale, nomi diversi: non rinominare i token
  // esistenti solo per allinearsi al lessico dell'export.
  static const Color voteGreySoft = Color(0xFFF1F5F9);
  static const Color voteRedSoft = Color(0xFFFDECEF);
  static const Color voteOrangeSoft = Color(0xFFFDECE2);
  static const Color voteYellowSoft = Color(0xFFFDF3E3);
  static const Color voteGreenSoft = Color(0xFFE7F6EC);
  static const Color voteDarkGreenSoft = Color(0xFFE1EFE4);

  static const Color voteOrangeInk = Color(0xFF9A3412);
  static const Color voteYellowInk = Color(0xFF8A5A08);

  /// Fondo tenue e inchiostro della pastiglia, per la [tinta] restituita da
  /// `scoreColor()`.
  ///
  /// **Perché prende la tinta e non il punteggio**: le soglie della scala voti
  /// (4/6/8/10) sono una REGOLA DI GIOCO e vivono in UN SOLO posto,
  /// `score_colors.dart`. Se questa funzione accettasse un `double` dovrebbe
  /// riscriverle, e da quel momento esisterebbero due mappature che possono
  /// divergere in silenzio. Prendendo la tinta già decisa, `scoreColor()` resta
  /// l'unica autorità sulle soglie e qui si aggiunge solo l'accoppiamento
  /// cromatico.
  static ({Color fondo, Color inchiostro}) votePill(Color tinta) {
    if (tinta == voteGrey) {
      return (fondo: voteGreySoft, inchiostro: inkNeutro);
    }
    if (tinta == voteRed) return (fondo: voteRedSoft, inchiostro: inkMalus);
    if (tinta == voteOrange) {
      return (fondo: voteOrangeSoft, inchiostro: voteOrangeInk);
    }
    if (tinta == voteYellow) {
      return (fondo: voteYellowSoft, inchiostro: voteYellowInk);
    }
    if (tinta == voteGreen) {
      return (fondo: voteGreenSoft, inchiostro: inkBonus);
    }
    if (tinta == voteDarkGreen) {
      // L'export non definisce un inchiostro per la fascia >= 10 e ripiega su
      // quello del verde: qui si fa lo stesso, deliberatamente.
      return (fondo: voteDarkGreenSoft, inchiostro: inkBonus);
    }
    // Tinta fuori scala: non deve accadere finché la sorgente è scoreColor().
    // Si ripiega sul neutro invece di lanciare, perché una pastiglia grigia è
    // un difetto visibile e riparabile, un crash in lista no.
    return (fondo: voteGreySoft, inchiostro: inkNeutro);
  }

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
