import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/market/models/market_catalog_view.dart';

PlayerModel _player(
  String id, {
  String name = 'André De Luca',
  int category = 1,
  String gender = 'M',
  String? tier = '1.1',
  int price = 30,
  double? media,
}) => PlayerModel(
  id: id,
  nome: name,
  categoria: category,
  rank: 1,
  prezzo: price,
  punteggioMedio: 0,
  sesso: gender,
  dataNascita: DateTime(2000),
  avatarUrl: '',
  fascia: tier,
  media: media,
);

void main() {
  test('interseca nome, categoria, genere, fascia, prezzo e rosa', () {
    final view = MarketCatalogView()
      ..gender = 'M'
      ..tier = '1.1'
      ..price = (min: 20, max: 40)
      ..hideRoster = true;
    final filtered = view.matching(
      view.playersInCategory([
        _player('match'),
        _player('nome', name: 'Andrea Bianchi'),
        _player('cat', category: 2),
        _player('sesso', gender: 'F'),
        _player('fascia', tier: null),
        _player('gia-in-rosa'),
        _player('caro', price: 80),
      ], 1),
      query: '  LUCA André  ',
      rosterIds: {'gia-in-rosa'},
    );
    expect(filtered.map((p) => p.id), ['match']);
  });

  test('ordina anche le medie negative e lascia i senza voto in fondo', () {
    final view = MarketCatalogView()..sort = PlayerSort.mediaDesc;
    final sorted = view.matching(
      view.playersInCategory([
        _player('senza-voto'),
        _player('negativo', media: -2),
        _player('anomalo', media: double.nan),
        _player('z-omonimo', media: 5),
        _player('a-omonimo', media: 5),
      ], 0),
      query: '',
    );
    expect(sorted.map((p) => p.id), [
      'a-omonimo',
      'z-omonimo',
      'negativo',
      'anomalo',
      'senza-voto',
    ]);
  });
}
