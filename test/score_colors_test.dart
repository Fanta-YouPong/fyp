import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/score_colors.dart';

void main() {
  group('scoreColor — fasce del punteggio medio', () {
    const rosso = Color(0xFFD32F2F);
    const arancione = Color(0xFFEF6C00);
    const giallo = Color(0xFFF9A825);
    const verde = Color(0xFF43A047);
    const verdeScuro = Color(0xFF1B5E20);
    const grigio = Color(0xFF757575);

    test('0 = mai giocato: grigio, distinto dal punteggio basso', () {
      expect(scoreColor(0), grigio);
    });

    test('negativo: sempre rosso (non grigio)', () {
      expect(scoreColor(-0.5), rosso);
      expect(scoreColor(-10), rosso);
    });

    test('<= 4 rosso', () {
      expect(scoreColor(0.1), rosso);
      expect(scoreColor(3.9), rosso);
      expect(scoreColor(4), rosso);
    });

    test('> 4 e < 6 arancione', () {
      expect(scoreColor(4.1), arancione);
      expect(scoreColor(5.9), arancione);
    });

    test('>= 6 e < 8 giallo', () {
      expect(scoreColor(6), giallo);
      expect(scoreColor(7.9), giallo);
    });

    test('>= 8 e < 10 verde', () {
      expect(scoreColor(8), verde);
      expect(scoreColor(9.9), verde);
    });

    test('>= 10 verde scuro', () {
      expect(scoreColor(10), verdeScuro);
      expect(scoreColor(12), verdeScuro);
    });
  });
}
