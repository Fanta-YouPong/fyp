import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/team/bloc/lineup_bloc.dart';
import 'package:fyp/features/team/bloc/lineup_event.dart';
import 'package:fyp/features/team/bloc/lineup_state.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';
import 'package:fyp/features/team/models/rimossi_dalla_rosa.dart';

import 'lineup_bloc_test.dart' show FakeLineupService;

/// Panchina per blocco (opzione B, 14/10/2026): un titolare S.V. lo sostituisce
/// solo il primo panchinaro DELLO STESSO BLOCCO, quindi la schermata mostra due
/// catene. Il dato salvato resta UNA lista ordinata: qui si verifica che
/// dividerla e ricomporla non cambi nulla che conti per il subentro.
PlayerModel _p(String id, int cat) => PlayerModel(
  id: id,
  nome: 'P$id',
  categoria: cat,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6.0,
  sesso: 'M',
  dataNascita: DateTime(2000, 1, 1),
  avatarUrl: '',
);

List<String> _ids(List<PlayerModel> ps) => [for (final p in ps) p.id];

void main() {
  final a1 = _p('a1', 1);
  final b1 = _p('b1', 2);
  final b2 = _p('b2', 2);
  final c1 = _p('c1', 3);
  final c2 = _p('c2', 3);
  final d1 = _p('d1', 4);

  group('BloccoFormazione', () {
    test('1ª e 2ª sono il blocco alto, 3ª e 4ª il basso', () {
      expect(BloccoFormazione.di(1), BloccoFormazione.alto);
      expect(BloccoFormazione.di(2), BloccoFormazione.alto);
      expect(BloccoFormazione.di(3), BloccoFormazione.basso);
      expect(BloccoFormazione.di(4), BloccoFormazione.basso);
      expect(BloccoFormazione.alto.quotaTitolari, 5);
      expect(BloccoFormazione.basso.quotaTitolari, 6);
    });
  });

  group('dividiPanchina / ricomponiPanchina', () {
    final panchina = [c1, b1, c2, b2, d1];

    test('divide conservando l\'ordine relativo di ciascun blocco', () {
      final (alta, bassa) = LineupDraft.dividiPanchina(panchina);
      expect(_ids(alta), ['b1', 'b2']);
      expect(_ids(bassa), ['c1', 'c2', 'd1']);
    });

    test('dividere e ricomporre restituisce la stessa lista', () {
      final (alta, bassa) = LineupDraft.dividiPanchina(panchina);
      expect(
        _ids(LineupDraft.ricomponiPanchina(alta, bassa, modello: panchina)),
        _ids(panchina),
      );
    });

    test('conserva l\'intreccio del modello e ci mette il nuovo ordine', () {
      final r = LineupDraft.ricomponiPanchina(
        [b2, b1],
        [d1, c1, c2],
        modello: panchina,
      );
      expect(_ids(r), ['d1', 'b2', 'c1', 'b1', 'c2']);
    });

    test('senza modello: prima gli alti, poi i bassi', () {
      expect(_ids(LineupDraft.ricomponiPanchina([b1], [c1, c2])), [
        'b1',
        'c1',
        'c2',
      ]);
    });

    test('chi avanza rispetto al modello va in coda', () {
      final r = LineupDraft.ricomponiPanchina(
        [b1, a1],
        [c1],
        modello: [c1, b1],
      );
      expect(_ids(r), ['c1', 'b1', 'a1']);
    });
  });

  group('LineupDraft per blocco', () {
    final d = LineupDraft(
      roster: [a1, b1, b2, c1, c2, d1],
      titolari: [a1, c1],
      panchina: [c2, b1, d1, b2],
    );

    test('titolariDi e panchinaDi filtrano per blocco in ordine', () {
      expect(_ids(d.titolariDi(BloccoFormazione.alto)), ['a1']);
      expect(_ids(d.titolariDi(BloccoFormazione.basso)), ['c1']);
      expect(_ids(d.panchinaDi(BloccoFormazione.alto)), ['b1', 'b2']);
      expect(_ids(d.panchinaDi(BloccoFormazione.basso)), ['c2', 'd1']);
    });

    test('riordinare un blocco non tocca l\'altro né i suoi posti', () {
      final r = d.riordinaPanchinaNelBlocco(BloccoFormazione.basso, 1, 0);
      expect(_ids(r.panchina), ['d1', 'b1', 'c2', 'b2']);
      expect(_ids(r.panchinaDi(BloccoFormazione.alto)), ['b1', 'b2']);
    });

    test('indici fuori dalla catena: nessun cambiamento', () {
      expect(d.riordinaPanchinaNelBlocco(BloccoFormazione.alto, 0, 5), d);
    });

    test('bloccoSenzaCambi: null se la panchina è vuota o mista', () {
      expect(d.bloccoSenzaCambi, isNull);
      expect(const LineupDraft().bloccoSenzaCambi, isNull);
    });

    test('bloccoSenzaCambi: il blocco scoperto quando i cambi sono tutti '
        'dell\'altro', () {
      expect(
        LineupDraft(panchina: [c1, c2, d1]).bloccoSenzaCambi,
        BloccoFormazione.alto,
      );
      expect(
        LineupDraft(panchina: [b1]).bloccoSenzaCambi,
        BloccoFormazione.basso,
      );
    });
  });

  group('LineupBloc per blocco', () {
    Future<LineupBloc> carica(List<String> panchina) async {
      final bloc = LineupBloc(
        FakeLineupService(
          [a1, b1, b2, c1, c2, d1],
          corrente: FormazioneCorrente(titolari: const [], panchina: panchina),
        ),
      );
      bloc.add(const LoadLineup('u1'));
      await bloc.stream.firstWhere((s) => s is LineupActive);
      return bloc;
    }

    List<String> panchinaDi(LineupBloc bloc) =>
        _ids((bloc.state as LineupActive).draft.panchina);

    test('ReorderPanchinaNelBlocco muove solo dentro il blocco', () async {
      final bloc = await carica(['c1', 'b1', 'c2', 'b2']);
      bloc.add(const ReorderPanchinaNelBlocco(BloccoFormazione.alto, 1, 0));
      await bloc.stream.first;
      expect(panchinaDi(bloc), ['c1', 'b2', 'c2', 'b1']);
      await bloc.close();
    });

    test(
      'ScambiaPanchinaro: l\'entrante eredita il posto dell\'uscente',
      () async {
        final bloc = await carica(['c1', 'b1', 'c2']);
        bloc.add(ScambiaPanchinaro(uscente: b1, entrante: b2));
        await bloc.stream.first;
        expect(panchinaDi(bloc), ['c1', 'b2', 'c2']);
        await bloc.close();
      },
    );
  });

  // Il formato salvato è UNA lista: il riordino per blocco deve arrivare alla
  // callable con l'intreccio di prima, cambiando solo l'ordine nel blocco.
  test('SaveLineup dopo riordino e scambio nel blocco: la panchina inviata '
      'conserva l\'intreccio globale', () async {
    final rosa = [
      for (var i = 0; i < 3; i++) _p('a$i', 1),
      for (var i = 0; i < 7; i++) _p('b$i', 2),
      for (var i = 0; i < 10; i++) _p('c$i', 3),
      for (var i = 0; i < 5; i++) _p('d$i', 4),
    ];
    final service = _RegistraSalvataggio(
      rosa,
      corrente: FormazioneCorrente(
        titolari: const [
          'a0', 'a1', 'a2', 'b0', 'b1', //
          'c0', 'c1', 'c2', 'c3', 'd0', 'd1',
        ],
        panchina: const ['c4', 'b2', 'c5', 'b3', 'd2'],
      ),
    );
    final bloc = LineupBloc(service);
    bloc.add(const LoadLineup('u1'));
    await bloc.stream.firstWhere((s) => s is LineupActive);

    // Basso: d2 da 3º a 1º. Alto: b4 (fuori) prende il posto di b3.
    bloc.add(const ReorderPanchinaNelBlocco(BloccoFormazione.basso, 2, 0));
    await bloc.stream.first;
    bloc.add(
      ScambiaPanchinaro(
        uscente: rosa.firstWhere((p) => p.id == 'b3'),
        entrante: rosa.firstWhere((p) => p.id == 'b4'),
      ),
    );
    await bloc.stream.first;

    final salvato = bloc.stream.firstWhere(
      (s) => s is LineupActive && s.saveStatus == LineupSaveStatus.success,
    );
    bloc.add(const SaveLineup('u1'));
    await salvato;

    // Posti bassi (1º, 3º, 5º) → d2, c4, c5; posti alti (2º, 4º) → b2, b4.
    expect(service.panchinaInviata, ['d2', 'b2', 'c4', 'b4', 'c5']);
    await bloc.close();
  });
}

class _RegistraSalvataggio extends FakeLineupService {
  _RegistraSalvataggio(super.roster, {super.corrente});

  List<String>? panchinaInviata;

  @override
  Future<({List<String> titolari, List<String> panchina})> saveLineup(
    String uid,
    List<String> titolariIds,
    List<String> panchinaIds,
  ) {
    panchinaInviata = panchinaIds;
    return super.saveLineup(uid, titolariIds, panchinaIds);
  }
}
