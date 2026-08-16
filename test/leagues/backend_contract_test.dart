// CONTRATTO CON IL BACKEND — payload REGISTRATI, non inventati.
//
// Tutto ciò che segue è stato catturato eseguendo le callable vere di gestfyp
// sull'emulatore Firebase (auth + firestore + functions, progetto `demo-fyp`)
// il 2026-08-16, con il branch `feature/private-leagues-admin-v1`. Gli id sono
// quelli generati dal server, i `null` sono i suoi, l'ordine dei campi è il
// suo.
//
// PERCHÉ REGISTRARLI. I test delle pagine usano oggetti costruiti a mano:
// dimostrano che la UI si comporta bene, non che il backend mandi davvero
// quella forma. Un fake scritto da chi scrive il client concorda sempre con
// il client — è l'errore che questi test esistono per non fare. Se B cambia
// un nome di campo o un valore d'enum, qui si rompe qualcosa; nei test delle
// pagine no.
//
// Aggiornarli richiede rieseguire la cattura contro l'emulatore, non
// modificarli a mano perché un test è diventato rosso.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/league_errors.dart';
import 'package:fyp/core/models/league_invite.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/core/services/invite_link.dart';
import 'package:fyp/core/services/leagues_service.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/leagues/invite_confirmation_page.dart';
import 'package:go_router/go_router.dart';

import 'fake_leagues_service.dart';

/// Monta la pagina di conferma sotto un router VERO, con la stessa forma di
/// rotte dell'app: senza, il `context.go` che segue l'ingresso non avrebbe
/// dove atterrare e la meta' piu' interessante del flusso resterebbe non
/// verificata.
Widget _appConRouter(String inviteId, FakeLeaguesService fake) =>
    MaterialApp.router(
      theme: buildAppTheme(),
      routerConfig: GoRouter(
        initialLocation: '/invito/$inviteId',
        routes: [
          GoRoute(
            path: '/invito/:inviteId',
            builder: (context, state) => InviteConfirmationPage(
              inviteId: state.pathParameters['inviteId']!,
              serviceOverride: fake,
            ),
          ),
          GoRoute(
            path: '/leghe',
            builder: (context, state) =>
                const Scaffold(body: Text('MIE LEGHE')),
            routes: [
              GoRoute(
                path: ':leagueId',
                builder: (context, state) => Scaffold(
                  body: Text('DETTAGLIO ${state.pathParameters['leagueId']}'),
                ),
              ),
            ],
          ),
        ],
      ),
    );

/// `leagues/{leagueId}` come scritto da `createLeague`.
const Map<String, dynamic> kLegaRegistrata = {
  'name': 'Amici del ping pong',
  'nameLower': 'amici del ping pong',
  'mode': 'points',
  'status': 'forming',
  'seasonId': '2027-28',
  'ownerUid': 'CmJLmzFePXgJaWkCS3PO6zWxr5qy',
  'logoUrl': null,
  'competitionStartedAt': null,
  'memberCount': 2,
};

/// `leagues/{id}/members/{uid}` — il fondatore.
const Map<String, dynamic> kMembroOwnerRegistrato = {
  'uid': 'CmJLmzFePXgJaWkCS3PO6zWxr5qy',
  'role': 'owner',
  'username': 'Alice',
  'teamName': 'Team Alice',
  'profileImageUrl': null,
};

/// `users/{uid}/leagues/{leagueId}` — la proiezione di "Le mie leghe".
const Map<String, dynamic> kMirrorRegistrato = {
  'leagueId': 'l2xf7mkd4XtspzaZFL8V',
  'name': 'Amici del ping pong',
  'mode': 'points',
  'status': 'forming',
  'logoUrl': null,
  'memberCount': 2,
  'role': 'owner',
};

/// Risposta di `createLeagueInvite`.
const Map<String, dynamic> kInvitoRegistrato = {
  'inviteId': 'BObF0AmwJvm5FuqIwEJCi_5fdysRkIz4',
  'url': 'https://demo-fyp.web.app/invito/BObF0AmwJvm5FuqIwEJCi_5fdysRkIz4',
  'deepLink': 'fyp://invite/BObF0AmwJvm5FuqIwEJCi_5fdysRkIz4',
};

/// Risposta di `resolveLeagueInvite` per chi può entrare.
const Map<String, dynamic> kPreviewRegistrata = {
  'leagueId': 'l2xf7mkd4XtspzaZFL8V',
  'name': 'Amici del ping pong',
  'mode': 'points',
  'status': 'forming',
  'logoUrl': null,
  'memberCount': 1,
  'ownerUsername': 'Alice',
  'inviterUsername': 'Alice',
  'viewerState': 'joinable',
  'inviteState': 'active',
  'standingsPreview': [
    {'rank': 1, 'username': 'Alice', 'punti': 87.5},
  ],
};

/// Risposta di `resolveLeagueInvite` per chi è già dentro.
const Map<String, dynamic> kPreviewGiaMembroRegistrata = {
  'leagueId': 'l2xf7mkd4XtspzaZFL8V',
  'name': 'Amici del ping pong',
  'mode': 'points',
  'status': 'forming',
  'logoUrl': null,
  'memberCount': 2,
  'ownerUsername': 'Alice',
  'inviterUsername': 'Alice',
  'viewerState': 'alreadyMember',
  'inviteState': 'active',
  'standingsPreview': [
    {'rank': 1, 'username': 'Alice', 'punti': 87.5},
    {'rank': 2, 'username': 'Bob', 'punti': 0},
  ],
};

void main() {
  late FakeFirebaseFirestore db;

  setUp(() async {
    db = FakeFirebaseFirestore();
    await db.collection('leagues').doc('l2xf7mkd4XtspzaZFL8V').set({
      ...kLegaRegistrata,
      'createdAt': Timestamp.now(),
    });
    await db
        .collection('leagues')
        .doc('l2xf7mkd4XtspzaZFL8V')
        .collection('members')
        .doc('CmJLmzFePXgJaWkCS3PO6zWxr5qy')
        .set({...kMembroOwnerRegistrato, 'joinedAt': Timestamp.now()});
    await db
        .collection('users')
        .doc('CmJLmzFePXgJaWkCS3PO6zWxr5qy')
        .collection('leagues')
        .doc('l2xf7mkd4XtspzaZFL8V')
        .set({...kMirrorRegistrato, 'joinedAt': Timestamp.now()});
  });

  group('documento lega', () {
    test('League.fromMap legge il documento reale senza perdere campi', () {
      final l = League.fromMap('l2xf7mkd4XtspzaZFL8V', kLegaRegistrata);
      expect(l.name, 'Amici del ping pong');
      expect(l.mode, LeagueMode.points);
      expect(l.status, LeagueStatus.forming);
      expect(l.ownerUid, 'CmJLmzFePXgJaWkCS3PO6zWxr5qy');
      expect(l.memberCount, 2);
      expect(l.logoUrl, isNull);
      // Il backend valorizza sempre la stagione: se questo diventasse vuoto
      // vorrebbe dire che la sorgente è cambiata sotto ai piedi.
      expect(l.seasonId, isNotEmpty);
    });

    test('una lega appena creata nasce in formazione', () {
      // Il backend NON crea leghe già `active`: non esiste una transizione
      // automatica, e la UI degli scontri diretti conta su questo.
      final l = League.fromMap('x', kLegaRegistrata);
      expect(l.status, LeagueStatus.forming);
      expect(l.piena, isFalse);
    });

    test('leggendo da Firestore i tipi reggono', () async {
      final doc = await db
          .collection('leagues')
          .doc('l2xf7mkd4XtspzaZFL8V')
          .get();
      final l = League.fromFirestore(doc);
      expect(l.id, 'l2xf7mkd4XtspzaZFL8V');
      expect(l.createdAt, isA<DateTime>());
    });
  });

  group('membership e proiezione', () {
    test('LeagueMember.fromFirestore legge il membro reale', () async {
      final doc = await db
          .collection('leagues')
          .doc('l2xf7mkd4XtspzaZFL8V')
          .collection('members')
          .doc('CmJLmzFePXgJaWkCS3PO6zWxr5qy')
          .get();
      final m = LeagueMember.fromFirestore(doc);
      expect(m.uid, 'CmJLmzFePXgJaWkCS3PO6zWxr5qy');
      expect(m.role, LeagueRole.owner);
      // I campi di display sono denormalizzati dal server: senza, la lista
      // membri sarebbe impossibile (users è leggibile solo dal proprietario).
      expect(m.username, 'Alice');
      expect(m.teamName, 'Team Alice');
      expect(m.joinedAt, isA<DateTime>());
    });

    test('LeagueMembershipSummary legge la proiezione reale', () async {
      final doc = await db
          .collection('users')
          .doc('CmJLmzFePXgJaWkCS3PO6zWxr5qy')
          .collection('leagues')
          .doc('l2xf7mkd4XtspzaZFL8V')
          .get();
      final s = LeagueMembershipSummary.fromFirestore(doc);
      expect(s.leagueId, 'l2xf7mkd4XtspzaZFL8V');
      expect(s.name, 'Amici del ping pong');
      expect(s.mode, LeagueMode.points);
      expect(s.status, LeagueStatus.forming);
      expect(s.role, LeagueRole.owner);
      // Il conteggio nella proiezione è quello AGGIORNATO: il backend
      // riscrive lo specchio di tutti a ogni ingresso e uscita.
      expect(s.memberCount, 2);
    });
  });

  group('invito', () {
    test('LeagueInvite.fromCallable legge la risposta reale', () {
      final i = LeagueInvite.fromCallable(kInvitoRegistrato);
      expect(i.inviteId, 'BObF0AmwJvm5FuqIwEJCi_5fdysRkIz4');
      expect(i.url, startsWith('https://'));
    });

    test('l\'URL del server è già condivisibile così com\'è', () {
      // Assoluta e con schema: il client non deve comporre niente, ed è ciò
      // che permetterà di cambiare dominio senza toccare Flutter.
      final url = Uri.parse(kInvitoRegistrato['url'] as String);
      expect(url.hasScheme, isTrue);
      expect(url.scheme, 'https');
      expect(url.host, isNotEmpty);
    });

    test('il parser del client estrae il token dall\'URL reale', () {
      expect(
        inviteIdFromUri(Uri.parse(kInvitoRegistrato['url'] as String)),
        kInvitoRegistrato['inviteId'],
      );
    });

    test('e anche dal deep link reale', () {
      expect(
        inviteIdFromUri(Uri.parse(kInvitoRegistrato['deepLink'] as String)),
        kInvitoRegistrato['inviteId'],
      );
    });

    test('il token del server passa il filtro di forma del client', () {
      // Il client scarta i token malformati PRIMA di chiamare il server: se il
      // backend allungasse il token oltre i 64 caratteri, ogni invito
      // risulterebbe invalido senza che una sola richiesta parta.
      expect(
        inviteIdBenFormato(kInvitoRegistrato['inviteId'] as String),
        isTrue,
      );
    });
  });

  group('anteprima dell\'invito', () {
    test('LeagueInvitePreview.fromCallable legge la risposta reale', () {
      final p = LeagueInvitePreview.fromCallable(kPreviewRegistrata);
      expect(p.leagueId, 'l2xf7mkd4XtspzaZFL8V');
      expect(p.name, 'Amici del ping pong');
      expect(p.mode, LeagueMode.points);
      expect(p.status, LeagueStatus.forming);
      expect(p.memberCount, 1);
      expect(p.ownerUsername, 'Alice');
      expect(p.inviterUsername, 'Alice');
      expect(p.viewerState, InviteViewerState.joinable);
      expect(p.standingsPreview, hasLength(1));
      expect(p.standingsPreview.first.username, 'Alice');
      expect(p.standingsPreview.first.punti, 87.5);
    });

    test('già membro: lo stato reale arriva intatto', () {
      final p = LeagueInvitePreview.fromCallable(kPreviewGiaMembroRegistrata);
      expect(p.viewerState, InviteViewerState.alreadyMember);
      expect(p.memberCount, 2);
    });

    test('`inviteState` in più non disturba il parser', () {
      // Il backend aggiunge campi che il client non usa (qui `inviteState`).
      // Devono poter arrivare senza rompere nulla, altrimenti ogni aggiunta
      // lato server diventerebbe un rilascio coordinato.
      final p = LeagueInvitePreview.fromCallable(kPreviewGiaMembroRegistrata);
      expect(p.name, isNotEmpty);
    });

    test(
      'DIVERGENZA NOTA: chi non ha classifica arriva con punti 0, non nullo',
      () {
        // Registrato dal vero: Bob si era appena iscritto e non aveva alcuna
        // entry in `classifiche/generale/entries`, ma l'anteprima lo riporta a
        // `punti: 0`. Il client non può distinguerlo da chi ha giocato male, e
        // mostra "0.0" dove altrove mostra "—".
        //
        // Riguarda SOLO l'anteprima dell'invito: la classifica del dettaglio
        // lega la calcola il client dalle entries reali, dove la distinzione
        // esiste (vedi `classificaDaPunti`). Documentato come
        // BACKEND_FIX_REQUIRED: PREVIEW_SENZA_PUNTEGGIO — questo test fissa il
        // comportamento ATTUALE e va aggiornato quando il backend cambierà.
        final p = LeagueInvitePreview.fromCallable(kPreviewGiaMembroRegistrata);
        final bob = p.standingsPreview.last;
        expect(bob.username, 'Bob');
        expect(bob.punti, 0);
        expect(bob.punti, isNot(isNull));
      },
    );
  });

  group('classifica di lega dal dato canonico', () {
    test('le entries reali producono la classifica attesa', () {
      // `classifiche/generale/entries` registrata: solo Alice ha punteggio.
      final classifica = LeaguesService.classificaDaPunti(
        const [
          LeagueMember(
            uid: 'CmJLmzFePXgJaWkCS3PO6zWxr5qy',
            role: LeagueRole.owner,
            username: 'Alice',
          ),
          LeagueMember(
            uid: 'Im3Vcz2QSNDEVVPBpFXyTCLyvajn',
            role: LeagueRole.member,
            username: 'Bob',
          ),
        ],
        const {'CmJLmzFePXgJaWkCS3PO6zWxr5qy': 87.5},
      );
      expect(classifica.first.username, 'Alice');
      expect(classifica.first.punti, 87.5);
      // Qui la distinzione REGGE: Bob non ha punteggio, e non ne viene
      // inventato uno. È il comportamento che l'anteprima dell'invito perde.
      expect(classifica.last.username, 'Bob');
      expect(classifica.last.punti, isNull);
    });
  });

  group('errori reali delle callable', () {
    // `details` esattamente come registrato dalle callable rifiutate.
    test('i codici del backend sono quelli che il client conosce', () {
      const registrati = {
        'ENTITLEMENT_MISSING': LeagueErrorCodes.entitlementMissing,
        'LEAGUE_LIMIT_REACHED': LeagueErrorCodes.leagueLimitReached,
        'INVITE_REVOKED': LeagueErrorCodes.inviteRevoked,
        'INVITE_INVALID': LeagueErrorCodes.inviteInvalid,
        'NOT_AUTHORIZED': LeagueErrorCodes.notAuthorized,
      };
      for (final e in registrati.entries) {
        expect(leagueErrorCode({'codice': e.key}), e.value);
        final msg = leagueErrorMessage('failed-precondition', null, {
          'codice': e.key,
        });
        expect(
          msg,
          isNot('Operazione non riuscita. Riprova.'),
          reason: 'codice reale senza messaggio dedicato: ${e.key}',
        );
      }
    });

    test('il limite di 5 dà il testo deciso dal prodotto', () {
      expect(
        leagueErrorMessage(
          'failed-precondition',
          'Fai gia\' parte di 5 leghe.',
          {'codice': 'LEAGUE_LIMIT_REACHED'},
        ),
        'Non puoi entrare in altre leghe.',
      );
    });

    test('i codici aggiunti dal backend hanno tutti un messaggio', () {
      // Additivi rispetto al contratto: il backend li ha introdotti per casi
      // che sarebbero finiti in un "internal" indistinguibile da un guasto.
      // Il client deve saperli tradurre, non ripetere la stringa del server.
      const aggiunti = [
        'NOT_MEMBER',
        'OWNER_CANNOT_LEAVE',
        'OWNER_CANNOT_BE_REMOVED',
        'REMOVAL_UNDEFINED_AFTER_START',
        'REQUEST_ID_INVALID',
        'MODE_LOCKED_AFTER_START',
        'STATUS_TRANSITION_INVALID',
        'LOGO_UPLOAD_UNAVAILABLE',
      ];
      for (final c in aggiunti) {
        final msg = leagueErrorMessage('failed-precondition', 'testo server', {
          'codice': c,
        });
        expect(
          msg,
          isNot('testo server'),
          reason: 'codice backend senza messaggio nel client: $c',
        );
        expect(msg, isNot('Operazione non riuscita. Riprova.'), reason: c);
      }
    });
  });

  group('deep link → resolve reale → pagina di conferma', () {
    /// Chiude la catena: il token viaggia nell'URL prodotto dal backend, il
    /// client lo estrae, e la pagina si costruisce sull'anteprima REALE. Le
    /// altre prove di pagina usano anteprime scritte a mano; questa no.
    testWidgets('il link reale porta a una conferma pronta all\'ingresso', (
      t,
    ) async {
      final token = inviteIdFromUri(
        Uri.parse(kInvitoRegistrato['url'] as String),
      );
      expect(token, isNotNull);

      final fake = FakeLeaguesService(
        preview: LeagueInvitePreview.fromCallable(kPreviewRegistrata),
      );
      await t.pumpWidget(_appConRouter(token!, fake));
      await t.pumpAndSettle();

      expect(find.text('Amici del ping pong'), findsOneWidget);
      expect(find.text('Alice ti invita a entrare'), findsOneWidget);
      final cta = find.widgetWithText(FilledButton, 'Entra nella lega');
      expect(cta, findsOneWidget);
      expect(t.widget<FilledButton>(cta).onPressed, isNotNull);

      // L'ingresso parte davvero e atterra sul dettaglio della lega GIUSTA:
      // l'id di destinazione e' quello che il server ha messo nell'anteprima.
      await t.tap(cta);
      await t.pumpAndSettle();
      expect(fake.joinRequestIds, hasLength(1));
      expect(find.text('DETTAGLIO l2xf7mkd4XtspzaZFL8V'), findsOneWidget);
    });

    testWidgets('anteprima reale di chi è già membro: si apre la lega', (
      t,
    ) async {
      final fake = FakeLeaguesService(
        preview: LeagueInvitePreview.fromCallable(kPreviewGiaMembroRegistrata),
      );
      await t.pumpWidget(
        _appConRouter(kInvitoRegistrato['inviteId'] as String, fake),
      );
      await t.pumpAndSettle();

      expect(find.text('Sei già in questa lega'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Apri lega'), findsOneWidget);
      expect(fake.joinRequestIds, isEmpty);
    });
  });
}
