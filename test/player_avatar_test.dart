import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/player_avatar.dart';

void main() {
  group('PlayerAvatar.urlFor', () {
    test('usa lo stile personas', () {
      final url = PlayerAvatar.urlFor(nome: 'Mario Rossi', sesso: 'M', categoria: 2);
      expect(url, startsWith('https://api.dicebear.com/9.x/personas/png'));
    });

    test('seed = nome codificato (stabile tra import diversi)', () {
      final a = PlayerAvatar.urlFor(nome: 'Anna Bianchi', sesso: 'F', categoria: 1);
      final b = PlayerAvatar.urlFor(nome: 'Anna Bianchi', sesso: 'F', categoria: 1);
      expect(a, b);
      expect(a, contains('seed=${Uri.encodeComponent('Anna Bianchi')}'));
    });

    test('facialHairProbability 0 per le donne, 30 per gli uomini', () {
      final f = PlayerAvatar.urlFor(nome: 'X', sesso: 'F', categoria: 1);
      final m = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 1);
      expect(f, contains('facialHairProbability=0'));
      expect(m, contains('facialHairProbability=30'));
    });

    test('pool di capelli e tavolozza abiti diversi per sesso', () {
      final f = PlayerAvatar.urlFor(nome: 'X', sesso: 'F', categoria: 1);
      final m = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 1);
      expect(f, contains('hair=${PlayerAvatar.femaleHair.join(',')}'));
      expect(m, contains('hair=${PlayerAvatar.maleHair.join(',')}'));
      expect(f, contains('clothingColor=${PlayerAvatar.femaleClothingColor.join(',')}'));
      expect(m, contains('clothingColor=${PlayerAvatar.maleClothingColor.join(',')}'));
    });

    test('sesso case-insensitive ("f" == "F")', () {
      final upper = PlayerAvatar.urlFor(nome: 'X', sesso: 'F', categoria: 1);
      final lower = PlayerAvatar.urlFor(nome: 'X', sesso: 'f', categoria: 1);
      expect(upper, lower);
    });

    test('sfondo distinto per ognuna delle 4 categorie', () {
      final colors = {
        for (final cat in [1, 2, 3, 4])
          cat: PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: cat),
      };
      final backgrounds = colors.values
          .map((u) => RegExp('backgroundColor=([0-9a-f]+)').firstMatch(u)!.group(1))
          .toSet();
      expect(backgrounds, hasLength(4), reason: 'ogni categoria deve avere un colore diverso');
    });

    test('categoria sconosciuta ricade sul colore della 4ª (grigio)', () {
      final unknown = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 99);
      final cat4 = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 4);
      expect(unknown, cat4);
    });
  });
}
