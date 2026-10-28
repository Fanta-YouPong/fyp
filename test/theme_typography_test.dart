import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_theme.dart';

/// Fondazione tipografica adottata (Fase 3b).
///
/// Congela le due decisioni che una riverniciatura futura puo' rompere in
/// silenzio: **quale famiglia** scrive cosa, e **quali sei slot** del
/// `textTheme` sono allineati alla scala del design system.
///
/// Non verifica la FORMA dei glifi: la suite non carica i .ttf reali (vedi il
/// gruppo «bundle»), quindi qui si misura la dichiarazione, non il disegno.
void main() {
  test('shared surfaces use continuous corners with the existing radii', () {
    final theme = buildAppTheme();
    expect(theme.cardTheme.shape, isA<RoundedSuperellipseBorder>());
    expect(theme.dialogTheme.shape, isA<RoundedSuperellipseBorder>());
    expect(theme.bottomSheetTheme.shape, isA<RoundedSuperellipseBorder>());
  });

  final theme = buildAppTheme();

  group('famiglie', () {
    test('Manrope e il font di default dell interfaccia', () {
      // Il DS chiama Manrope `--fyp-font-ui`: e' la famiglia di TUTTO cio' che
      // scrive. Impostarla su ThemeData deve propagarsi al textTheme, non
      // restare una dichiarazione inerte.
      for (final MapEntry(key: nome, value: stile) in <String, TextStyle?>{
        'displaySmall': theme.textTheme.displaySmall,
        'headlineMedium': theme.textTheme.headlineMedium,
        'titleMedium': theme.textTheme.titleMedium,
        'bodyLarge': theme.textTheme.bodyLarge,
        'bodySmall': theme.textTheme.bodySmall,
        'labelSmall': theme.textTheme.labelSmall,
        'labelLarge': theme.textTheme.labelLarge,
        'bodyMedium': theme.textTheme.bodyMedium,
      }.entries) {
        expect(stile?.fontFamily, 'Manrope', reason: '$nome non e in Manrope');
      }
    });

    test('Archivo scrive i numeri, tutti e cinque gli slot', () {
      // I numeri sono un ASSE A PARTE, non una variante del testo: se anche
      // uno solo degli slot ricade su Manrope, in una colonna di punteggi si
      // vede.
      for (final MapEntry(key: nome, value: stile) in <String, TextStyle>{
        'score': AppNumeric.score,
        'price': AppNumeric.price,
        'rank': AppNumeric.rank,
        'vote': AppNumeric.vote,
        'delta': AppNumeric.delta,
      }.entries) {
        expect(stile.fontFamily, 'Archivo', reason: '$nome non e in Archivo');
        expect(
          stile.fontWeight,
          FontWeight.w800,
          reason: '$nome non e a peso 800',
        );
        expect(
          stile.fontFeatures,
          contains(const FontFeature.tabularFigures()),
          reason: '$nome non ha le cifre tabulari',
        );
      }
    });

    test('l etichetta tecnica NON e un monospazio: e Manrope 700', () {
      // Il vecchio export usava IBM Plex Mono in 22 punti. Il sistema ha due
      // famiglie: il tracking largo fa il lavoro del monospazio.
      expect(AppTypography.technical.fontFamily, isNull);
      expect(AppTypography.technical.fontWeight, FontWeight.w700);
      expect(AppTypography.technical.fontSize, 10.5);
      expect(AppTypography.technical.letterSpacing, closeTo(0.84, 0.001));
      expect(AppTypography.technical.height, 1.2);
    });

    test('lo stile tecnico non alza le lettere da solo', () {
      // Il maiuscoletto si scrive nella stringa dove e' corretto. Uno stile che
      // lo applica da se' rende impossibile scrivere un dato che maiuscolo non
      // va (un URL, un nome proprio).
      expect(AppTypography.technical.textBaseline, isNull);
      expect(AppTypography.technical.fontFamilyFallback, isNull);
    });
  });

  group('scala di testo allineata al design system', () {
    // I SEI slot con corrispettivo nell'export
    // (docs/design-export-inventory.md §3.4). Valore: dimensione, peso,
    // interlinea, tracking.
    final attesi = <String, ({double size, FontWeight w, double h, double ls})>{
      'displaySmall': (size: 40, w: FontWeight.w800, h: 1.05, ls: -1.2),
      'headlineMedium': (size: 22, w: FontWeight.w800, h: 1.15, ls: -0.33),
      'titleMedium': (size: 16, w: FontWeight.w800, h: 1.25, ls: 0),
      'bodyLarge': (size: 15, w: FontWeight.w500, h: 1.5, ls: 0),
      'bodySmall': (size: 13, w: FontWeight.w500, h: 1.45, ls: 0),
      'labelSmall': (size: 11, w: FontWeight.w700, h: 1.2, ls: 1.1),
    };

    test('i sei slot deterministici portano i valori dell export', () {
      final t = theme.textTheme;
      final effettivi = <String, TextStyle?>{
        'displaySmall': t.displaySmall,
        'headlineMedium': t.headlineMedium,
        'titleMedium': t.titleMedium,
        'bodyLarge': t.bodyLarge,
        'bodySmall': t.bodySmall,
        'labelSmall': t.labelSmall,
      };
      for (final MapEntry(key: nome, value: atteso) in attesi.entries) {
        final s = effettivi[nome]!;
        expect(s.fontSize, atteso.size, reason: '$nome dimensione');
        expect(s.fontWeight, atteso.w, reason: '$nome peso');
        expect(s.height, atteso.h, reason: '$nome interlinea');
        expect(
          s.letterSpacing ?? 0,
          closeTo(atteso.ls, 0.001),
          reason: '$nome tracking',
        );
      }
    });

    test('i sei slot SENZA corrispettivo restano ai valori precedenti', () {
      // Adottare la scala dell'export significa DECIDERE cosa diventano questi
      // sei, non riassegnarli di soppiatto. Finche' la decisione non e' presa,
      // il test la impedisce.
      final t = theme.textTheme;
      expect(t.headlineSmall?.fontSize, 20);
      expect(t.headlineSmall?.fontWeight, FontWeight.w700);
      expect(t.titleLarge?.fontSize, 18);
      expect(t.titleLarge?.fontWeight, FontWeight.w700);
      expect(t.titleSmall?.fontSize, 14);
      expect(t.bodyMedium?.fontSize, 14);
      expect(t.bodyMedium?.fontWeight, FontWeight.w400);
      expect(t.labelLarge?.fontSize, 15);
      expect(t.labelMedium?.fontSize, 13);
    });
  });

  group('autorita dei golden', () {
    testWidgets('la suite NON carica i .ttf reali: i golden non sono '
        'autoritativi sulla tipografia', (tester) async {
      // Diagnostica, non preferenza. flutter_test disegna con il proprio font
      // di prova e ignora le famiglie dichiarate in pubspec, a meno che
      // qualcuno non le carichi esplicitamente con un FontLoader.
      //
      // Conseguenza: le 7 immagini di test/goldens/ congelano GEOMETRIA,
      // COLORE e STRUTTURA, non la forma delle cifre. Un golden verde NON
      // dimostra che Archivo sia arrivato sullo schermo: quello si verifica
      // solo sul dispositivo.
      //
      // Se un giorno la suite caricasse davvero i font, questo test fallisce:
      // e' il momento in cui l'affermazione qui sopra va riscritta e i
      // riferimenti rigenerati di proposito.
      Future<Size> misura(String? famiglia) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: Text(
                '0123456789',
                style: TextStyle(
                  fontFamily: famiglia,
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        );
        return tester.getSize(find.text('0123456789'));
      }

      final senza = await misura(null);
      final manrope = await misura('Manrope');
      final archivo = await misura('Archivo');

      expect(
        manrope,
        senza,
        reason: 'Manrope risulta caricata: aggiornare l autorita dei golden',
      );
      expect(
        archivo,
        senza,
        reason: 'Archivo risulta caricata: aggiornare l autorita dei golden',
      );
    });
  });

  group('bundle', () {
    test('pubspec dichiara i 7 file statici, nessun variable font', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      const attesi = [
        'assets/fonts/Manrope-Regular.ttf',
        'assets/fonts/Manrope-Medium.ttf',
        'assets/fonts/Manrope-SemiBold.ttf',
        'assets/fonts/Manrope-Bold.ttf',
        'assets/fonts/Manrope-ExtraBold.ttf',
        'assets/fonts/Archivo-Bold.ttf',
        'assets/fonts/Archivo-ExtraBold.ttf',
      ];
      for (final a in attesi) {
        expect(pubspec, contains(a), reason: '$a non e nel bundle');
        expect(File(a).existsSync(), isTrue, reason: '$a non esiste su disco');
      }
      // Le cartelle grezze contengono i VARIABLE font e non vanno bundlate:
      // Flutter non ne interpola gli assi, quindi un peso intermedio verrebbe
      // sintetizzato invece che disegnato.
      //
      // Si guardano le RIGHE `- asset:`, non il testo grezzo: i commenti del
      // pubspec nominano quelle cartelle proprio per dire che sono escluse, e
      // una ricerca per sottostringa scatterebbe sulla spiegazione.
      final assetDichiarati = pubspec
          .split(RegExp(r'\r?\n'))
          .map((r) => r.trim())
          .where((r) => r.startsWith('- asset:'))
          .toList();
      for (final r in assetDichiarati) {
        expect(r, isNot(contains('VariableFont')), reason: r);
        expect(r, isNot(contains('assets/fonts/Manrope/')), reason: r);
        expect(r, isNot(contains('assets/fonts/Archivo/')), reason: r);
      }
      expect(
        assetDichiarati.where((r) => r.contains('fonts/')).length,
        7,
        reason: 'i file di font dichiarati devono essere esattamente 7',
      );
    });

    test('i 7 .ttf sono statici e portano il peso dichiarato', () {
      const pesi = {
        'assets/fonts/Manrope-Regular.ttf': 400,
        'assets/fonts/Manrope-Medium.ttf': 500,
        'assets/fonts/Manrope-SemiBold.ttf': 600,
        'assets/fonts/Manrope-Bold.ttf': 700,
        'assets/fonts/Manrope-ExtraBold.ttf': 800,
        'assets/fonts/Archivo-Bold.ttf': 700,
        'assets/fonts/Archivo-ExtraBold.ttf': 800,
      };
      pesi.forEach((path, atteso) {
        final b = File(path).readAsBytesSync();
        final d = ByteData.sublistView(b);
        final numTables = d.getUint16(4);
        int? os2Off;
        var variabile = false;
        for (var i = 0; i < numTables; i++) {
          final rec = 12 + 16 * i;
          final tag = ascii.decode(b.sublist(rec, rec + 4));
          if (tag == 'OS/2') os2Off = d.getUint32(rec + 8);
          if (tag == 'fvar') variabile = true;
        }
        expect(variabile, isFalse, reason: '$path e un variable font');
        expect(os2Off, isNotNull, reason: '$path non ha la tabella OS/2');
        // usWeightClass: offset 4 dentro OS/2.
        expect(
          d.getUint16(os2Off! + 4),
          atteso,
          reason: '$path non dichiara il peso $atteso',
        );
      });
    });
  });
}
