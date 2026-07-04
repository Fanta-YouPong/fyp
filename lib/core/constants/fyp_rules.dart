/// Regole di gioco centralizzate (rosa e formazione).
///
/// Unica fonte di verità per i vincoli, così da evitare divergenze tra
/// MarketDraft, LineupDraft, AdminService e UI (era la causa del bug B1).
class FypRules {
  FypRules._();

  // --- Rosa (25 giocatori) ---
  static const int maxBudget = 350;
  static const int totalRosterSize = 25;

  /// Numero di giocatori per categoria nella rosa: 3 / 7 / 10 / 5 (Top 1000).
  static const Map<int, int> rosterCategoryLimits = {1: 3, 2: 7, 3: 10, 4: 5};

  // --- Formazione (11 titolari) ---
  static const int totalTitolari = 11;

  /// Titolari richiesti tra 1ª e 2ª categoria.
  static const int titolariCat12 = 5;

  /// Titolari richiesti tra 3ª e 4ª categoria (Top 1000).
  static const int titolariCat34 = 6;

  /// Slot di panchina (sostituti ordinati) per fantagiornata.
  static const int maxPanchina = 5;
}
