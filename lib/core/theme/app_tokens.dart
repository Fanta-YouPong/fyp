/// Scale dimensionali del design system: spaziature, raggi, layout.
/// Un solo posto per i "numeri magici" della UI.
library;

/// Scala di spaziatura (multipli di 4).
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Raggi di curvatura.
abstract final class AppRadius {
  /// Chip di etichetta e micro-etichetta.
  ///
  /// NON è il raggio della pastiglia del voto: quella ha metriche di
  /// componente proprie (8 · 9 · 9 · 10) in `vote_badge.dart`, dipendenti dal
  /// contesto e deliberatamente scollegate da questa scala.
  static const double xs = 6;

  /// Chip, quota, casella indice.
  static const double sm = 9;

  /// Bottone e campo di testo.
  static const double md = 12;

  /// Card e riga atleta.
  static const double lg = 14;

  /// Card di comando: la superficie che porta l'azione principale della
  /// schermata. Un solo gradino sopra la card normale, non un contenitore
  /// diverso.
  static const double xl = 18;

  /// Bottom sheet.
  ///
  /// Era servito da [xl] finché quel gradino valeva 20. Con la revision
  /// adottata i due ruoli si separano — comando 18, foglietto 22 — e tenerli
  /// sullo stesso token avrebbe fatto scivolare in silenzio tutti i foglietti
  /// dell'app insieme alla card di comando della Home.
  static const double sheet = 22;
}

/// Breakpoint semantici (cambiano il LAYOUT, non i componenti).
abstract final class AppBreakpoints {
  /// Sotto: telefono (bottom navigation, colonna singola).
  static const double medium = 600;

  /// Sopra: desktop (rail estesa, layout a colonne dove utile).
  static const double expanded = 1024;
}

/// Vincoli di layout condivisi.
abstract final class AppLayout {
  /// Padding **ORIZZONTALE** di pagina.
  ///
  /// Il token del design system è dichiarato orizzontale, e non governa lo
  /// spazio verticale: usarlo anche lì (`EdgeInsets.all`) gonfiava ogni pagina
  /// di 2px in alto e in basso quando è passato da 16 a 18, abbastanza da
  /// spingere l'ultimo bottone di una pagina fuori dallo schermo. Il ritmo
  /// verticale resta quello della scala di spaziatura.
  static const double pagePadding = 18;

  /// Larghezza massima del contenuto su viewport medium.
  static const double contentMaxWidthMedium = 720;

  /// Larghezza massima del contenuto su viewport expanded.
  static const double contentMaxWidthExpanded = 1080;

  /// Larghezza massima dei form (auth, dialoghi larghi).
  static const double formMaxWidth = 440;

  /// Altezza minima dei target touch principali.
  static const double minTouchTarget = 48;
}

/// Spessori di tratto.
///
/// Non sono raggi né spaziature: descrivono **quanto è spesso un segno**, e
/// nel design system hanno tre valori con tre usi precisi.
abstract final class AppStroke {
  /// Bordo standard di card, riga, campo.
  static const double hairline = 1;

  /// Contorno tratteggiato: uno slot vuoto, un posto che aspetta di essere
  /// riempito.
  static const double dashed = 1.5;

  /// **Dorso di categoria**: il bordo sinistro colorato della riga atleta.
  ///
  /// È il dispositivo visivo più riconoscibile del redesign, e vale solo lì —
  /// riga atleta, slot di pagella, card di slot mancante. Non è un accento
  /// decorativo da appoggiare a una card qualsiasi.
  static const double spine = 3;
}
