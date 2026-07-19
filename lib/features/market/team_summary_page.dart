import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart'; // NUOVO IMPORT
import '../../core/theme/app_colors.dart';
import '../../core/theme/score_colors.dart';
import 'models/market_draft.dart';
import '../../core/models/player_model.dart';
import '../../core/services/market_service.dart'; // NUOVO IMPORT
import 'bloc/market_bloc.dart'; // NUOVO IMPORT
import 'bloc/market_event.dart'; // NUOVO IMPORT

class TeamSummaryPage extends StatelessWidget {
  final MarketDraft draft;
  final bool? marketOpen;

  const TeamSummaryPage({super.key, required this.draft, this.marketOpen});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Riepilogo Roster',
            style: TextStyle(
              color: AppColors.brandBlue,
              fontWeight: FontWeight.w900,
            ),
          ),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: AppColors.brandBlue,
            labelColor: AppColors.brandBlue,
            unselectedLabelColor: AppColors.textDisabled,
            indicatorWeight: 3,
            dividerColor: AppColors.border,
            tabs: const [
              Tab(text: 'Tutte'),
              Tab(text: '1ª Cat'),
              Tab(text: '2ª Cat'),
              Tab(text: '3ª Cat'),
              Tab(text: '4ª Cat'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildAllCategoriesTab(),
            _buildSingleCategoryTab(context, 1),
            _buildSingleCategoryTab(context, 2),
            _buildSingleCategoryTab(context, 3),
            _buildSingleCategoryTab(context, 4),
          ],
        ),
        // FIX F2: Pulsante floating per la modifica, visibile solo se mercato aperto
        floatingActionButton: marketOpen == null
            ? StreamBuilder<bool>(
                stream: MarketService().isMercatoApertoStream,
                builder: (context, snapshot) =>
                    _buildEditButton(context, snapshot.data ?? false),
              )
            : _buildEditButton(context, marketOpen!),
      ),
    );
  }

  Widget _buildEditButton(BuildContext context, bool isMarketOpen) {
    if (!isMarketOpen) return const SizedBox.shrink();
    return FloatingActionButton.extended(
      key: const ValueKey('market-edit'),
      backgroundColor: AppColors.brandBlue,
      icon: const Icon(Icons.edit_rounded, color: Colors.white),
      label: const Text(
        'Modifica',
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
      onPressed: () => context.read<MarketBloc>().add(EditMarket()),
    );
  }

  Widget _buildAllCategoriesTab() {
    return ListView.builder(
      padding: const EdgeInsets.only(top: 16, bottom: 100),
      itemCount: 4,
      itemBuilder: (context, index) {
        final category = index + 1;
        final players = draft.getPlayersByCategory(category);
        final maxPlayers = MarketDraft.categoryLimits[category] ?? 0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 8.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Categoria $category',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${players.length} / $maxPlayers',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: AppColors.brandBlue,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 160,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: players.length,
                itemBuilder: (context, idx) {
                  return _buildCompactCard(players[idx]);
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  Widget _buildSingleCategoryTab(BuildContext context, int category) {
    final players = draft.getPlayersByCategory(category);

    if (players.isEmpty) {
      return Center(
        child: Text(
          'Nessun giocatore in questa categoria.',
          style: TextStyle(color: AppColors.textDisabled),
        ),
      );
    }

    return GridView.builder(
      // FIX: Aggiunto bottom: 100 per scavalcare FAB e NavBar inferiore
      padding: const EdgeInsets.only(top: 16, left: 16, right: 16, bottom: 100),
      // mainAxisExtent e non aspect ratio: l'aspect ratio scala con la
      // larghezza della colonna e su schermi larghi produce card
      // chilometriche. L'extent invece e' un'altezza dichiarata.
      //
      // Non e' pero' una costante: cresce con l'ingrandimento del testo.
      // Con 160 fissi, a testo raddoppiato il nome veniva troncato dai
      // puntini dentro una card che restava alta uguale. Il valore e' lo
      // stesso per tutte le card della griglia, quindi la categoria resta
      // visivamente allineata: variabile fra un ingrandimento e l'altro,
      // uniforme all'interno della stessa vista.
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 150,
        mainAxisExtent: _altezzaCard(context),
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: players.length,
      itemBuilder: (context, index) {
        return _buildRichCard(context, players[index]);
      },
    );
  }

  Widget _buildCompactCard(PlayerModel player) {
    return Container(
      width: 120,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 26,
            backgroundImage: player.avatarUrl.trim().isEmpty
                ? null
                : NetworkImage(player.avatarUrl),
            backgroundColor: AppColors.brandBlue.withValues(alpha: 0.1),
            child: player.avatarUrl.trim().isEmpty
                ? const Icon(Icons.person_outline_rounded)
                : null,
          ),
          const SizedBox(height: 8),
          // Spazio fisso per 2 righe, centrato e ridimensionabile.
          SizedBox(
            height: 34,
            child: Center(
              child: Text(
                player.nome,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.textPrimary,
                  height: 1.1,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const Spacer(),
          Text(
            '${player.prezzo} CR • ${player.sesso}',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Altezza delle card della griglia: proporzionale al testo, identica per
  /// tutte le card della categoria. Il tetto evita che a ingrandimenti
  /// estremi una sola card occupi l'intero schermo.
  static double _altezzaCard(BuildContext context) {
    final scala = MediaQuery.textScalerOf(context).scale(1);
    return (160 * scala).clamp(160.0, 420.0);
  }

  Widget _buildRichCard(BuildContext context, PlayerModel player) {
    // Media VIVA da stats.media (audit M5): null = mai a voto ⇒ grigio.
    // Il legacy punteggioMedio (statico del seed) non si mostra più.
    final pmColor = scoreColor(player.media);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundImage: player.avatarUrl.trim().isEmpty
                ? null
                : NetworkImage(player.avatarUrl),
            backgroundColor: AppColors.brandBlue.withValues(alpha: 0.1),
            child: player.avatarUrl.trim().isEmpty
                ? const Icon(Icons.person_outline_rounded)
                : null,
          ),
          const SizedBox(height: 6),
          // Spazio fisso per 2 righe, centrato
          SizedBox(
            // Cresce col testo insieme alla card: un'altezza fissa qui
            // vanificherebbe l'altezza variabile della griglia e il nome
            // resterebbe troncato dai puntini.
            height: 30 * MediaQuery.textScalerOf(context).scale(1),
            child: Center(
              child: Text(
                player.nome,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: AppColors.textPrimary,
                  height: 1.1,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _badge('${player.prezzo} CR', AppColors.warning),
              const SizedBox(width: 6),
              // Punteggio medio con la scala colori FYP.
              _badge(player.media?.toStringAsFixed(1) ?? 'S.V.', pmColor),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Sesso: ${player.sesso}',
            style: TextStyle(
              color: AppColors.textDisabled,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }
}
