import 'package:flutter/material.dart';

class AppColors {
  // Impedisce l'istanza della classe
  AppColors._();

  static const Color darkBg = Color(0xFF0B1121);
  static const Color electricBlue = Color(0xFF1D4ED8);
  static const Color rubberRed = Color(0xFFE11D48);
  static const Color metallicGold = Color(0xFFFBBF24);
  
  // Colori di utilità
  static Color glassBackground = Colors.white.withValues(alpha:0.05);
  static Color glassBorder = Colors.white.withValues(alpha:0.1);
}