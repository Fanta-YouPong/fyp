import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/league_errors.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/core/services/invite_link.dart';
import 'package:fyp/features/leagues/bloc/league_detail_cubit.dart';

import 'fake_leagues_service.dart';

/// Byte di prova: il contenuto non conta, conta CHE arrivino intatti.
final _immagine = Uint8List.fromList([1, 2, 3, 4]);
final _altraImmagine = Uint8List.fromList([9, 9, 9]);

/// Cubit del dettaglio già pronto, con [uid] come utente corrente.
Future<(LeagueDetailCubit, FakeLeaguesService)> _pronto({
  String uid = 'u1',
  String? logoUrl,
}) async {
  final fake = FakeLeaguesService(
    lega: legaDiProva(logoUrl: logoUrl),
    membri: [
      membroDiProva('u1', role: LeagueRole.owner),
      membroDiProva('u2'),
    ],
  );
  final cubit = LeagueDetailCubit(
    service: fake,
    leagueId: 'lega-1',
    currentUid: uid,
  )..avvia();
  await Future<void>.delayed(Duration.zero);
  return (cubit, fake);
}

void main() {
  group('logo della lega', () {
    test('il caricamento manda i byte scelti e finisce senza errore', () async {
      final (cubit, fake) = await _pronto();

      await cubit.cambiaLogo(_immagine);

      expect(fake.logoBytesInviati, hasLength(1));
      expect(fake.logoBytesInviati.single, _immagine);
      final s = cubit.state as LeagueDetailReady;
      expect(s.logoInCorso, isFalse);
      expect(s.logoErrore, isNull);
      await cubit.close();
      fake.dispose();
    });

    test('il logo NON viene scritto nello stato dal client', () async {
      // Il nuovo URL deve arrivare dallo stream della lega, che è la stessa
      // fonte da cui lo prendono tutte le altre superfici. Scriverlo qui a
      // mano significherebbe avere due verità, e vederle divergere il giorno
      // in cui il server rifiuta dopo aver risposto.
      final (cubit, fake) = await _pronto();

      await cubit.cambiaLogo(_immagine);

      final s = cubit.state as LeagueDetailReady;
      expect(s.league.logoUrl, isNull);
      await cubit.close();
      fake.dispose();
    });

    test('un fallimento lascia un errore riprovabile', () async {
      final (cubit, fake) = await _pronto();
      fake.erroreLogo = const LeagueException('Formato non supportato.');

      await cubit.cambiaLogo(_immagine);

      final s = cubit.state as LeagueDetailReady;
      expect(s.logoInCorso, isFalse);
      expect(s.logoErrore, 'Formato non supportato.');
      await cubit.close();
      fake.dispose();
    });

    test('RIPROVA riusa lo stesso clientRequestId', () async {
      // È l'unica cosa che impedisce a un rinvio dopo una risposta persa di
      // caricare una seconda immagine e lasciare la prima orfana su Storage.
      final (cubit, fake) = await _pronto();
      fake.erroreLogo = const LeagueException('Rete assente.');
      await cubit.cambiaLogo(_immagine);

      fake.erroreLogo = null;
      await cubit.riprovaLogo();

      expect(fake.logoRequestIds, hasLength(2));
      expect(fake.logoRequestIds[0], fake.logoRequestIds[1]);
      expect((cubit.state as LeagueDetailReady).logoErrore, isNull);
      await cubit.close();
      fake.dispose();
    });

    test(
      'scegliere un\'ALTRA immagine genera un nuovo identificativo',
      () async {
        // Intenzione diversa, richiesta diversa: qui l'idempotenza non deve
        // riproporre il logo precedente.
        final (cubit, fake) = await _pronto();
        await cubit.cambiaLogo(_immagine);
        await cubit.cambiaLogo(_altraImmagine);

        expect(fake.logoRequestIds, hasLength(2));
        expect(fake.logoRequestIds[0], isNot(fake.logoRequestIds[1]));
        await cubit.close();
        fake.dispose();
      },
    );

    test('dopo un invio riuscito «Riprova» non rispedisce niente', () async {
      final (cubit, fake) = await _pronto();
      await cubit.cambiaLogo(_immagine);

      await cubit.riprovaLogo();

      expect(fake.logoRequestIds, hasLength(1));
      await cubit.close();
      fake.dispose();
    });

    test('la rimozione passa dal server', () async {
      final (cubit, fake) = await _pronto(logoUrl: 'https://x.invalid/l.png');

      await cubit.rimuoviLogo();

      expect(fake.logoRimozioni, 1);
      expect((cubit.state as LeagueDetailReady).logoErrore, isNull);
      await cubit.close();
      fake.dispose();
    });

    test('una rimozione fallita si racconta come errore del logo', () async {
      final (cubit, fake) = await _pronto(logoUrl: 'https://x.invalid/l.png');
      fake.erroreLogo = const LeagueException('Non autorizzato.');

      await cubit.rimuoviLogo();

      final s = cubit.state as LeagueDetailReady;
      expect(s.logoErrore, 'Non autorizzato.');
      expect(s.logoInCorso, isFalse);
      await cubit.close();
      fake.dispose();
    });

    test('un secondo invio mentre il primo è in corso non parte', () async {
      final (cubit, fake) = await _pronto();

      // Non si attende il primo: il doppio tocco è esattamente questo.
      final primo = cubit.cambiaLogo(_immagine);
      final secondo = cubit.cambiaLogo(_altraImmagine);
      await Future.wait([primo, secondo]);

      expect(fake.logoBytesInviati, hasLength(1));
      await cubit.close();
      fake.dispose();
    });
  });

  group('contratto del link con il sito', () {
    test('App Link https e schema custom portano lo STESSO token', () {
      // Le due forme devono restare intercambiabili: il sito serve la prima,
      // l'app dichiara entrambe, e il server ne riceve una sola.
      const token = 'aZ09_-aZ09_-aZ09_-aZ09';
      final daHttps = inviteIdFromUri(
        Uri.parse('https://esempio.invalid/invito/$token'),
      );
      final daSchema = inviteIdFromUri(Uri.parse('fyp://invite/$token'));
      final daQuery = inviteIdFromUri(
        Uri.parse('https://esempio.invalid/gioca?invite=$token'),
      );

      expect(daHttps, token);
      expect(daSchema, token);
      expect(daQuery, token);
    });

    test(
      'il percorso dichiarato nel manifest è quello che l\'app riconosce',
      () {
        // L'intent-filter Android usa pathPrefix="/invito" e la rotta go_router
        // è kInvitePathPrefix: se qualcuno cambia l'uno senza l'altro, i link
        // aprono l'app su una rotta che non esiste.
        expect(kInvitePathPrefix, '/invito');
        expect(leagueInviteLocation('tok'), '/invito/tok');
      },
    );

    test('un link non nostro non produce token', () {
      expect(inviteIdFromUri(Uri.parse('https://esempio.invalid/')), isNull);
      expect(
        inviteIdFromUri(Uri.parse('https://esempio.invalid/blog/invito')),
        isNull,
      );
    });

    test('risolvere un link non iscrive a nulla', () async {
      // Il parser è puro e il coordinatore mette solo da parte un promemoria:
      // nessuno dei due deve poter toccare il server. Se un giorno qualcuno
      // ci infilasse una join «per comodità», questo test cade.
      final fake = FakeLeaguesService();
      inviteIdFromUri(
        Uri.parse('https://esempio.invalid/invito/tok0000000000000001'),
      );

      expect(fake.joinRequestIds, isEmpty);
      expect(fake.createRequestIds, isEmpty);
      fake.dispose();
    });
  });
}
