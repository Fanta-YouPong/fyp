import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/player_model.dart';
import '../../core/services/market_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/player_avatar_circle.dart';
import '../../core/widgets/vote_badge.dart';
import 'bloc/market_bloc.dart';
import 'bloc/market_event.dart';
import 'models/market_draft.dart';

/// Riepilogo della rosa confermata: panoramica per categorie + tab dedicate.
/// Il bottone "Modifica" compare solo quando il mercato è aperto (stream
/// config/market gestito una sola volta, non ricreato a ogni build).
class TeamSummaryPage extends StatefulWidget {
  final MarketDraft draft;

  const TeamSummaryPage({super.key, required this.draft});

  @override
  State<TeamSummaryPage> createState() => _TeamSummaryPageState();
}

class _TeamSummaryPageState extends State<TeamSummaryPage> {
  // Stream creato una sola volta: evita la risottoscrizione a ogni rebuild.
  late final Stream<bool> _mercatoApertoStream =
      MarketService().isMercatoApertoStream;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('La tua rosa'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Tutte'),
              Tab(text: '1ª cat.'),
              Tab(text: '2ª cat.'),
              Tab(text: '3ª cat.'),
              Tab(text: '4ª cat.'),
            ],
          ),
        ),
        body: ContentWidth(
          child: TabBarView(
            children: [
              _buildAllCategoriesTab(),
              _buildSingleCategoryTab(1),
              _buildSingleCategoryTab(2),
              _buildSingleCategoryTab(3),
              _buildSingleCategoryTab(4),
            ],
          ),
        ),
        floatingActionButton: StreamBuilder<bool>(
          stream: _mercatoApertoStream,
          builder: (context, snapshot) {
            final isMercatoAperto = snapshot.data ?? false;
            if (!isMercatoAperto) {
              // Mercato chiuso: nessuna modifica possibile, niente bottone.
              return const SizedBox.shrink();
            }
            return FloatingActionButton.extended(
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Modifica'),
              onPressed: () {
                context.read<MarketBloc>().add(EditMarket());
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildAllCategoriesTab() {
    return ListView.builder(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: 100),
      itemCount: 4,
      itemBuilder: (context, index) {
        final category = index + 1;
        final players = widget.draft.getPlayersByCategory(category);
        final maxPlayers = MarketDraft.categoryLimits[category] ?? 0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Categoria $category',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandBlueSoft,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      '${players.length} / $maxPlayers',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandDark,
                        fontSize: 12,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 170,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                scrollDirection: Axis.horizontal,
                itemCount: players.length,
                itemBuilder: (context, idx) {
                  return _buildPlayerCard(players[idx], compact: true);
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        );
      },
    );
  }

  Widget _buildSingleCategoryTab(int category) {
    final players = widget.draft.getPlayersByCategory(category);

    if (players.isEmpty) {
      return const EmptyState(
        icon: Icons.person_search_outlined,
        title: 'Nessun giocatore',
        message: 'In questa categoria non hai giocatori in rosa.',
      );
    }

    return GridView.builder(
      // bottom: 100 per scavalcare FAB e nav bar inferiore.
      padding: const EdgeInsets.only(
        top: AppSpacing.lg,
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        bottom: 100,
      ),
      // Griglia densa ad ALTEZZA FISSA: mainAxisExtent evita card
      // "chilometriche" su schermi larghi.
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 170,
        mainAxisExtent: 180,
        crossAxisSpacing: AppSpacing.md,
        mainAxisSpacing: AppSpacing.md,
      ),
      itemCount: players.length,
      itemBuilder: (context, index) {
        return _buildPlayerCard(players[index]);
      },
    );
  }

  Widget _buildPlayerCard(PlayerModel player, {bool compact = false}) {
    return Container(
      width: compact ? 130 : null,
      margin: compact ? const EdgeInsets.only(right: AppSpacing.md) : null,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          PlayerAvatarCircle(
            avatarUrl: player.avatarUrl,
            name: player.nome,
            radius: 24,
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: Center(
              child: Text(
                player.nome,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontSize: 13, height: 1.2),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${player.prezzo} CR · ${player.sesso}',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          VoteBadge(
            value: player.punteggioMedio == 0 ? null : player.punteggioMedio,
            caption: 'Media',
            compact: true,
          ),
        ],
      ),
    );
  }
}
