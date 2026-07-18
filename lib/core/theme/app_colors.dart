import 'package:flutter/material.dart';

/// Token colore semantici di FantaYouPong.
///
/// Palette storica del brand: blu profondo `#042E65` e blu medio `#0F64A6`.
/// I ruoli sono semantici (non "che colore è" ma "a cosa serve") così la
/// futura dark mode potrà ridefinirli senza toccare i widget.
class AppColors {
  // Impedisce l'istanza della classe
  AppColors._();

  // --- Brand ---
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

  // --- Stato selezionato (linguaggio verde condiviso mercato/formazione) ---
  static const Color selected = success;
  static const Color selectedSoft = successSoft;

  // --- Token delle fasce di voto ---
  // REGOLA DI GIOCO: la mappatura punteggio→colore è UNICA e vive in
  // score_colors.dart. Non modificare i valori senza decisione di prodotto.
  static const Color voteRed = error; //                voto <= 4
  static const Color voteOrange = Color(
    0xFFEA580C,
  ); // 4 < voto < 6  (orange-600)
  static const Color voteYellow = Color(
    0xFFD97706,
  ); // 6 <= voto < 8 (amber-600)
  static const Color voteGreen = Color(
    0xFF16A34A,
  ); //  8 <= voto < 10 (green-600)
  static const Color voteDarkGreen = Color(
    0xFF166534,
  ); // voto >= 10  (green-800)
  static const Color voteGrey = Color(
    0xFF64748B,
  ); //    SV            (slate-500)
}
