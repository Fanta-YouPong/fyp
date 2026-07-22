import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/services/market_service.dart';

/// Il mercato deve rispettare gli override beta come già fa la formazione.
///
/// Prima leggeva solo `config/market`: un `forcedClosed` dal pannello non
/// tocca `isMercatoAperto`, quindi l'app mostrava "Modifica rosa" e il
/// salvataggio veniva poi rifiutato dal server.

final _ora = DateTime(2026, 7, 22, 22);
final _futuro = DateTime(2026, 7, 25, 19, 15);
final _passato = DateTime(2026, 7, 20, 22, 20);

Map<String, dynamic> _market({bool flag = true, DateTime? chiusura}) => {
  'isMercatoAperto': flag,
  if (chiusura != null) 'chiusuraAt': Timestamp.fromDate(chiusura),
  'riaperturaTesto': 'Mercato beta aperto',
};

StatoBeta _beta(String marketMode, {DateTime? scadenza}) => StatoBeta.fromMap({
  'schemaVersion': 1,
  'marketMode': marketMode,
  'lineupMode': 'automatic',
  'marketEffectiveOpen': marketMode != 'forcedClosed',
  'lineupEffectiveOpen': true,
  'reasonCode': 'AUTOMATIC_STATE',
  if (scadenza != null) 'expiresAt': scadenza.millisecondsSinceEpoch,
});

void main() {
  group('Regola ordinaria (nessun override)', () {
    test('flag acceso e scadenza futura: aperto', () {
      final s = MarketService.statoMercato(
        _market(chiusura: _futuro),
        StatoBeta.assente,
        _ora,
      );
      expect(s.aperto, isTrue);
      expect(s.chiusuraAt, _futuro);
    });

    test('scadenza passata: chiuso anche col flag acceso', () {
      // Doppio enforcement, come il server: il tick potrebbe non aver ancora
      // commutato il flag.
      final s = MarketService.statoMercato(
        _market(chiusura: _passato),
        StatoBeta.assente,
        _ora,
      );
      expect(s.aperto, isFalse);
    });

    test('flag spento: chiuso', () {
      final s = MarketService.statoMercato(
        _market(flag: false, chiusura: _futuro),
        StatoBeta.assente,
        _ora,
      );
      expect(s.aperto, isFalse);
    });

    test('documento assente: chiuso, non aperto per ottimismo', () {
      final s = MarketService.statoMercato(null, StatoBeta.assente, _ora);
      expect(s.aperto, isFalse);
    });
  });

  group('Override beta', () {
    test('forcedClosed chiude un mercato regolarmente aperto', () {
      // È il caso che rompeva la UI: il pulsante "Modifica rosa" restava.
      final s = MarketService.statoMercato(
        _market(chiusura: _futuro),
        _beta('forcedClosed'),
        _ora,
      );
      expect(s.aperto, isFalse);
    });

    test('forcedOpen riapre un mercato scaduto', () {
      final s = MarketService.statoMercato(
        _market(chiusura: _passato),
        _beta('forcedOpen'),
        _ora,
      );
      expect(s.aperto, isTrue);
    });

    test('forcedOpen nasconde la scadenza ordinaria', () {
      // Mostrarla farebbe apparire un conto alla rovescia che non scade nulla.
      final s = MarketService.statoMercato(
        _market(chiusura: _passato),
        _beta('forcedOpen'),
        _ora,
      );
      expect(s.chiusuraAt, isNull);
    });

    test('forcedOpen apre anche col flag spento', () {
      final s = MarketService.statoMercato(
        _market(flag: false),
        _beta('forcedOpen'),
        _ora,
      );
      expect(s.aperto, isTrue);
    });

    test('override scaduto: torna a decidere la regola ordinaria', () {
      final s = MarketService.statoMercato(
        _market(chiusura: _futuro),
        _beta(
          'forcedClosed',
          scadenza: _ora.subtract(const Duration(hours: 1)),
        ),
        _ora,
      );
      expect(s.aperto, isTrue, reason: 'un vincolo finito non vale più');
    });

    test('modalità sconosciuta: si ricade sull\'automatico', () {
      final s = MarketService.statoMercato(
        _market(chiusura: _futuro),
        _beta('modalitaDelFuturo'),
        _ora,
      );
      expect(s.aperto, isTrue);
    });

    test('proiezione assente: comportamento di prima, invariato', () {
      final s = MarketService.statoMercato(
        _market(chiusura: _futuro),
        StatoBeta.assente,
        _ora,
      );
      expect(s.aperto, isTrue);
    });

    test('il testo di riapertura sopravvive a ogni modalità', () {
      for (final m in ['automatic', 'forcedOpen', 'forcedClosed']) {
        expect(
          MarketService.statoMercato(_market(), _beta(m), _ora).riaperturaTesto,
          'Mercato beta aperto',
          reason: m,
        );
      }
    });
  });
}
