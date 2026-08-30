import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/home/reminder_selector.dart';

/// Scenario completo, così ogni caso dice solo ciò che cambia.
Promemoria? scegli({
  bool onboardingVisto = true,
  bool rosaCompletata = true,
  int mancantiRosa = 0,
  bool? mercatoAperto = true,
  bool finestraAperta = true,
  bool? formazioneCompleta = true,
}) => scegliPromemoria(
  onboardingVisto: onboardingVisto,
  rosaCompletata: rosaCompletata,
  mancantiRosa: mancantiRosa,
  mercatoAperto: mercatoAperto,
  finestraAperta: finestraAperta,
  formazioneCompleta: formazioneCompleta,
);

void main() {
  group('priorità', () {
    test('rosa incompleta e formazione incompleta: vince la ROSA', () {
      // È la coppia che era rotta: i due avvisi nascevano da condizioni
      // disgiunte, comparivano insieme, e quello sulla formazione mandava
      // l'utente su /team perché una schermata gli dicesse di tornare al
      // Mercato.
      final p = scegli(
        rosaCompletata: false,
        mancantiRosa: 4,
        formazioneCompleta: false,
      );
      expect(p?.tipo, TipoPromemoria.rosaIncompleta);
      expect(p?.mancantiRosa, 4);
    });

    test('rosa completa e formazione incompleta: tocca alla FORMAZIONE', () {
      expect(
        scegli(formazioneCompleta: false)?.tipo,
        TipoPromemoria.formazioneIncompleta,
      );
    });

    test('tutto a posto: nessun promemoria', () {
      expect(scegli(), isNull);
    });

    test('la tabella completa: ogni combinazione ha UN esito atteso', () {
      // `anyOf(isNull, isA<Promemoria>())` sarebbe soddisfatto dal tipo di
      // ritorno e non potrebbe fallire per nessuna implementazione. Qui si
      // scrive l'esito atteso di ogni combinazione, che e' l'unica forma che
      // regge a una modifica sbagliata della priorita'.
      for (final rosa in [true, false]) {
        for (final formazione in [true, false, null]) {
          for (final finestra in [true, false]) {
            final atteso = !rosa
                // La rosa vince su tutto, finestra e formazione comprese.
                ? TipoPromemoria.rosaIncompleta
                : (finestra && formazione == false)
                ? TipoPromemoria.formazioneIncompleta
                : null;

            final p = scegli(
              rosaCompletata: rosa,
              mancantiRosa: rosa ? 0 : 3,
              finestraAperta: finestra,
              formazioneCompleta: formazione,
            );

            expect(
              p?.tipo,
              atteso,
              reason: 'rosa=$rosa finestra=$finestra formazione=$formazione',
            );
          }
        }
      }
    });
  });

  group('rosa', () {
    test('durante l\'onboarding non si chiede nulla', () {
      expect(
        scegli(onboardingVisto: false, rosaCompletata: false, mancantiRosa: 25),
        isNull,
      );
    });

    test('lo stato del mercato viaggia col promemoria, tri-stato compreso', () {
      expect(
        scegli(
          rosaCompletata: false,
          mancantiRosa: 2,
          mercatoAperto: null,
        )?.mercatoAperto,
        isNull,
      );
      expect(
        scegli(
          rosaCompletata: false,
          mancantiRosa: 2,
          mercatoAperto: false,
        )?.mercatoAperto,
        isFalse,
      );
    });

    test('la rosa si chiede anche a finestra chiusa', () {
      // La prima rosa si puo' creare anche a mercato chiuso, e senza rosa non
      // si prendono punti: la finestra di schieramento non c'entra.
      expect(
        scegli(
          rosaCompletata: false,
          mancantiRosa: 25,
          finestraAperta: false,
        )?.tipo,
        TipoPromemoria.rosaIncompleta,
      );
    });
  });

  group('formazione', () {
    test('finestra chiusa: nessun invito a un\'azione impossibile', () {
      expect(scegli(finestraAperta: false, formazioneCompleta: false), isNull);
    });

    test('formazione ancora sconosciuta: nessun lampo di avviso', () {
      expect(scegli(formazioneCompleta: null), isNull);
    });

    test('formazione completa: il promemoria sparisce da sé', () {
      expect(scegli(formazioneCompleta: true), isNull);
    });
  });

  group('uguaglianza', () {
    test('due promemoria con gli stessi dati sono lo stesso promemoria', () {
      expect(
        const Promemoria(TipoPromemoria.rosaIncompleta, mancantiRosa: 3),
        const Promemoria(TipoPromemoria.rosaIncompleta, mancantiRosa: 3),
      );
      expect(
        const Promemoria(TipoPromemoria.rosaIncompleta, mancantiRosa: 3),
        isNot(const Promemoria(TipoPromemoria.rosaIncompleta, mancantiRosa: 4)),
      );
    });
  });
}
