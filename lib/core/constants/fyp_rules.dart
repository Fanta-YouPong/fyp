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

  /// FIRMA delle regole: una stringa che cambia se cambia un vincolo.
  ///
  /// X-03 — questo file è uno SPECCHIO di `functions/validators.js` nel repo
  /// gestfyp, e finora le due copie potevano divergere in silenzio. Il server
  /// resta l'autorità e rifiuta comunque una rosa non valida; il problema è
  /// che un client disallineato promette all'utente qualcosa che il backend
  /// nega, o gli vieta qualcosa di consentito. L'utente vede un pulsante
  /// spento e non ha modo di sapere perché.
  ///
  /// `saveRoster` e `saveLineup` restituiscono la firma calcolata dal server
  /// — chiamate che ci sono già, quindi il controllo non costa un giro in
  /// più. Il confronto vive in [firmaDisallineata].
  static String get firma {
    final cat = [1, 2, 3, 4].map((c) => rosterCategoryLimits[c]).join('.');
    return 'b$maxBudget-r$totalRosterSize-c$cat-t$totalTitolari'
        '-s$titolariCat12.$titolariCat34-p$maxPanchina';
  }

  /// Vero se la firma del server è nota e diversa dalla nostra.
  ///
  /// Una firma assente NON è un disallineamento: significa che il backend è
  /// una versione precedente a X-03, oppure che la risposta non la porta.
  /// Trattare "non lo so" come "è rotto" produrrebbe un allarme permanente
  /// per tutti — e un allarme che c'è sempre viene ignorato, compreso il
  /// giorno in cui è vero.
  static bool firmaDisallineata(Object? firmaServer) {
    if (firmaServer is! String || firmaServer.isEmpty) return false;
    return firmaServer != firma;
  }
}
