import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/aperture_personali.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/core/widgets/finestra_builder.dart';

/// APERTURE PER UTENTE nell'app: stessi casi di `functions/test/aperture.test.js`.
void main() {
  final ora = DateTime.utc(2026, 10, 10, 12);
  final dopo = DateTime.utc(2026, 10, 10, 18);
  final prima = DateTime.utc(2026, 10, 10, 9);

  final g01 = FantagiornataModel(
    id: 'g01',
    numero: 1,
    stato: StatoGiornata.chiusa,
    dataInizio: DateTime.utc(2026, 10, 9, 22),
    deadline: DateTime.utc(2026, 10, 10, 10),
    dataFine: DateTime.utc(2026, 10, 11, 21, 59),
  );
  final chiusa = FinestraSchieramento(
    aperta: false,
    motivo: MotivoFinestraSchieramento.attesaCalcolo,
    giornataTarget: g01,
    termine: DateTime.utc(2026, 10, 10, 10),
  );
  final aperta = FinestraSchieramento(
    aperta: true,
    giornataTarget: g01,
    termine: DateTime.utc(2026, 10, 10, 10),
  );

  group('documenti', () {
    test('legge eccezioni, ammissioni e flag ristretti', () {
      final a = AperturePersonali.daDocumenti(
        {
          'mercato': {'fino': Timestamp.fromDate(dopo)},
          'formazione': {'gid': 'g01', 'fino': Timestamp.fromDate(dopo)},
          'ammesso': {'formazione': true},
        },
        {'mercato': true, 'formazione': false},
      );
      expect(a.mercatoFino!.isAtSameMomentAs(dopo), isTrue);
      expect(a.formazioneGid, 'g01');
      expect(a.ammessoFormazione, isTrue);
      expect(a.ammessoMercato, isFalse);
      expect(a.mercatoRistretto, isTrue);
      expect(a.formazioneRistretta, isFalse);
    });

    test('documenti assenti: nessuna apertura', () {
      expect(
        AperturePersonali.daDocumenti(null, null),
        AperturePersonali.assente,
      );
    });
  });

  group('mercato', () {
    test("l'eccezione riapre il mercato chiuso, con la sua scadenza", () {
      final r = AperturePersonali(
        mercatoFino: dopo,
      ).mercatoPerUtente(false, null, ora);
      expect(r.aperto, isTrue);
      expect(r.chiusuraAt, dopo);
    });

    test('eccezione scaduta: resta chiuso', () {
      expect(
        AperturePersonali(
          mercatoFino: prima,
        ).mercatoPerUtente(false, null, ora).aperto,
        isFalse,
      );
    });

    test('ristretto: chiuso ai non ammessi, aperto agli ammessi', () {
      const fuori = AperturePersonali(mercatoRistretto: true);
      const dentro = AperturePersonali(
        mercatoRistretto: true,
        ammessoMercato: true,
      );
      expect(fuori.mercatoPerUtente(true, dopo, ora).aperto, isFalse);
      expect(fuori.mercatoPerUtente(true, dopo, ora).chiusuraAt, isNull);
      expect(dentro.mercatoPerUtente(true, dopo, ora).aperto, isTrue);
    });

    test('MarketService applica le aperture dopo la regola generale', () {
      final info = MarketService.statoMercato(
        {'isMercatoAperto': false},
        StatoBeta.assente,
        ora,
        AperturePersonali(mercatoFino: dopo),
      );
      expect(info.aperto, isTrue);
      expect(info.chiusuraAt, dopo);
      final ristretto = MarketService.statoMercato(
        {'isMercatoAperto': true},
        StatoBeta.assente,
        ora,
        const AperturePersonali(mercatoRistretto: true),
      );
      expect(ristretto.aperto, isFalse);
    });
  });

  group('formazione', () {
    test('la deadline personale riapre la giornata fino alla sua scadenza', () {
      final f = AperturePersonali(
        formazioneGid: 'g01',
        formazioneFino: dopo,
      ).applicaAllaFormazione(chiusa, [g01], ora);
      expect(f.aperta, isTrue);
      expect(f.termine, dopo);
      expect(f.giornataTarget, g01);
    });

    test('niente deadline personale su una giornata calcolata', () {
      final calcolata = FantagiornataModel(
        id: 'g01',
        numero: 1,
        stato: StatoGiornata.calcolata,
      );
      expect(
        AperturePersonali(
          formazioneGid: 'g01',
          formazioneFino: dopo,
        ).applicaAllaFormazione(chiusa, [calcolata], ora).aperta,
        isFalse,
      );
    });

    test('ristretta: chiusa ai non ammessi come una chiusura qualunque', () {
      final f = const AperturePersonali(
        formazioneRistretta: true,
      ).applicaAllaFormazione(aperta, [g01], ora);
      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.chiusaDaAdmin);
      expect(
        const AperturePersonali(
          formazioneRistretta: true,
          ammessoFormazione: true,
        ).applicaAllaFormazione(aperta, [g01], ora).aperta,
        isTrue,
      );
    });

    testWidgets('FinestraBuilder si aggiorna quando arriva un\'eccezione', (
      tester,
    ) async {
      final aperture = StreamController<AperturePersonali>();
      addTearDown(aperture.close);
      FinestraSchieramento? ultima;
      await tester.pumpWidget(
        MaterialApp(
          home: FinestraBuilder(
            giornateStream: Stream.value([g01]),
            statoBetaStream: Stream.value(StatoBeta.assente),
            apertureStream: aperture.stream,
            now: () => ora,
            builder: (_, f) {
              ultima = f;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();
      expect(ultima!.aperta, isFalse, reason: 'deadline superata');

      aperture.add(
        AperturePersonali(formazioneGid: 'g01', formazioneFino: dopo),
      );
      // Un pump consegna l'evento dello stream, il secondo ridisegna.
      await tester.pump();
      await tester.pump();
      expect(ultima!.aperta, isTrue);
      expect(ultima!.termine, dopo);
    });
  });
}
