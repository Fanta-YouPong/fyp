import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_colors.dart';

void main() {
  group('AppColors.voteColorFor', () {
    test('SV (null) → grigio', () {
      expect(AppColors.voteColorFor(null), AppColors.voteGrey);
    });

    test('voto <= 4 → rosso (inclusi 0 e il confine 4.0)', () {
      expect(AppColors.voteColorFor(0), AppColors.voteRed);
      expect(AppColors.voteColorFor(2.5), AppColors.voteRed);
      expect(AppColors.voteColorFor(4.0), AppColors.voteRed);
    });

    test('4 < voto < 6 → arancione', () {
      expect(AppColors.voteColorFor(4.1), AppColors.voteOrange);
      expect(AppColors.voteColorFor(5.9), AppColors.voteOrange);
    });

    test('6 <= voto < 8 → giallo', () {
      expect(AppColors.voteColorFor(6.0), AppColors.voteYellow);
      expect(AppColors.voteColorFor(7.9), AppColors.voteYellow);
    });

    test('8 <= voto < 10 → verde', () {
      expect(AppColors.voteColorFor(8.0), AppColors.voteGreen);
      expect(AppColors.voteColorFor(9.9), AppColors.voteGreen);
    });

    test('voto >= 10 → verde scuro (i bonus possono superare il 10)', () {
      expect(AppColors.voteColorFor(10.0), AppColors.voteDarkGreen);
      expect(AppColors.voteColorFor(12.5), AppColors.voteDarkGreen);
    });
  });
}
