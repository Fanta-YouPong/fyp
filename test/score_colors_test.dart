import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_colors.dart';
import 'package:fyp/core/theme/score_colors.dart';

void main() {
  group('scoreColor — scala unica dei punteggi', () {
    test('null = SV/mai giocato → grigio', () {
      expect(scoreColor(null), AppColors.voteGrey);
    });

    test('0 vero → rosso (il mai-giocato è null, mappato dal chiamante)', () {
      expect(scoreColor(0), AppColors.voteRed);
    });

    test('negativo → rosso (mai grigio)', () {
      expect(scoreColor(-0.5), AppColors.voteRed);
      expect(scoreColor(-10), AppColors.voteRed);
    });

    test('<= 4 → rosso (confine 4.0 incluso)', () {
      expect(scoreColor(0.1), AppColors.voteRed);
      expect(scoreColor(2.5), AppColors.voteRed);
      expect(scoreColor(4.0), AppColors.voteRed);
    });

    test('4 < punteggio < 6 → arancione', () {
      expect(scoreColor(4.1), AppColors.voteOrange);
      expect(scoreColor(5.9), AppColors.voteOrange);
    });

    test('6 <= punteggio < 8 → giallo', () {
      expect(scoreColor(6.0), AppColors.voteYellow);
      expect(scoreColor(7.9), AppColors.voteYellow);
    });

    test('8 <= punteggio < 10 → verde', () {
      expect(scoreColor(8.0), AppColors.voteGreen);
      expect(scoreColor(9.9), AppColors.voteGreen);
    });

    test('>= 10 → verde scuro (i bonus possono superare il 10)', () {
      expect(scoreColor(10.0), AppColors.voteDarkGreen);
      expect(scoreColor(12.5), AppColors.voteDarkGreen);
    });
  });
}
