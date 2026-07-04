import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/market/models/market_draft.dart';

PlayerModel _p(String id, int cat, {int prezzo = 10}) => PlayerModel(
      id: id,
      nome: 'P$id',
      categoria: cat,
      rank: 1,
      prezzo: prezzo,
      punteggioMedio: 6.0,
      sesso: 'M',
      dataNascita: DateTime(2000, 1, 1),
      avatarUrl: '',
    );

List<PlayerModel> _validRoster({int prezzo = 10}) => [
      for (var i = 0; i < 3; i++) _p('c1_$i', 1, prezzo: prezzo),
      for (var i = 0; i < 7; i++) _p('c2_$i', 2, prezzo: prezzo),
      for (var i = 0; i < 10; i++) _p('c3_$i', 3, prezzo: prezzo),
      for (var i = 0; i < 5; i++) _p('c4_$i', 4, prezzo: prezzo),
    ];

void main() {
  group('MarketDraft', () {
    test('rosa valida 3/7/10/5 entro budget => completa', () {
      final draft = MarketDraft(players: _validRoster(prezzo: 10)); // costo 250
      expect(draft.players.length, 25);
      expect(draft.totalCost, 250);
      expect(draft.remainingBudget, MarketDraft.maxBudget - 250);
      expect(draft.isRosterComplete, isTrue);
    });

    test('categoria incompleta => non completa', () {
      final roster = _validRoster()..removeLast(); // 24, manca un cat4
      final draft = MarketDraft(players: roster);
      expect(draft.isCategoryComplete(4), isFalse);
      expect(draft.isRosterComplete, isFalse);
    });

    test('oltre budget => non completa', () {
      final draft = MarketDraft(players: _validRoster(prezzo: 20)); // 25*20=500 > 350
      expect(draft.totalCost, 500);
      expect(draft.isRosterComplete, isFalse);
    });

    test('isCategoryComplete per ogni categoria', () {
      final draft = MarketDraft(players: _validRoster());
      for (var cat = 1; cat <= 4; cat++) {
        expect(draft.isCategoryComplete(cat), isTrue, reason: 'cat $cat');
      }
    });
  });
}
