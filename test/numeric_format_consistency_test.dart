import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/utils/score_format.dart';
import 'package:fyp/features/leaderboard/bloc/user_detail_bloc.dart';
import 'package:fyp/features/leaderboard/bloc/user_detail_event.dart';
import 'package:fyp/features/leaderboard/services/user_giornata_repository.dart';
import 'package:fyp/features/leaderboard/user_detail_sheet.dart';
import 'package:fyp/features/scores/widgets/pagella_widgets.dart';

/// Un numero deve scriversi allo stesso modo in tutta l'app.
///
/// Il punto non è l'estetica: `1204.5` e `1.204,5` sono lo stesso valore letto
/// in due lingue diverse, e la seconda è quella di chi usa l'app. La regola sta
/// in un posto solo — [formattaPunti] — e questi test tengono attaccate al
/// formatter condiviso le superfici dove il numero È l'informazione.
///
/// Fuori portata di proposito: la pastiglia dei voti, che mostra SEMPRE un
/// decimale (`13,0`) perché la sua etichetta è larga quattro caratteri per
/// regolamento, e i formattatori a due decimali del breakdown bonus/malus, che
/// hanno un contratto di precisione diverso.
FantagiornataModel _giornata(String id, int n) => FantagiornataModel(
  id: id,
  numero: n,
  stato: StatoGiornata.calcolata,
  dataInizio: DateTime(2026, 7, n),
);

class _RepoDiProva implements UserGiornataRepository {
  _RepoDiProva(this.totale);

  final double totale;

  @override
  Future<List<FantagiornataModel>> giornateCalcolate() async => [
    _giornata('g1', 1),
  ];

  @override
  Future<UserGiornataDetail> load(String uid, String gid) async =>
      UserGiornataDetail(gid: gid, totale: totale, ufficio: false);
}

UserModel _utente({required double punteggioTotale}) => UserModel(
  id: 'u1',
  email: 'u1@esempio.invalid',
  username: 'Marco',
  teamName: 'I Racchettoni',
  punteggioTotale: punteggioTotale,
);

Future<void> _apriDettaglio(
  WidgetTester tester, {
  required double totaleStagione,
  required double totaleGiornata,
}) async {
  final bloc = UserDetailBloc(_RepoDiProva(totaleGiornata), 'u1')
    ..add(LoadUserDetail('u1'));
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: BlocProvider<UserDetailBloc>.value(
        value: bloc,
        child: Scaffold(
          body: UserDetailSheet(user: _utente(punteggioTotale: totaleStagione)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  addTearDown(bloc.close);
}

void main() {
  group('dettaglio di un altro utente', () {
    testWidgets('il totale di stagione è scritto all\'italiana', (
      tester,
    ) async {
      // Lo STESSO campo (`UserModel.punteggioTotale`) passa da `formattaPunti`
      // in home e nel profilo, e qui usciva `1204.5`: due scritture dello
      // stesso numero nella stessa app.
      await _apriDettaglio(
        tester,
        totaleStagione: 1204.5,
        totaleGiornata: 71.5,
      );

      expect(find.text('1.204,5'), findsOneWidget);
      expect(find.text('1204.5'), findsNothing);
      expect(find.text('PT stagione'), findsOneWidget);
    });

    testWidgets('un totale intero non si porta dietro uno zero finto', (
      tester,
    ) async {
      // `toStringAsFixed(1)` scriveva `90.0` anche quando il punteggio era
      // esatto: un decimale che nei dati non c'è.
      await _apriDettaglio(tester, totaleStagione: 90, totaleGiornata: 12);

      expect(find.text('90'), findsOneWidget);
      expect(find.text('90.0'), findsNothing);
      expect(find.text('90,0'), findsNothing);
    });

    testWidgets('anche il totale della giornata è all\'italiana', (
      tester,
    ) async {
      await _apriDettaglio(tester, totaleStagione: 90, totaleGiornata: 1071.5);

      expect(find.text('1.071,5'), findsOneWidget);
      expect(find.text('1071.5'), findsNothing);
    });
  });

  group('punteggio d\'ufficio', () {
    testWidgets('il mezzo punto non si arrotonda via', (tester) async {
      // `toStringAsFixed(0)` mostrava 45 a chi aveva ricevuto 44,5. Il mezzo
      // punto esiste nel regolamento, e nasconderlo è raccontare un punteggio
      // che non è stato assegnato.
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: UfficioView(punteggio: 44.5)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('44,5 punti d\'ufficio'), findsOneWidget);
      expect(find.text('45 punti d\'ufficio'), findsNothing);
    });

    testWidgets('un punteggio intero resta senza decimali', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: UfficioView(punteggio: 44)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('44 punti d\'ufficio'), findsOneWidget);
    });
  });

  group('il formatter condiviso resta la regola', () {
    test('gli esempi del design escono come previsto', () {
      expect(formattaPunti(10.5), '10,5');
      expect(formattaPunti(1204.5), '1.204,5');
      expect(formattaPunti(13), '13');
      expect(formattaPunti(-9.5), '-9,5');
    });
  });
}
