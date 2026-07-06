import 'package:flutter/material.dart';

/// Colore del punteggio medio secondo la scala FYP condivisa:
/// 0 grigio (mai giocato), <= 4 rosso (negativi inclusi), 4-6 arancione,
/// 6-8 giallo, 8-10 verde, >= 10 verde scuro.
/// Tinte scure delle palette Material: leggibili anche come testo su
/// sfondo chiaro (badge tinta + testo pieno).
Color scoreColor(double punteggioMedio) {
  // 0 esatto = giocatore mai sceso in campo (convenzione del modello:
  // punteggioMedio parte da 0); una media reale di 0.0 è indistinguibile
  // e trattata allo stesso modo.
  if (punteggioMedio == 0) return const Color(0xFF757575); // grigio
  if (punteggioMedio >= 10) return const Color(0xFF1B5E20); // verde scuro
  if (punteggioMedio >= 8) return const Color(0xFF43A047); // verde
  if (punteggioMedio >= 6) return const Color(0xFFF9A825); // giallo
  if (punteggioMedio > 4) return const Color(0xFFEF6C00); // arancione
  return const Color(0xFFD32F2F); // rosso (negativi compresi)
}
