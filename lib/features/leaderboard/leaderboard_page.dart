import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

import '../../core/moderation/blocked_users_store.dart';
import '../../core/utils/error_messages.dart';
import '../../core/models/classifica_entry.dart';
import '../../core/models/fantagiornata_model.dart';
import '../../core/models/user_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/score_format.dart';
import '../../core/widgets/profile_avatar_button.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/app_filter_chip.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/rank_row.dart';
import '../../core/widgets/status_banner.dart';
import '../notifications/widgets/notification_bell.dart';
import 'bloc/leaderboard_bloc.dart';
import 'bloc/leaderboard_event.dart';
import 'bloc/leaderboard_state.dart';
import 'services/leaderboard_service.dart';
import 'user_detail_sheet.dart';

class LeaderboardPage extends StatelessWidget {
  const LeaderboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

    return BlocProvider(
      create: (context) =>
          LeaderboardBloc(LeaderboardService())
            ..add(LoadLeaderboard(currentUserId)),
      child: const _LeaderboardView(),
    );
  }
}

class _LeaderboardView extends StatelessWidget {
  const _LeaderboardView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      // Colori e tipografia dall'AppBarTheme: erano riscritti inline.
      appBar: AppBar(
        title: const Text('Classifica'),
        actions: [
          IconButton(
            tooltip: 'Migliori giocatori',
            // `stars_rounded` e' una stella PIENA dentro un cerchio pieno:
            // in una testata di sole icone di contorno leggeva come un
            // pallino nero. Il set del sistema e' di contorno, tranne la tab
            // attiva.
            icon: const Icon(Icons.star_outline_rounded),
            onPressed: () => context.push('/top-players'),
          ),
          const NotificationBell(color: AppColors.textPrimary),
          // Varco verso il Profilo, che ha lasciato la barra in fondo.
          const ProfileAvatarButton(),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: BlocBuilder<LeaderboardBloc, LeaderboardState>(
        builder: (context, state) {
          if (state is LeaderboardLoading) {
            // La classifica è un elenco di righe sotto una fascia di chip: si
            // mostra la forma di ENTRAMBE. Con il solo elenco la fascia sarebbe
            // comparsa dopo, spingendo ogni riga 60 px più in basso — cioè lo
            // stesso salto che lo scheletro esiste per evitare.
            return const _ClassificaSkeleton();
          }
          if (state is LeaderboardError) {
            final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
            // Stato d'errore CONDIVISO: era costruito a mano qui e, quasi
            // identico, una seconda volta dentro `_TabBody`.
            return ErrorState(
              message: friendlyError(state.message),
              onRetry: () =>
                  context.read<LeaderboardBloc>().add(LoadLeaderboard(uid)),
            );
          }
          if (state is LeaderboardChiusa) {
            return const _ClassificaChiusa();
          }
          if (state is LeaderboardReady) {
            return Column(
              children: [
                _ChipsRow(state: state),
                Expanded(child: _TabBody(state: state)),
              ],
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

/// La classifica mentre carica: la stessa geometria di quella piena.
///
/// La fascia delle chip ha la misura e il bordo di [_ChipsRow]; l'elenco ha lo
/// stesso `padding` di quello vero (`md` in alto, `xl` in fondo), non quello
/// predefinito di [SkeletonList] — quattro pixel di differenza sono comunque
/// uno scatto quando arriva il contenuto.
class _ClassificaSkeleton extends StatelessWidget {
  const _ClassificaSkeleton();

  @override
  Widget build(BuildContext context) {
    // Dal tema, non dai token legacy: e' codice nuovo, e la regola di
    // CLAUDE.md sul debito congelato vale proprio qui. `surface` e `outline`
    // del ColorScheme sono gli stessi valori che usa `_ChipsRow` qui sotto.
    final colori = Theme.of(context).colorScheme;
    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colori.surface,
            border: Border(bottom: BorderSide(color: colori.outline)),
          ),
          child: const SizedBox(
            height: 60,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppLayout.pagePadding,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  SkeletonBox(width: 96, height: 36, radius: AppRadius.xl),
                  SizedBox(width: AppSpacing.sm),
                  SkeletonBox(width: 140, height: 36, radius: AppRadius.xl),
                  SizedBox(width: AppSpacing.sm),
                  SkeletonBox(width: 140, height: 36, radius: AppRadius.xl),
                ],
              ),
            ),
          ),
        ),
        const Expanded(
          child: SkeletonList(
            padding: EdgeInsets.fromLTRB(
              AppLayout.pagePadding,
              AppSpacing.md,
              AppLayout.pagePadding,
              AppSpacing.xl,
            ),
          ),
        ),
      ],
    );
  }
}

class _ChipsRow extends StatelessWidget {
  const _ChipsRow({required this.state});

  final LeaderboardReady state;

  @override
  Widget build(BuildContext context) {
    String data(FantagiornataModel g) {
      final d = g.dataInizio;
      if (d == null) return '';
      return ' · ${d.day.toString().padLeft(2, '0')}/'
          '${d.month.toString().padLeft(2, '0')}';
    }

    // `AppFilterChip`, la chip condivisa dell'app: erano `ChoiceChip` grezze
    // con il fondo derivato per alpha. L'accento distingue la classifica
    // GENERALE (blu di brand) da quella DI GIORNATA (viola): due classifiche
    // diverse non devono sembrare la stessa.
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: SizedBox(
        height: 60,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppLayout.pagePadding,
            vertical: AppSpacing.sm,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: AppFilterChip(
                label: 'Generale',
                selected: state.selectedTab == 'generale',
                onTap: () => context.read<LeaderboardBloc>().add(
                  SelectClassifica('generale'),
                ),
              ),
            ),
            // Solo giornate CALCOLATE: le altre restano nascoste.
            for (final g in state.giornate)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: AppFilterChip(
                  label: 'Giornata ${g.numero}${data(g)}',
                  selected: state.selectedTab == g.id,
                  accent: AppColors.accentGiornata,
                  accentSoft: AppColors.brandBlueSoft,
                  onTap: () => context.read<LeaderboardBloc>().add(
                    SelectClassifica(g.id),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TabBody extends StatelessWidget {
  const _TabBody({required this.state});

  final LeaderboardReady state;

  @override
  Widget build(BuildContext context) {
    final tabId = state.selectedTab;

    if (state.loadingTabs.contains(tabId) && !state.cache.containsKey(tabId)) {
      // Cambio di scheda senza dati in cache: stessa forma, nessun salto.
      return const SkeletonList();
    }
    final errore = state.errori[tabId];
    if (errore != null && !state.cache.containsKey(tabId)) {
      return ErrorState(
        message: friendlyError(errore),
        onRetry: () =>
            context.read<LeaderboardBloc>().add(SelectClassifica(tabId)),
      );
    }
    final tab = state.cache[tabId];
    if (tab == null) return const SizedBox.shrink();

    final isGenerale = tabId == 'generale';
    return RefreshIndicator(
      color: AppColors.brandBlue,
      onRefresh: () async =>
          context.read<LeaderboardBloc>().add(RefreshClassifica()),
      child: _EntriesList(
        result: tab.classifica,
        currentUserId: state.currentUserId,
        isGenerale: isGenerale,
      ),
    );
  }
}

/// Stato "Classifica chiusa" prima del primo calcolo: grafico e chiaro,
/// nessun dato provvisorio.
///
/// NON È UN VICOLO CIECO. La Classifica vive in un ramo di
/// `StatefulShellRoute.indexedStack`: il bloc viene creato una volta sola e
/// resta vivo finché l'app resta aperta. Senza un modo per riprovare, chi
/// apriva la Classifica *durante* la giornata continuava a leggere "non ancora
/// disponibile" anche ore dopo la pubblicazione dei punteggi — è successo nella
/// beta del 25/07/2026 — e l'unico rimedio era chiudere e riaprire l'app.
/// Da qui il pull-to-refresh (scrollabile anche a contenuto corto) e il
/// pulsante esplicito: due gesti diversi per la stessa richiesta.
class _ClassificaChiusa extends StatelessWidget {
  const _ClassificaChiusa();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    void ricarica() =>
        context.read<LeaderboardBloc>().add(LoadLeaderboard(uid));

    return RefreshIndicator(
      onRefresh: () async {
        final bloc = context.read<LeaderboardBloc>();
        bloc.add(LoadLeaderboard(uid));
        // Si attende il PRIMO stato terminale, non un tempo deciso a priori:
        // l'indicatore sparisce quando i dati sono davvero arrivati. Prima
        // c'erano 400 ms fissi, che su rete lenta mentivano (l'indicatore se
        // ne andava mentre il caricamento era ancora in corso) e su rete
        // veloce facevano aspettare per niente.
        // `orElse` non e' un dettaglio: senza, `firstWhere` LANCIA uno
        // StateError se il bloc si chiude mentre il refresh e' in corso —
        // cioe' se l'utente lascia la schermata tirando giu'.
        await bloc.stream.firstWhere(
          (s) => s is! LeaderboardLoading,
          orElse: () => bloc.state,
        );
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.12),
          _contenuto(context, ricarica),
        ],
      ),
    );
  }

  Widget _contenuto(BuildContext context, VoidCallback ricarica) {
    // Stato vuoto CONDIVISO: era costruito a mano, con un'icona da 56 fuori
    // da ogni gradino della scala e un titolo in peso 900 che nessun ruolo
    // tipografico dell'app usa.
    return EmptyState(
      icon: Icons.emoji_events_outlined,
      title: 'Classifica non ancora disponibile',
      message:
          'Comparirà dopo il calcolo della prima giornata: non c\'è ancora '
          'nulla da ordinare.',
      action: OutlinedButton.icon(
        key: const ValueKey('classifica-chiusa-aggiorna'),
        onPressed: ricarica,
        icon: const Icon(Icons.refresh_rounded, size: 20),
        label: const Text('Aggiorna'),
      ),
    );
  }
}

/// Lista dalle entries denormalizzate (dense ranking precalcolato).
class _EntriesList extends StatelessWidget {
  const _EntriesList({
    required this.result,
    required this.currentUserId,
    required this.isGenerale,
  });

  final dynamic result; // ClassificaResult
  final String currentUserId;
  final bool isGenerale;

  @override
  Widget build(BuildContext context) {
    final List<ClassificaEntry> entries = result.entries;
    final ClassificaEntry? mia = result.mia;
    final bool troncata = result.troncata;

    if (entries.isEmpty) {
      return ListView(
        // Scorrevole anche a contenuto corto: il pull-to-refresh e' l'unico
        // modo di riprovare senza chiudere l'app.
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: const EmptyState(
              icon: Icons.leaderboard_rounded,
              title: 'Nessuna squadra in classifica.',
              message: 'Tira giù per aggiornare.',
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        if (troncata)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppLayout.pagePadding,
              AppSpacing.md,
              AppLayout.pagePadding,
              0,
            ),
            child: StatusBanner(
              kind: StatusKind.info,
              message:
                  'Vedi le prime ${entries.length} squadre. La tua posizione '
                  'resta in fondo allo schermo anche se sei più giù.',
            ),
          ),
        Expanded(
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppLayout.pagePadding,
              AppSpacing.md,
              AppLayout.pagePadding,
              AppSpacing.xl,
            ),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final e = entries[index];
              return _EntryCard(
                entry: e,
                isCurrentUser: e.uid == currentUserId,
                isGenerale: isGenerale,
              );
            },
          ),
        ),
        // La propria riga resta ancorata in fondo quando si e' oltre le
        // righe mostrate. E' una delle tre fasce fisse del sistema: bordo superiore,
        // non un'ombra verso l'alto.
        if (mia != null)
          DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppLayout.pagePadding,
                  vertical: AppSpacing.md,
                ),
                child: _EntryCard(
                  entry: mia,
                  isCurrentUser: true,
                  isGenerale: isGenerale,
                  isSticky: true,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Riga di classifica: **adattatore** del componente condiviso [RankRow].
///
/// Cosa cambia rispetto a prima, e perche':
///
/// - **la casella della posizione non e' piu' un cerchio con il bordo spesso**.
///   Era 40×40, cerchiata, con l'ordinale «12º» dentro e il corpo che scendeva
///   a 12 oltre il centesimo posto — cioe' un numero rimpicciolito per farlo
///   entrare, che e' esattamente cio' che il design vieta. Ora e' la casella
///   quadrata a raggio `sm` del sistema, e cresce con il contenuto.
/// - **la riga «sei tu» e' la stessa riga su superficie navy**, non una riga
///   tinta al 5% con un bordo al 50% e un distintivo «TU». Il badge spariva
///   nella riga sticky, dove non serviva perche' quella riga E' l'utente.
/// - **il punteggio si scrive all'italiana** (`78,5`): era `toStringAsFixed(1)`
///   col punto decimale, accanto a pastiglie di voto che scrivono `13,0`.
/// - **il podio ha i suoi tre inchiostri**, gia' separati dalle categorie
///   atleta nei token.
class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.isCurrentUser,
    required this.isGenerale,
    this.isSticky = false,
  });

  final ClassificaEntry entry;
  final bool isCurrentUser;
  final bool isGenerale;
  final bool isSticky;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isSticky ? 0 : AppSpacing.sm),
      child: RankRow(
        position: entry.rank,
        // Utente bloccato: nome e foto sono mascherati, posizione e punteggio
        // NO. Il punteggio è un fatto di gioco calcolato dal server e la
        // posizione è dense ranking: togliere una riga farebbe leggere
        // «1, 2, 4» come una squalifica, e rinumerare sarebbe raccontare una
        // classifica che non esiste. Si nasconde ciò che è stato scelto da
        // una persona, cioè l'unica parte che si può abusare.
        name: nomeMascherato(context, entry.uid, entry.teamName),
        meta: BlockedUsersScope.isBloccato(context, entry.uid)
            ? 'Nascosto su questo dispositivo'
            : 'Mister ${entry.username}',
        // Niente «PT» sotto ogni riga: in una colonna di cinquanta punteggi
        // l'unita' e' implicita, e ripeterla cinquanta volte e' rumore. Lo
        // slot sotto il punteggio nel design porta un DELTA, non un'unita'.
        score: formattaPunti(entry.punti),
        avatarUrl: urlMascherato(
          context,
          entry.uid,
          entry.profileImageUrl ?? '',
        ),
        isMe: isCurrentUser || isSticky,
        accent: isGenerale ? AppColors.brandBlue : AppColors.accentGiornata,
        // Solo la GENERALE apre il dettaglio (rosa e formazione): le
        // classifiche di giornata non caricano ne' mostrano formazioni.
        onTap: isGenerale
            ? () => showUserDetailSheet(
                context,
                UserModel(
                  id: entry.uid,
                  email: '',
                  username: entry.username,
                  teamName: entry.teamName,
                  punteggioTotale: entry.punti,
                  profileImageUrl: entry.profileImageUrl,
                ),
              )
            : null,
      ),
    );
  }
}
