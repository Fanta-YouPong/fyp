// AVATAR CHE NON CARICANO: NON SONO ARRESTI ANOMALI.
//
// Nella 2.0.1 le prime voci di Crashlytics, su Android e su iOS, erano tutte
// avatar di DiceBear: `429` (troppe richieste), `SocketException` (telefono
// senza rete), `HttpException` (connessione chiusa a metà). Tre `CircleAvatar`
// caricavano un `NetworkImage` senza gestore d'errore, e il framework passava
// l'errore a `FlutterError.onError`, che lo registrava come fatale.
//
// Queste prove fissano le due metà della correzione: l'avatar che non carica
// ricade sulle iniziali senza segnalare niente, e l'errore che comunque
// arrivasse da un'immagine porta la firma che `erroreNonFatale` riconosce.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/diagnostics/crash_reporting.dart';
import 'package:fyp/core/widgets/player_avatar_circle.dart';

/// Nei test il client HTTP del framework risponde 400 a ogni richiesta: per
/// l'immagine è lo stesso caso di un 429 o di un telefono offline.
const _url = 'https://api.dicebear.com/9.x/avataaars/png?seed=Prova';

void main() {
  testWidgets('decodifica l’avatar alla risoluzione effettiva del display', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(devicePixelRatio: 3),
          child: PlayerAvatarCircle(avatarUrl: _url, name: 'Mario Rossi'),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<ResizeImage>());
    expect((image.image as ResizeImage).width, 120);
  });

  testWidgets('avatar che non carica: iniziali, e nessun errore segnalato', (
    tester,
  ) async {
    final segnalati = <FlutterErrorDetails>[];
    final prima = FlutterError.onError;
    FlutterError.onError = segnalati.add;
    addTearDown(() => FlutterError.onError = prima);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PlayerAvatarCircle(
            avatarUrl: _url,
            name: 'Mario Rossi',
            categoria: 2,
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();

    FlutterError.onError = prima;
    expect(segnalati, isEmpty);
    expect(find.text('MR'), findsOneWidget);
  });

  testWidgets(
    'un NetworkImage senza gestore arriva a FlutterError.onError con la firma '
    'che erroreNonFatale riconosce',
    (tester) async {
      final segnalati = <FlutterErrorDetails>[];
      final prima = FlutterError.onError;
      FlutterError.onError = segnalati.add;
      addTearDown(() => FlutterError.onError = prima);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CircleAvatar(backgroundImage: NetworkImage(_url)),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      FlutterError.onError = prima;
      expect(segnalati, isNotEmpty);
      expect(segnalati.first.library, libreriaImmagini);
      expect(erroreNonFatale(segnalati.first), isTrue);
    },
  );

  group('nessuna immagine di rete senza ripiego', () {
    final sorgenti = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    String senzaCommenti(File f) => f
        .readAsStringSync()
        .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
        .replaceAll(RegExp(r'//[^\n]*'), '');

    test('niente NetworkImage diretti: si passa da PlayerAvatarCircle', () {
      for (final f in sorgenti) {
        expect(
          senzaCommenti(f).contains('NetworkImage('),
          isFalse,
          reason:
              '${f.path}: un NetworkImage senza gestore d\'errore '
              'arriva a Crashlytics come arresto anomalo',
        );
      }
    });

    test('ogni Image.network ha il suo errorBuilder', () {
      for (final f in sorgenti) {
        final codice = senzaCommenti(f);
        for (final m in RegExp(r'Image\.network\(').allMatches(codice)) {
          final blocco = codice.substring(
            m.start,
            (m.start + 600).clamp(0, codice.length),
          );
          expect(
            blocco.contains('errorBuilder:'),
            isTrue,
            reason: '${f.path}: Image.network senza errorBuilder',
          );
        }
      }
    });
  });
}
