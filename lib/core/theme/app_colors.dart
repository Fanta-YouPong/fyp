import 'package:flutter/material.dart';

class AppColors {
  // Impedisce l'istanza della classe
  AppColors._();

  static const Color darkBg = Color(0xFF0B1121);
  static const Color electricBlue = Color(0xFF1D4ED8);
  static const Color rubberRed = Color(0xFFE11D48);
  static const Color metallicGold = Color(0xFFFBBF24);

  // Token delle fasce di voto (palette Tailwind, coerente con
  // electricBlue=blue-700, rubberRed=rose-600, metallicGold=amber-400).
  // La mappatura punteggio→colore è UNICA e vive in score_colors.dart.
  static const Color voteRed = rubberRed;               // voto <= 4
  static const Color voteOrange = Color(0xFFEA580C);    // 4 < voto < 6  (orange-600)
  static const Color voteYellow = Color(0xFFD97706);    // 6 <= voto < 8 (amber-600, leggibile su sfondo chiaro)
  static const Color voteGreen = Color(0xFF16A34A);     // 8 <= voto < 10 (green-600)
  static const Color voteDarkGreen = Color(0xFF166534); // voto >= 10    (green-800)
  static const Color voteGrey = Color(0xFF64748B);      // SV            (slate-500)

  // Sfondo del loader di avvio. Campionati da fyp_loader_fallback.png, che
  // porta con sé il blu ufficiale dell'animazione: è più scuro e desaturato di
  // electricBlue, quindi non è derivabile dai token esistenti. Lo stesso
  // loaderBgEdge è replicato negli splash nativi (Android, iOS, web) perché la
  // transizione avvenga senza salti di colore.
  static const Color loaderBgCenter = Color(0xFF043373);
  static const Color loaderBgEdge = Color(0xFF012452);

  // Colori di utilità
  static Color glassBackground = Colors.white.withValues(alpha:0.05);
  static Color glassBorder = Colors.white.withValues(alpha:0.1);
}