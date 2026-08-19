import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/error_messages.dart';
import '../../core/models/classifica_entry.dart';
import '../../core/models/fantagiornata_model.dart';
import '../../core/models/user_model.dart';
import '../../core/theme/app_colors.dart';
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
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Classifica',
          style: TextStyle(
            color: AppColors.brandBlue,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Migliori giocatori',
            icon: const Icon(Icons.stars_rounded, color: AppColors.brandBlue),
            onPressed: () => context.push('/top-players'),
          ),
          const NotificationBell(),
          const SizedBox(width: 4),
        ],
      ),
      body: BlocBuilder<LeaderboardBloc, LeaderboardState>(
        builder: (context, state) {
          if (state is LeaderboardLoading) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.brandBlue),
            );
          }
          if (state is LeaderboardError) {
            final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    friendlyError(state.message),
                    style: const TextStyle(color: AppColors.error),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandBlue,
                    ),
                    onPressed: () => context.read<LeaderboardBloc>().add(
                      LoadLeaderboard(uid),
                    ),
                    child: const Text(
                      'Riprova',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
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

    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: const Text('Generale'),
              selected: state.selectedTab == 'generale',
              selectedColor: AppColors.brandBlue.withValues(alpha: 0.15),
              onSelected: (_) => context.read<LeaderboardBloc>().add(
                SelectClassifica('generale'),
              ),
            ),
          ),
          // Solo giornate CALCOLATE: le altre restano nascoste.
          for (final g in state.giornate)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text('G${g.numero}${data(g)}'),
                selected: state.selectedTab == g.id,
                selectedColor: AppColors.accentGiornata.withValues(alpha: 0.15),
                onSelected: (_) =>
                    context.read<LeaderboardBloc>().add(SelectClassifica(g.id)),
              ),
            ),
        ],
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
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandBlue),
      );
    }
    final errore = state.errori[tabId];
    if (errore != null && !state.cache.containsKey(tabId)) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              friendlyError(errore),
              style: const TextStyle(color: AppColors.error),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandBlue,
              ),
              onPressed: () =>
                  context.read<LeaderboardBloc>().add(SelectClassifica(tabId)),
              child: const Text(
                'Riprova',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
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
        ricarica();
        // Il bloc emette Loading e la vista cambia da sé: qui si attende solo
        // che l'indicatore non sparisca prima di aver mostrato qualcosa.
        await Future<void>.delayed(const Duration(milliseconds: 400));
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.brandBlue.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.emoji_events_outlined,
                size: 56,
                color: AppColors.brandBlue,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Classifica non ancora disponibile',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'La classifica sarà disponibile dopo il calcolo della prima '
              'giornata.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              key: const ValueKey('classifica-chiusa-aggiorna'),
              onPressed: ricarica,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Aggiorna'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.brandBlue,
              ),
            ),
          ],
        ),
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
    final bool top50Pieno = result.top50Pieno;

    if (entries.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Container(
            height: MediaQuery.of(context).size.height * 0.6,
            alignment: Alignment.center,
            child: Text(
              'Nessuna squadra in classifica.',
              style: TextStyle(color: AppColors.textDisabled),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        if (top50Pieno)
          Container(
            width: double.infinity,
            color: AppColors.warningSoft,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              'Top 50 — la lista non mostra tutti i partecipanti.',
              style: TextStyle(fontSize: 12, color: AppColors.warning),
            ),
          ),
        Expanded(
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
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
        if (mia != null)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            padding: const EdgeInsets.only(
              top: 16,
              left: 16,
              right: 16,
              bottom: 24,
            ),
            child: SafeArea(
              top: false,
              child: _EntryCard(
                entry: mia,
                isCurrentUser: true,
                isGenerale: isGenerale,
                isSticky: true,
              ),
            ),
          ),
      ],
    );
  }
}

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
    final accent = isGenerale ? AppColors.brandBlue : AppColors.accentGiornata;
    Color positionColor = AppColors.textDisabled;
    if (entry.rank == 1) {
      positionColor = AppColors.podiumGold;
    } else if (entry.rank == 2) {
      positionColor = AppColors.podiumSilver;
    } else if (entry.rank == 3) {
      positionColor = AppColors.podiumBronze;
    } else if (isCurrentUser) {
      positionColor = accent;
    }
    final highlight = isCurrentUser || isSticky;

    final card = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: highlight
            ? accent.withValues(alpha: 0.05)
            : (isGenerale
                  ? Colors.white
                  : AppColors.accentGiornata.withValues(alpha: 0.02)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: entry.rank <= 3 || highlight
              ? positionColor.withValues(alpha: 0.5)
              : (isGenerale
                    ? AppColors.border
                    : AppColors.accentGiornata.withValues(alpha: 0.25)),
          width: entry.rank <= 3 || highlight ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: positionColor.withValues(alpha: 0.1),
              border: Border.all(color: positionColor, width: 2),
            ),
            child: Text(
              '${entry.rank}º',
              style: TextStyle(
                color: positionColor,
                fontWeight: FontWeight.bold,
                fontSize: entry.rank > 99 ? 12 : 16,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.teamName,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: highlight
                              ? FontWeight.w900
                              : FontWeight.bold,
                          fontSize: 16,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isCurrentUser) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'TU',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Mister: ${entry.username}',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                entry.punti.toStringAsFixed(1),
                style: TextStyle(
                  color: highlight ? accent : AppColors.textPrimary,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
              Text(
                'PT',
                style: TextStyle(
                  color: AppColors.textDisabled,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: isSticky ? 0 : 12),
      child: isGenerale
          // Solo la GENERALE apre il dettaglio (modal rosa/formazione);
          // le classifiche di giornata NON caricano né mostrano formazioni.
          ? GestureDetector(
              onTap: () => showUserDetailSheet(
                context,
                UserModel(
                  id: entry.uid,
                  email: '',
                  username: entry.username,
                  teamName: entry.teamName,
                  punteggioTotale: entry.punti,
                  profileImageUrl: entry.profileImageUrl,
                ),
              ),
              child: card,
            )
          : card,
    );
  }
}
