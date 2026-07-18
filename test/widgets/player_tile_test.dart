import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/widgets/player_tile.dart';

import 'test_helpers.dart';

void main() {
  group('PlayerTile', () {
    testWidgets('mostra nome, categoria e sesso', (tester) async {
      await tester.pumpWidget(testApp(PlayerTile(player: testPlayer())));
      expect(find.text('Mario Rossi'), findsOneWidget);
      expect(find.textContaining('1ª cat.'), findsOneWidget);
      expect(find.textContaining('M'), findsWidgets);
    });

    testWidgets('showPrice aggiunge il prezzo nei metadati', (tester) async {
      await tester.pumpWidget(
        testApp(PlayerTile(player: testPlayer(prezzo: 42), showPrice: true)),
      );
      expect(find.textContaining('42 CR'), findsOneWidget);
    });

    testWidgets('showAverage: media 0 ⇒ badge SV (convenzione ufficiale)', (
      tester,
    ) async {
      await tester.pumpWidget(
        testApp(
          PlayerTile(player: testPlayer(punteggioMedio: 0), showAverage: true),
        ),
      );
      expect(find.text('SV'), findsOneWidget);
    });

    testWidgets('showAverage: media reale mostrata', (tester) async {
      await tester.pumpWidget(
        testApp(
          PlayerTile(
            player: testPlayer(punteggioMedio: 7.5),
            showAverage: true,
          ),
        ),
      );
      expect(find.text('7.5'), findsOneWidget);
    });

    testWidgets('onTap scatta al tocco della riga', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        testApp(PlayerTile(player: testPlayer(), onTap: () => tapped = true)),
      );
      await tester.tap(find.text('Mario Rossi'));
      expect(tapped, isTrue);
    });

    testWidgets('disabledReason: motivo visibile e tap inerte', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        testApp(
          PlayerTile(
            player: testPlayer(),
            disabledReason: 'Slot 1ª/2ª al completo',
            onTap: () => tapped = true,
          ),
        ),
      );
      expect(find.text('Slot 1ª/2ª al completo'), findsOneWidget);
      await tester.tap(find.text('Mario Rossi'), warnIfMissed: false);
      expect(tapped, isFalse);
    });

    testWidgets('orderIndex mostrato per la panchina', (tester) async {
      await tester.pumpWidget(
        testApp(PlayerTile(player: testPlayer(), orderIndex: 3)),
      );
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('nessun overflow con text scaling 1.3', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: Scaffold(
              body: PlayerTile(
                player: testPlayer(nome: 'Nome Cognome Molto Lungo Davvero'),
                showPrice: true,
                showAverage: true,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
