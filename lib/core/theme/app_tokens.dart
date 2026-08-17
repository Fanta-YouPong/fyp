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
  /// Badge e pastiglia del voto.
  ///
  /// Gradino aggiunto dal redesign 2026. Gli altri gradini NON sono stati
  /// toccati: il redesign li ri-punta widget per widget, e i loro valori
  /// cambiano solo quando nessuna call-site dipende più dai vecchi numeri
  /// (docs/design-export-inventory.md §7.3).
  static const double xs = 6;

  /// Elementi piccoli: badge, chip.
  static const double sm = 8;

  /// Standard: bottoni, input, card compatte.
  static const double md = 12;

  /// Card e contenitori principali.
  static const double lg = 16;

  /// Sheet e superfici modali.
  static const double xl = 20;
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
  /// Padding orizzontale di pagina.
  static const double pagePadding = 16;

  /// Larghezza massima del contenuto su viewport medium.
  static const double contentMaxWidthMedium = 720;

  /// Larghezza massima del contenuto su viewport expanded.
  static const double contentMaxWidthExpanded = 1080;

  /// Larghezza massima dei form (auth, dialoghi larghi).
  static const double formMaxWidth = 440;

  /// Altezza minima dei target touch principali.
  static const double minTouchTarget = 48;
}
