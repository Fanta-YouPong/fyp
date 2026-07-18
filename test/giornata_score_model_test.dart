import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/giornata_score_model.dart';

void main() {
  group('ScoreDetail.fromMap', () {
    test('legge un documento legacy senza breakdown', () {
      final detail = ScoreDetail.fromMap({
        'playerId': 'player-1',
        'votoFinale': 7.5,
      });

      expect(detail.votoFinale, 7.5);
      expect(detail.breakdown, isNull);
    });

    test('converte un breakdown completo in tipi Equatable', () {
      final detail = ScoreDetail.fromMap({
        'playerId': 'player-1',
        'votoFinale': 8.0,
        'breakdown': {
          'base': 6.5,
          'eventi': [
            {
              'codice': 'vittoria_inattesa',
              'label': 'Vittoria inattesa',
              'valore': 1.25,
              'moltiplicatore': 1.2,
              'icona': 'bolt',
            },
            {
              'codice': 'bonus_capitano',
              'label': 'Bonus capitano',
              'valore': 0.5,
            },
          ],
          'preArrotondamento': 8.25,
          'delta': 1.75,
        },
      });

      expect(
        detail.breakdown,
        VotoBreakdown(
          base: 6.5,
          eventi: [
            VotoEvento(
              codice: 'vittoria_inattesa',
              label: 'Vittoria inattesa',
              valore: 1.25,
              moltiplicatore: 1.2,
              icona: 'bolt',
            ),
            VotoEvento(
              codice: 'bonus_capitano',
              label: 'Bonus capitano',
              valore: 0.5,
            ),
          ],
          preArrotondamento: 8.25,
          delta: 1.75,
        ),
      );
    });

    test('conserva il moltiplicatore opzionale di un evento', () {
      final detail = ScoreDetail.fromMap({
        'playerId': 'player-1',
        'votoFinale': 7.0,
        'breakdown': {
          'base': 6.0,
          'eventi': [
            {
              'codice': 'coefficiente_avversario',
              'label': 'Coefficiente avversario',
              'valore': 1.0,
              'moltiplicatore': 1.5,
            },
          ],
          'preArrotondamento': 7.0,
          'delta': 1.0,
        },
      });

      final evento = detail.breakdown!.eventi.single;
      expect(evento.moltiplicatore, 1.5);
      expect(evento.icona, isNull);
    });

    test('lascia null i campi opzionali assenti di un evento', () {
      final detail = ScoreDetail.fromMap({
        'playerId': 'player-1',
        'votoFinale': 6.5,
        'breakdown': {
          'base': 6.0,
          'eventi': [
            {'codice': 'bonus', 'label': 'Bonus', 'valore': 0.5},
          ],
          'preArrotondamento': 6.5,
          'delta': 0.5,
        },
      });

      final evento = detail.breakdown!.eventi.single;
      expect(evento.moltiplicatore, isNull);
      expect(evento.icona, isNull);
    });

    test('accetta numeri Firestore interi nel breakdown', () {
      final detail = ScoreDetail.fromMap({
        'playerId': 'player-1',
        'votoFinale': 8,
        'breakdown': {
          'base': 6,
          'eventi': [
            {
              'codice': 'bonus',
              'label': 'Bonus',
              'valore': 1,
              'moltiplicatore': 2,
            },
          ],
          'preArrotondamento': 8,
          'delta': 2,
        },
      });

      final breakdown = detail.breakdown!;
      expect(breakdown.base, isA<double>());
      expect(breakdown.base, 6.0);
      expect(breakdown.eventi.single.valore, isA<double>());
      expect(breakdown.eventi.single.valore, 1.0);
      expect(breakdown.eventi.single.moltiplicatore, isA<double>());
      expect(breakdown.eventi.single.moltiplicatore, 2.0);
      expect(breakdown.preArrotondamento, isA<double>());
      expect(breakdown.preArrotondamento, 8.0);
      expect(breakdown.delta, isA<double>());
      expect(breakdown.delta, 2.0);
    });

    test('ignora un breakdown che non e una mappa', () {
      final detail = ScoreDetail.fromMap({
        'playerId': 'player-1',
        'votoFinale': 7.5,
        'breakdown': 'non valido',
      });

      expect(detail.breakdown, isNull);
    });

    test('include il breakdown nell uguaglianza Equatable', () {
      const senzaBreakdown = ScoreDetail(playerId: 'player-1', votoFinale: 7.5);
      final conBreakdown = ScoreDetail(
        playerId: 'player-1',
        votoFinale: 7.5,
        breakdown: VotoBreakdown(
          base: 6.0,
          eventi: const [],
          preArrotondamento: 7.5,
          delta: 1.5,
        ),
      );

      expect(conBreakdown, isNot(senzaBreakdown));
    });
  });

  test('VotoBreakdown rende immutabile una copia degli eventi', () {
    const evento = VotoEvento(codice: 'bonus', label: 'Bonus', valore: 1.0);
    final eventi = <VotoEvento>[evento];
    final breakdown = VotoBreakdown(
      base: 6.0,
      eventi: eventi,
      preArrotondamento: 7.0,
      delta: 1.0,
    );

    eventi.clear();

    expect(breakdown.eventi, [evento]);
    expect(() => breakdown.eventi.add(evento), throwsUnsupportedError);
  });
}
