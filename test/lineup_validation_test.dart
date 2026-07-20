import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/constants/fyp_rules.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';
import 'package:fyp/features/team/models/lineup_validation.dart';

/// Difetto all'origine di questi test: il selettore, in modalità panchina,
/// apriva "Titolari e panchina sono al completo" guardando SOLO
/// `isPanchinaCompleta`. Con i titolari incompleti l'utente veniva invitato a
/// salvare e il bloc rifiutava subito dopo.
///
/// Qui si fissa il contratto della fonte di verità unica: una formazione con
/// la panchina piena e i titolari a metà NON è valida, e sa dire cosa manca.
PlayerModel _p(String id, int categoria, {String sesso = 'M'}) => PlayerModel(
  id: id,
  nome: 'Giocatore $id',
  categoria: categoria,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 0,
  sesso: sesso,
  dataNascita: DateTime(2000, 1, 1),
  avatarUrl: '',
);

/// [cat12] giocatori di 1ª/2ª e [cat34] di 3ª/4ª, con id distinti.
List<PlayerModel> _squadra({
  required int cat12,
  required int cat34,
  String prefisso = 'p',
}) => [
  for (var i = 0; i < cat12; i++) _p('$prefisso-12-$i', i.isEven ? 1 : 2),
  for (var i = 0; i < cat34; i++) _p('$prefisso-34-$i', i.isEven ? 3 : 4),
];

/// Rosa completa da cui pescare: senza roster il controllo "fuori rosa" non
/// scatta, e i test finirebbero per validare un caso irreale.
LineupDraft _draft({
  required List<PlayerModel> titolari,
  required List<PlayerModel> panchina,
  List<PlayerModel>? rosterExtra,
}) {
  final roster = <PlayerModel>[...titolari, ...panchina, ...?rosterExtra];
  return LineupDraft(roster: roster, titolari: titolari, panchina: panchina);
}

List<PlayerModel> _panchinaPiena() =>
    _squadra(cat12: 2, cat34: 3, prefisso: 'panca');

void main() {
  group('LineupValidation', () {
    test(
      'scenario 1: titolari incompleti e panchina completa NON è valida',
      () {
        // Il caso che produceva l'invito a salvare.
        final draft = _draft(
          titolari: _squadra(cat12: 2, cat34: 2),
          panchina: _panchinaPiena(),
        );

        expect(draft.isPanchinaCompleta, isTrue);
        expect(draft.isTitolariCompleti, isFalse);
        expect(draft.isLineupValid, isFalse);
        expect(
          draft.validazione.problemi,
          contains(LineupProblema.titolariIncompleti),
        );
        // La panchina è a posto: non deve comparire tra i problemi.
        expect(
          draft.validazione.problemi,
          isNot(contains(LineupProblema.panchinaIncompleta)),
        );
        // L'utente va mandato ai titolari, non lasciato dov'è.
        expect(draft.validazione.sezioneDaCompletare, LineupSezione.titolari);
        expect(
          draft.validazione.riepilogo(draft.conteggi),
          'Mancano 7 titolari su ${FypRules.totalTitolari}.',
        );
      },
    );

    test(
      'scenario 2: titolari completi e panchina incompleta NON è valida',
      () {
        final draft = _draft(
          titolari: _squadra(
            cat12: FypRules.titolariCat12,
            cat34: FypRules.titolariCat34,
          ),
          panchina: _squadra(cat12: 1, cat34: 1, prefisso: 'panca'),
        );

        expect(draft.isTitolariCompleti, isTrue);
        expect(draft.isLineupValid, isFalse);
        expect(
          draft.validazione.problemi,
          contains(LineupProblema.panchinaIncompleta),
        );
        expect(draft.validazione.sezioneDaCompletare, LineupSezione.panchina);
        expect(
          draft.validazione.riepilogo(draft.conteggi),
          'Mancano 3 in panchina su ${FypRules.maxPanchina}.',
        );
      },
    );

    test('scenario 3: formazione completa e conforme è valida', () {
      final draft = _draft(
        titolari: _squadra(
          cat12: FypRules.titolariCat12,
          cat34: FypRules.titolariCat34,
        ),
        panchina: _panchinaPiena(),
      );

      expect(draft.isLineupValid, isTrue);
      expect(draft.validazione.problemi, isEmpty);
      expect(draft.validazione.sezioneDaCompletare, isNull);
      expect(draft.validazione.riepilogo(draft.conteggi), isNull);
    });

    test('scenario 4: 11 titolari ma ripartizione di categoria sbagliata', () {
      // Numero giusto, composizione sbagliata: 6 di 1ª/2ª e 5 di 3ª/4ª.
      final draft = _draft(
        titolari: _squadra(cat12: 6, cat34: 5),
        panchina: _panchinaPiena(),
      );

      expect(draft.isTitolariCompleti, isTrue);
      expect(draft.isLineupValid, isFalse);
      expect(
        draft.validazione.problemi,
        containsAll(<LineupProblema>[
          LineupProblema.cat12NonRispettata,
          LineupProblema.cat34NonRispettata,
        ]),
      );
      expect(draft.validazione.sezioneDaCompletare, LineupSezione.titolari);
    });

    test(
      'scenario 5: una formazione valida che perde un titolare torna invalida',
      () {
        final valida = _draft(
          titolari: _squadra(
            cat12: FypRules.titolariCat12,
            cat34: FypRules.titolariCat34,
          ),
          panchina: _panchinaPiena(),
        );
        expect(valida.isLineupValid, isTrue);

        final rimasti = List.of(valida.titolari)..removeLast();
        final dopo = valida.copyWith(titolari: rimasti);

        expect(dopo.isLineupValid, isFalse);
        expect(
          dopo.validazione.problemi,
          contains(LineupProblema.titolariIncompleti),
        );
        expect(dopo.validazione.sezioneDaCompletare, LineupSezione.titolari);
      },
    );

    test('un giocatore schierato due volte invalida la formazione', () {
      final titolari = _squadra(
        cat12: FypRules.titolariCat12,
        cat34: FypRules.titolariCat34,
      );
      // Lo stesso giocatore compare anche in panchina: non accade dall'uso
      // normale, ma può arrivare da un salvataggio ricostruito male.
      final panchina = [
        titolari.first,
        ..._squadra(cat12: 2, cat34: 2, prefisso: 'panca'),
      ];

      final draft = LineupDraft(
        roster: [...titolari, ...panchina],
        titolari: titolari,
        panchina: panchina,
      );

      expect(draft.isLineupValid, isFalse);
      expect(draft.validazione.problemi, contains(LineupProblema.duplicati));
    });

    test('un giocatore non più in rosa invalida la formazione', () {
      final titolari = _squadra(
        cat12: FypRules.titolariCat12,
        cat34: FypRules.titolariCat34,
      );
      final panchina = _panchinaPiena();
      // Roster senza il primo titolare: ceduto dopo il salvataggio.
      final roster = [...titolari.skip(1), ...panchina];

      final draft = LineupDraft(
        roster: roster,
        titolari: titolari,
        panchina: panchina,
      );

      expect(draft.isLineupValid, isFalse);
      expect(draft.validazione.problemi, contains(LineupProblema.fuoriRosa));
    });

    test(
      'i vincoli di categoria non fanno rumore mentre i titolari sono a metà',
      () {
        // Con 4 titolari le categorie sono ovviamente non rispettate: dirlo
        // aggiungerebbe due messaggi a un passo che l'utente sta già facendo.
        final draft = _draft(
          titolari: _squadra(cat12: 2, cat34: 2),
          panchina: _panchinaPiena(),
        );

        expect(
          draft.validazione.problemi,
          isNot(contains(LineupProblema.cat12NonRispettata)),
        );
        expect(
          draft.validazione.problemi,
          isNot(contains(LineupProblema.cat34NonRispettata)),
        );
      },
    );
  });
}
