import 'package:flutter/material.dart';
import 'app_colors.dart';

/// UNICA scala colori ufficiale dei punteggi FYP (fasce decise dall'utente,
/// token Tailwind di [AppColors] coerenti col resto della palette):
/// null = SV/mai giocato → grigio; <= 4 rosso (zero vero e negativi
/// inclusi); 4-6 arancione; 6-8 giallo; 8-10 verde; >= 10 verde scuro
/// (i bonus possono superare il 10).
///
/// Convenzione per i chiamanti: chi dispone solo di `punteggioMedio`
/// (0 di default per chi non è mai sceso in campo) mappa 0 → null PRIMA
/// di chiamare, come fa il Riepilogo Roster. Uno 0 passato qui è uno
/// zero "vero" e resta rosso.
Color scoreColor(double? punteggio) {
  if (punteggio == null) return AppColors.voteGrey;
  if (punteggio <= 4) return AppColors.voteRed;
  if (punteggio < 6) return AppColors.voteOrange;
  if (punteggio < 8) return AppColors.voteYellow;
  if (punteggio < 10) return AppColors.voteGreen;
  return AppColors.voteDarkGreen;
}
