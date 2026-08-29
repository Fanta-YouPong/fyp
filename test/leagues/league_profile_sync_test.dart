// PROFILO DENORMALIZZATO nelle leghe — il lato client della propagazione.
//
// `leagues/{leagueId}/members/{uid}` porta una COPIA di `username`, `teamName`
// e `profileImageUrl`, scritta quando l'utente entra. È da lì che questa app
// disegna l'elenco dei membri e la classifica interna: `users` altrui non è
// leggibile, quindi la copia non è un'ottimizzazione ma l'unica fonte.
//
// Il backend ora la tiene aggiornata: `onUserProfileLeagueSync` riporta i tre
// campi su ogni membership quando l'utente cambia profilo. Prima nessuno lo
// faceva, e chi rinominava la squadra la vedeva aggiornata ovunque TRANNE che
// nelle proprie leghe, dove restava il nome del giorno dell'iscrizione.
//
// QUI NON SI PROVA IL TRIGGER — è di gestfyp. Si prova che il client sia in
// grado di RICEVERE quell'aggiornamento: che legga i tre campi da uno stream
// vivo e non da una copia presa una volta sola. È la verifica che il contratto
// chiedeva, e la ragione per cui nel client non serve nessun aggiramento.

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/features/leagues/bloc/league_detail_cubit.dart';

import 'fake_leagues_service.dart';

void main() {
  group('il profilo aggiornato dal backend arriva alla lega', () {
    test('i tre campi propagati si vedono senza riaprire la pagina', () async {
      final fake = FakeLeaguesService(
        lega: legaDiProva(memberCount: 2),
        membri: [
          membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
          const LeagueMember(
            uid: 'u2',
            role: LeagueRole.member,
            username: 'Bob',
            teamName: 'Team Bob',
            profileImageUrl: 'https://esempio.invalid/vecchia.jpg',
          ),
        ],
        punti: const {'u1': 90, 'u2': 80},
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);

      var membro = (cubit.state as LeagueDetailReady).membri.firstWhere(
        (m) => m.uid == 'u2',
      );
      expect(membro.username, 'Bob');
      expect(membro.teamName, 'Team Bob');
      expect(membro.profileImageUrl, contains('vecchia'));

      // Il trigger del backend riscrive la membership: per il client è una
      // normale emissione dello stream dei membri.
      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
        const LeagueMember(
          uid: 'u2',
          role: LeagueRole.member,
          username: 'Roberto',
          teamName: 'I Racchettari',
          profileImageUrl: 'https://esempio.invalid/nuova.jpg',
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      membro = (cubit.state as LeagueDetailReady).membri.firstWhere(
        (m) => m.uid == 'u2',
      );
      expect(membro.username, 'Roberto');
      expect(membro.teamName, 'I Racchettari');
      expect(membro.profileImageUrl, contains('nuova'));

      await cubit.close();
      fake.dispose();
    });

    test('e la classifica interna li mostra subito', () async {
      final fake = FakeLeaguesService(
        lega: legaDiProva(memberCount: 2),
        membri: [
          membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
          const LeagueMember(
            uid: 'u2',
            role: LeagueRole.member,
            username: 'Bob',
            teamName: 'Team Bob',
          ),
        ],
        punti: const {'u1': 90, 'u2': 80},
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);

      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
        const LeagueMember(
          uid: 'u2',
          role: LeagueRole.member,
          username: 'Roberto',
          teamName: 'I Racchettari',
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      final riga = (cubit.state as LeagueDetailReady).standings.firstWhere(
        (s) => s.uid == 'u2',
      );
      expect(riga.username, 'Roberto');
      expect(riga.teamName, 'I Racchettari');
      // La classifica è una FUNZIONE dei membri correnti: non serve che sia
      // cambiata la composizione della lega perché si riscriva.
      expect(riga.punti, 80);

      await cubit.close();
      fake.dispose();
    });

    test('un cambio di profilo non ricompra la query dei punteggi', () async {
      final fake = FakeLeaguesService(
        lega: legaDiProva(memberCount: 2),
        membri: [
          membroDiProva('u1', role: LeagueRole.owner),
          membroDiProva('u2', username: 'Bob'),
        ],
        punti: const {'u1': 90, 'u2': 80},
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      final ascoltiPrima = fake.ascoltiPunti;

      // Stessa composizione, profilo diverso: `_firmaMembri` è fatta di uid, e
      // la query `whereIn` non ha motivo di riaprirsi. Il trigger del backend
      // può scattare a ogni salvataggio di profilo di ogni membro: pagarci una
      // rilettura della classifica generale sarebbe un costo per niente.
      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.owner),
        membroDiProva('u2', username: 'Roberto'),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(fake.ascoltiPunti, ascoltiPrima);
      expect(
        (cubit.state as LeagueDetailReady).standings
            .firstWhere((s) => s.uid == 'u2')
            .username,
        'Roberto',
      );

      await cubit.close();
      fake.dispose();
    });
  });
}
