// I LINK AI DOCUMENTI LEGALI E IL RICHIAMO AL CONSENSO (#54).
//
// Due problemi distinti, che l'issue teneva insieme per un buon motivo.
//
// PRIMO: nell'app privacy, termini e regolamento si leggono come testi
// presi da `config/documenti` su Firestore, senza alcun rimando agli
// indirizzi pubblici. Le versioni pubblicate e versionate vivono sul sito, e
// due fonti per lo stesso documento divergono sempre. La difesa che costa
// meno non e' scegliere una fonte: e' rendere visibile QUALE versione si sta
// leggendo e dove sta l'originale.
//
// SECONDO: nel percorso di attivazione non c'era nessun richiamo ai
// documenti accettati. Chi entra nell'app ha accettato Termini e Privacy sul
// sito al momento dell'iscrizione — il verbale versionato e' la' — ma
// nell'app non lo leggeva da nessuna parte.
//
// PERCHE' NESSUNA CASELLA DA SPUNTARE. Una casella affermerebbe che il
// consenso si raccoglie qui, e sarebbe falso: vive nel verbale del sito, con
// la sua versione e la sua data. Una seconda accettazione senza versione,
// raccolta altrove, non aggiunge tutela — aggiunge un secondo posto in cui
// cercare quando qualcuno chiede «cosa ha accettato questo utente, e quando».

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/constants/legal_urls.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/widgets/legal_links.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildAppTheme(),
  home: Scaffold(body: child),
);

void main() {
  group('gli indirizzi pubblici', () {
    test('stanno tutti sullo stesso dominio deciso il 2026-09-07', () {
      // Se uno di questi puntasse altrove, la differenza la scoprirebbe un
      // revisore degli store confrontandoli con la scheda, non noi.
      for (final url in [
        kUrlPrivacy,
        kUrlTermini,
        kUrlRegolamento,
        kUrlEliminaAccount,
      ]) {
        expect(url, startsWith('https://fantayoupong.it/'));
      }
    });

    test('sono https, non http', () {
      // Un documento legale servito in chiaro e' un documento legale che
      // qualcuno puo' riscrivere per strada.
      expect(kSitoPubblico, startsWith('https://'));
    });

    test('l\'indirizzo di cancellazione e quello che gli store pretendono', () {
      // Play lo vuole come URL dedicato nella scheda Data Safety: se cambia
      // qui e non la', la scheda punta a un indirizzo diverso.
      expect(kUrlEliminaAccount, 'https://fantayoupong.it/elimina-account/app');
    });

    test('ogni pagina aperta dall\'app e\' la versione /app del sito', () {
      // Le pagine /app non hanno il menu del sito ne' riferimenti al
      // contributo: dall'app non si arriva a un invito all'acquisto esterno
      // (regola del titolare del 2026-09-07, linee guida App Store).
      for (final url in [
        kUrlPrivacy,
        kUrlTermini,
        kUrlRegolamento,
        kUrlEliminaAccount,
      ]) {
        expect(url, endsWith('/app'), reason: url);
      }
    });
  });

  group('il richiamo al consenso', () {
    testWidgets('dice cosa e stato accettato, e dove', (t) async {
      await t.pumpWidget(_app(const RichiamoConsenso()));

      // Il testo si legge come una frase sola, quindi si cercano i pezzi.
      expect(find.textContaining('Continuando confermi'), findsOneWidget);
      expect(find.textContaining('Termini di servizio'), findsOneWidget);
      expect(find.textContaining('Informativa privacy'), findsOneWidget);
      expect(find.textContaining('accettato sul sito'), findsOneWidget);
    });

    testWidgets('NON chiede una spunta', (t) async {
      // Il controtest della decisione: se domani qualcuno aggiungesse una
      // casella, starebbe raccogliendo un secondo consenso senza versione.
      await t.pumpWidget(_app(const RichiamoConsenso()));
      expect(find.byType(Checkbox), findsNothing);
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('toccare «Termini» apre i termini, non la privacy', (t) async {
      final aperti = <String>[];
      await t.pumpWidget(
        _app(
          RichiamoConsenso(
            apri: (url) async {
              aperti.add(url);
              return true;
            },
          ),
        ),
      );

      await t.tapOnText(find.textRange.ofSubstring('Termini di servizio'));
      await t.pumpAndSettle();

      expect(aperti, [kUrlTermini]);
    });

    testWidgets('toccare «privacy» apre la privacy', (t) async {
      final aperti = <String>[];
      await t.pumpWidget(
        _app(
          RichiamoConsenso(
            apri: (url) async {
              aperti.add(url);
              return true;
            },
          ),
        ),
      );

      await t.tapOnText(find.textRange.ofSubstring('Informativa privacy'));
      await t.pumpAndSettle();

      expect(aperti, [kUrlPrivacy]);
    });

    testWidgets('se il browser non si apre, l\'indirizzo si vede', (t) async {
      // Il caso che si tace troppo spesso: nessun browser, o un intent
      // rifiutato. Senza questo ramo l'utente preme un testo sottolineato e
      // non succede niente, che è il modo peggiore di fallire.
      await t.pumpWidget(_app(RichiamoConsenso(apri: (_) async => false)));

      await t.tapOnText(find.textRange.ofSubstring('Informativa privacy'));
      await t.pumpAndSettle();

      expect(find.textContaining(kUrlPrivacy), findsOneWidget);
    });
  });

  group('il rimando all\'originale nei documenti', () {
    testWidgets('apre l\'indirizzo che gli viene dato', (t) async {
      final aperti = <String>[];
      await t.pumpWidget(
        _app(
          ApriSulSito(
            url: kUrlRegolamento,
            apri: (url) async {
              aperti.add(url);
              return true;
            },
          ),
        ),
      );

      await t.tap(find.byType(TextButton));
      await t.pumpAndSettle();

      expect(aperti, [kUrlRegolamento]);
    });

    testWidgets('dice che la versione pubblicata sta sul sito', (t) async {
      // L'etichetta conta: «Apri sul sito» non spiegherebbe perche' esiste un
      // secondo posto in cui leggere lo stesso documento.
      await t.pumpWidget(_app(const ApriSulSito(url: kUrlPrivacy)));
      expect(find.text('Apri la versione pubblicata sul sito'), findsOneWidget);
    });

    testWidgets('se non si apre, mostra l\'indirizzo', (t) async {
      await t.pumpWidget(
        _app(ApriSulSito(url: kUrlTermini, apri: (_) async => false)),
      );

      await t.tap(find.byType(TextButton));
      await t.pumpAndSettle();

      expect(find.textContaining(kUrlTermini), findsOneWidget);
    });
  });
}
