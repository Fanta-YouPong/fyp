import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/router/scaffold_with_nav_bar.dart';
import 'package:fyp/features/notifications/services/notification_route.dart';

/// Il contratto fra **la barra in fondo** e **i rami dello shell route**.
///
/// Sono due elenchi paralleli, in due file diversi, tenuti allineati a mano.
/// Se divergono il guasto non si vede subito: l'app si avvia, quattro schede
/// funzionano, e la quinta chiama `goBranch` su un indice che non esiste. Non
/// esisteva alcun test capace di accorgersene, perché nessun test tocca tutte
/// le destinazioni — e infatti la barra è cambiata senza che nulla si
/// lamentasse.
///
/// Il file sorgente si legge invece di montare il router: costruire il router
/// vero richiede tre notifier finti e le due fabbriche del Mercato, cioè più
/// impalcatura di quanto valga la verifica. Qui interessa un fatto
/// strutturale, e un fatto strutturale si può contare.
void main() {
  final sorgente = File('lib/core/router/app_router.dart').readAsStringSync();

  group('barra di navigazione e rami dello shell', () {
    test('tanti rami quante destinazioni', () {
      final rami = RegExp(r'StatefulShellBranch\(').allMatches(sorgente).length;
      expect(
        rami,
        navigationDestinations.length,
        reason:
            'La barra dichiara ${navigationDestinations.length} destinazioni '
            'ma lo StatefulShellRoute ha $rami rami. Toccare la destinazione '
            'senza ramo chiamerebbe goBranch fuori intervallo.',
      );
    });

    test('le destinazioni sono quelle attese, in ordine', () {
      // L'ordine conta: `bottomNavigationActions` e il `PopScope` di
      // ScaffoldWithNavBar cablano gli indici 0 (Oggi) e 1 (Squadra).
      expect(navigationDestinations.map((d) => d.label).toList(), [
        'Oggi',
        'Squadra',
        'Mercato',
        'Classifica',
        'Leghe',
      ]);
    });

    test('ogni ramo dichiara la propria rotta radice', () {
      for (final rotta in [
        '/home',
        '/team',
        '/market',
        '/leaderboard',
        '/leghe',
      ]) {
        expect(
          sorgente.contains("path: '$rotta'"),
          isTrue,
          reason: 'La rotta $rotta non è dichiarata nel router.',
        );
      }
    });

    test('il Profilo è FUORI dalla shell, non un sesto ramo', () {
      // Ha lasciato la barra: si apre con `push` sopra lo shell. Se tornasse
      // a essere un ramo, l'avatar in testata impilerebbe una copia della
      // scheda sopra sé stessa.
      expect(sorgente.contains("path: '/profile'"), isTrue);
      expect(
        NotificationRoute.rootRoutes.contains('/profile'),
        isTrue,
        reason:
            'Una notifica verso /profile deve impilare, non sostituire il '
            'ramo: con `go` su una rotta fuori shell la barra si smonta.',
      );
      expect(NotificationRoute.tabRoutes.contains('/profile'), isFalse);
    });

    test('le destinazioni della barra sono tutte navigabili da notifica', () {
      // L'allowlist delle notifiche e la barra devono conoscere gli stessi
      // posti: una notifica che punta a una scheda esistente non deve essere
      // scartata perché l'elenco è rimasto indietro.
      expect(NotificationRoute.tabRoutes, {
        '/home',
        '/team',
        '/market',
        '/leaderboard',
        '/leghe',
      });
    });
  });
}
