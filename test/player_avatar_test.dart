import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/player_avatar.dart';

void main() {
  group('PlayerAvatar.urlFor', () {
    test('usa lo stile personas', () {
      final url = PlayerAvatar.urlFor(
        nome: 'Mario Rossi',
        sesso: 'M',
        categoria: 2,
      );
      expect(url, startsWith('https://api.dicebear.com/9.x/personas/png'));
    });

    test('seed = nome codificato (stabile tra import diversi)', () {
      final a = PlayerAvatar.urlFor(
        nome: 'Anna Bianchi',
        sesso: 'F',
        categoria: 1,
      );
      final b = PlayerAvatar.urlFor(
        nome: 'Anna Bianchi',
        sesso: 'F',
        categoria: 1,
      );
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
      expect(
        f,
        contains('clothingColor=${PlayerAvatar.femaleClothingColor.join(',')}'),
      );
      expect(
        m,
        contains('clothingColor=${PlayerAvatar.maleClothingColor.join(',')}'),
      );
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
          .map(
            (u) =>
                RegExp('backgroundColor=([0-9a-f]+)').firstMatch(u)!.group(1),
          )
          .toSet();
      expect(
        backgrounds,
        hasLength(4),
        reason: 'ogni categoria deve avere un colore diverso',
      );
    });

    test('categoria sconosciuta ricade sul colore della 4ª (grigio)', () {
      final unknown = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 99);
      final cat4 = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 4);
      expect(unknown, cat4);
    });

    test('occhi: sempre aperti, mai chiusi/che strizzano/da sole', () {
      final url = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 1);
      expect(url, isNot(contains('sunglasses')));
      expect(url, isNot(contains('sleep')));
      expect(url, isNot(contains('wink')));
      expect(url, isNot(contains('happy')));
    });

    test(
      'occhi: il pool contiene sia "open" sia "glasses" (occhiali normali raggiungibili)',
      () {
        expect(PlayerAvatar.eyes, contains('open'));
        expect(PlayerAvatar.eyes, contains('glasses'));
        final url = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 1);
        expect(url, contains('eyes=${PlayerAvatar.eyes.join(',')}'));
      },
    );

    test(
      'bocca: solo espressioni serene, niente ciuccio/imbronciato/sorpreso',
      () {
        final url = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 1);
        expect(url, isNot(contains('pacifier')));
        expect(url, isNot(contains('frown')));
        expect(url, isNot(contains('surprise')));
        expect(url, contains('mouth=${PlayerAvatar.mouth.join(',')}'));
      },
    );

    test('naso: niente rughe', () {
      final url = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 1);
      expect(url, isNot(contains('wrinkles')));
      expect(url, contains('nose=${PlayerAvatar.nose.join(',')}'));
    });

    test('barba: solo stili normali, niente piramide/tricheco', () {
      final url = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 1);
      expect(url, isNot(contains('pyramid')));
      expect(url, isNot(contains('walrus')));
      expect(url, contains('facialHair=${PlayerAvatar.facialHair.join(',')}'));
    });

    test('capelli: niente stili stravaganti o copricapi (nessun sesso)', () {
      const vietati = [
        'mohawk',
        'sideShave',
        'curlyHighTop',
        'bunUndercut',
        'shortComboverChops',
        'cap',
        'beanie',
        'pigtails',
      ];
      final f = PlayerAvatar.urlFor(nome: 'X', sesso: 'F', categoria: 1);
      final m = PlayerAvatar.urlFor(nome: 'X', sesso: 'M', categoria: 1);
      for (final v in vietati) {
        expect(
          f,
          isNot(contains(v)),
          reason: '$v non deve comparire per le donne',
        );
        expect(
          m,
          isNot(contains(v)),
          reason: '$v non deve comparire per gli uomini',
        );
      }
    });
  });
}
