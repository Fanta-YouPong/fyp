import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/theme/app_colors.dart';
import 'package:fyp/core/theme/fascia_colors.dart';
import 'package:fyp/core/widgets/category_badge.dart';
import 'package:fyp/core/widgets/fascia_badge.dart';
import 'package:fyp/core/widgets/player_row_card.dart';
import 'package:fyp/features/team/widgets/lineup_card.dart';

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

Color _fondo(WidgetTester tester) {
  final box = tester.widget<Container>(
    find.descendant(
      of: find.byType(FasciaBadge),
      matching: find.byType(Container),
    ),
  );
  return (box.decoration! as BoxDecoration).color!;
}

PlayerModel _atleta({String? fascia, int categoria = 2}) => PlayerModel(
  id: 'a',
  nome: 'Mario Rossi',
  categoria: categoria,
  rank: 50,
  prezzo: 20,
  punteggioMedio: 0,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
  fascia: fascia,
);

void main() {
  test('la fascia detta a parole', () {
    expect(fasciaPerEsteso('2.3'), 'terza fascia della 2ª categoria');
    expect(fasciaPerEsteso('4.1'), 'prima fascia della 4ª categoria');
    expect(fasciaPerEsteso('?'), '?');
  });

  group('colore', () {
    test('la fascia prende la tinta della sua categoria', () {
      for (final (fascia, cat) in [
        ('1.1', 1),
        ('2.3', 2),
        ('3.4', 3),
        ('4.1', 4),
      ]) {
        expect(fasciaColor(fascia), AppColors.categoria(cat), reason: fascia);
      }
    });

    test('un\'etichetta malformata non esplode: ripiega sulla 4ª', () {
      expect(fasciaColor('?'), AppColors.categoria(4));
    });
  });

  group('FasciaBadge', () {
    testWidgets('nella riga dice «Fascia 2.3», pieno nella tinta', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const FasciaBadge(fascia: '2.3')));
      expect(find.text('Fascia 2.3'), findsOneWidget);
      expect(_fondo(tester), AppColors.categoria(2));
    });

    testWidgets('compatta e grande scrivono solo l\'etichetta', (tester) async {
      for (final size in [FasciaBadgeSize.compatta, FasciaBadgeSize.grande]) {
        await tester.pumpWidget(_app(FasciaBadge(fascia: '3.1', size: size)));
        expect(find.text('3.1'), findsOneWidget, reason: '$size');
        expect(find.text('Fascia 3.1'), findsNothing, reason: '$size');
      }
    });
  });

  group('riga atleta', () {
    testWidgets('con la fascia mostra la pastiglia accanto ai metadati', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 360,
            child: PlayerRowCard(
              name: 'Mario Rossi',
              meta: '2ª · M · 20 CR',
              categoria: 2,
              fascia: '2.3',
            ),
          ),
        ),
      );
      expect(find.text('Fascia 2.3'), findsOneWidget);
      expect(find.text('2ª · M · 20 CR'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('anche quando la riga è bloccata, accanto al motivo', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 320,
            child: PlayerRowCard(
              name: 'Mario Rossi',
              reason: 'Ti mancano 12 CR per prenderlo',
              categoria: 2,
              fascia: '2.3',
              state: PlayerRowState.bloccato,
            ),
          ),
        ),
      );
      expect(find.text('Fascia 2.3'), findsOneWidget);
      expect(find.text('Ti mancano 12 CR per prenderlo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('griglia della formazione', () {
    testWidgets('la card mostra la fascia compatta al posto della categoria', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 110,
            child: LineupCard(player: _atleta(fascia: '2.3')),
          ),
        ),
      );
      expect(find.text('2.3'), findsOneWidget);
      expect(find.byType(CategoryBadge), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('senza fascia resta la sigla di categoria', (tester) async {
      await tester.pumpWidget(
        _app(SizedBox(width: 110, child: LineupCard(player: _atleta()))),
      );
      expect(find.byType(FasciaBadge), findsNothing);
      expect(find.byType(CategoryBadge), findsOneWidget);
    });
  });
}
