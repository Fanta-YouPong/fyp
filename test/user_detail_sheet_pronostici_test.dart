import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/widgets/player_avatar_circle.dart';
import 'package:fyp/features/leaderboard/bloc/user_detail_bloc.dart';
import 'package:fyp/features/leaderboard/bloc/user_detail_event.dart';
import 'package:fyp/features/leaderboard/services/user_giornata_repository.dart';
import 'package:fyp/features/leaderboard/user_detail_sheet.dart';
import 'package:fyp/features/scores/widgets/pagella_widgets.dart';

/// Dettaglio in Classifica di un altro utente, giornata a pronostici (#105).
///
/// Il repository marca le giornate torneo e ci con `aPronostici`: non c'è
/// una formazione da mostrare, e la sua assenza non è un voto d'ufficio.
/// La scheda deve mostrare il totale della giornata, non la vista d'ufficio
/// né una sezione «Titolari» vuota.
class _RepoDiProva implements UserGiornataRepository {
  _RepoDiProva(this.dettaglio);

  final UserGiornataDetail dettaglio;

  @override
  Future<List<FantagiornataModel>> giornateCalcolate() async => const [
    FantagiornataModel(
      id: 'g06',
      numero: 6,
      tipo: TipoGiornata.torneo,
      stato: StatoGiornata.calcolata,
    ),
  ];

  @override
  Future<UserGiornataDetail> load(String uid, String gid) async => dettaglio;
}

Future<void> _apri(
  WidgetTester tester,
  UserGiornataDetail dettaglio, {
  String? foto,
}) async {
  final bloc = UserDetailBloc(_RepoDiProva(dettaglio), 'u2')
    ..add(LoadUserDetail('u2'));
  addTearDown(bloc.close);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: BlocProvider<UserDetailBloc>.value(
        value: bloc,
        child: Scaffold(
          body: UserDetailSheet(
            user: UserModel(
              id: 'u2',
              email: 'u2@esempio.invalid',
              username: 'Lucia',
              teamName: 'Le Rovesciate',
              profileImageUrl: foto,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('giornata a pronostici: totale e nota, niente ufficio', (
    tester,
  ) async {
    await _apri(
      tester,
      const UserGiornataDetail(
        gid: 'g06',
        totale: 72,
        ufficio: false,
        aPronostici: true,
      ),
    );

    expect(find.text('72'), findsOneWidget);
    expect(find.textContaining('Giornata a pronostici'), findsOneWidget);
    expect(find.byType(UfficioView), findsNothing);
    expect(find.textContaining('d\'ufficio'), findsNothing);
    expect(find.text('Titolari'), findsNothing);
  });

  testWidgets('giornata a pronostici d\'ufficio: decide il flag', (
    tester,
  ) async {
    await _apri(
      tester,
      const UserGiornataDetail(
        gid: 'g06',
        totale: 44,
        ufficio: true,
        aPronostici: true,
      ),
    );

    expect(find.byType(UfficioView), findsOneWidget);
    expect(find.textContaining('Giornata a pronostici'), findsNothing);
  });

  // La testata mostrava sempre un'icona fissa: la foto della squadra, che
  // pure arriva dalla riga di classifica, non compariva mai.
  testWidgets('la testata mostra la foto della squadra', (tester) async {
    const url = 'https://esempio.invalid/foto.png';
    await _apri(
      tester,
      const UserGiornataDetail(gid: 'g06', totale: 72, ufficio: false),
      foto: url,
    );
    final avatar = tester.widget<PlayerAvatarCircle>(
      find.byType(PlayerAvatarCircle).first,
    );
    expect(avatar.avatarUrl, url);
    expect(find.byIcon(Icons.account_circle_rounded), findsNothing);
  });

  testWidgets('senza foto: le iniziali della squadra', (tester) async {
    await _apri(
      tester,
      const UserGiornataDetail(gid: 'g06', totale: 72, ufficio: false),
    );
    final avatar = tester.widget<PlayerAvatarCircle>(
      find.byType(PlayerAvatarCircle).first,
    );
    expect(avatar.avatarUrl, isEmpty);
    expect(find.text('LR'), findsOneWidget);
  });
}
