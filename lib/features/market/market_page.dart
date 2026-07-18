import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/player_tile.dart';
import '../../core/widgets/status_banner.dart';
import 'bloc/market_bloc.dart';
import 'bloc/market_event.dart';
import 'bloc/market_state.dart';
import 'market_players_page.dart';
import 'market_regulation_page.dart';
import 'models/market_draft.dart';
import 'team_summary_page.dart';

/// Wizard del mercato a 4 categorie: una categoria alla volta, budget sempre
/// visibile, bottone di conferma che SPIEGA perché è disabilitato.
class MarketPage extends StatefulWidget {
  const MarketPage({super.key});

  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<bool?> _showExitWarning(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bozza non salvata'),
        content: const Text(
          'Hai modifiche in corso. Vuoi salvare la bozza prima di uscire?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annulla'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Esci senza salvare'),
          ),
          FilledButton(
            onPressed: () {
              context.read<MarketBloc>().add(SaveDraft());
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Salva ed esci'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MarketBloc, MarketState>(
      listenWhen: (prev, current) =>
          prev.currentCategoryIndex != current.currentCategoryIndex ||
          prev.status != current.status,
      listener: (context, state) {
        if (state.status == MarketStatus.initial ||
            _pageController.page?.round() != state.currentCategoryIndex) {
          if (_pageController.hasClients) {
            _pageController.animateToPage(
              state.currentCategoryIndex,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
            );
          }
        }

        if (state.status == MarketStatus.saved) {
          showAppSnack(context, 'Bozza salvata.', kind: SnackKind.success);
        }

        if (state.status == MarketStatus.completed) {
          showAppSnack(
            context,
            'Rosa confermata e salvata.',
            kind: SnackKind.success,
          );

          // Naviga al regolamento SOLO se è la prima creazione.
          if (!state.isEditMode) {
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (_) => const MarketRegulationPage(),
                fullscreenDialog: true,
              ),
            );
          }
        }

        if (state.status == MarketStatus.error) {
          showAppSnack(
            context,
            friendlyError(state.errorMessage ?? 'Errore imprevisto.'),
            kind: SnackKind.error,
          );
        }
      },
      builder: (context, state) {
        if (state.status == MarketStatus.completed ||
            state.status == MarketStatus.alreadyCompleted) {
          return TeamSummaryPage(draft: state.draft);
        }

        final currentCatReal = state.currentCategoryIndex + 1;
        final isLastCategory = state.currentCategoryIndex == 3;
        final isCurrentCatComplete = state.draft.isCategoryComplete(
          currentCatReal,
        );
        final isFirstCategory = state.currentCategoryIndex == 0;

        return PopScope(
          canPop: !state.isDirty,
          onPopInvokedWithResult: (didPop, dynamic result) async {
            if (didPop) return;
            // Bozza con modifiche non salvate: conferma prima di lasciare.
            final shouldPop = await _showExitWarning(context);
            if (shouldPop == true && context.mounted) {
              context.go('/home');
            }
          },
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Mercato'),
              actions: [
                TextButton.icon(
                  onPressed:
                      state.isDirty && state.status != MarketStatus.loading
                      ? () => context.read<MarketBloc>().add(SaveDraft())
                      : null,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Salva bozza'),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
            ),
            body: Column(
              children: [
                _buildHeader(
                  state.currentCategoryIndex,
                  state.draft.remainingBudget,
                ),
                Expanded(
                  child: ContentWidth(
                    child: Column(
                      children: [
                        if (state.draft.remainingBudget <
                                state.minRequiredBudget &&
                            !state.draft.isRosterComplete)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              AppSpacing.sm,
                              AppSpacing.lg,
                              0,
                            ),
                            child: StatusBanner(
                              kind: StatusKind.error,
                              title: 'Crediti insufficienti',
                              message:
                                  'Ti servono almeno ${state.minRequiredBudget} CR '
                                  'per riempire gli slot vuoti con i giocatori più economici. '
                                  'Rimuovi qualche acquisto costoso.',
                            ),
                          ),
                        Expanded(
                          child: PageView.builder(
                            controller: _pageController,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: 4,
                            itemBuilder: (context, index) {
                              return _buildCategoryView(index + 1, state);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: SafeArea(
              child: ContentWidth(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      if (!isFirstCategory) ...[
                        OutlinedButton(
                          onPressed: () => context.read<MarketBloc>().add(
                            PreviousCategory(),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                            ),
                          ),
                          child: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: AppSpacing.md),
                      ],
                      Expanded(
                        child: FilledButton(
                          onPressed:
                              state.status == MarketStatus.loading ||
                                  !isCurrentCatComplete
                              ? null
                              : () {
                                  if (isLastCategory) {
                                    context.read<MarketBloc>().add(
                                      ConfirmMarket(),
                                    );
                                  } else {
                                    context.read<MarketBloc>().add(
                                      ConfirmCategory(),
                                    );
                                  }
                                },
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(double.infinity, 48),
                          ),
                          child: state.status == MarketStatus.loading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  _confirmLabel(
                                    state,
                                    currentCatReal,
                                    isLastCategory,
                                    isCurrentCatComplete,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Il bottone disabilitato SPIEGA cosa manca invece di restare muto.
  String _confirmLabel(
    MarketState state,
    int category,
    bool isLastCategory,
    bool isComplete,
  ) {
    if (!isComplete) {
      final missing =
          (MarketDraft.categoryLimits[category] ?? 0) -
          state.draft.getPlayersByCategory(category).length;
      return missing == 1 ? 'Manca 1 giocatore' : 'Mancano $missing giocatori';
    }
    return isLastCategory ? 'Conferma la rosa' : 'Conferma categoria $category';
  }

  /// Header unico e compatto: passo del wizard + budget sulla stessa riga,
  /// progress sottile sotto. (Sostituisce le TRE fasce impilate che
  /// schiacciavano la lista sugli schermi piccoli.)
  Widget _buildHeader(int currentIndex, int budget) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: ContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Categoria ${currentIndex + 1} di 4',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Semantics(
                  label: 'Budget residuo: $budget crediti',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      Text(
                        'Budget ',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      Text(
                        '$budget CR',
                        style: TextStyle(
                          color: budget >= 0
                              ? AppColors.success
                              : AppColors.error,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: (currentIndex + 1) / 4,
                minHeight: 4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryView(int category, MarketState state) {
    final selectedPlayers = state.draft.getPlayersByCategory(category);
    final maxPlayers = MarketDraft.categoryLimits[category]!;
    final isComplete = selectedPlayers.length == maxPlayers;

    void openSearch() {
      final marketBloc = context.read<MarketBloc>();
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(
          builder: (_) => BlocProvider.value(
            value: marketBloc,
            child: const MarketPlayersPage(),
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Acquistati ${selectedPlayers.length}/$maxPlayers',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    if (isComplete) ...[
                      const SizedBox(width: AppSpacing.sm),
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.success,
                        size: 18,
                      ),
                    ],
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: !isComplete ? openSearch : null,
                icon: const Icon(Icons.person_add_rounded, size: 18),
                label: const Text('Cerca'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: selectedPlayers.isEmpty
              ? EmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'Nessun acquisto in $categoryª categoria',
                  message:
                      'Cerca nel listino e aggiungi $maxPlayers giocatori.',
                  action: FilledButton.icon(
                    onPressed: openSearch,
                    icon: const Icon(Icons.search_rounded, size: 20),
                    label: const Text('Cerca giocatori'),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  itemCount: selectedPlayers.length,
                  itemBuilder: (context, index) {
                    final player = selectedPlayers[index];
                    return PlayerTile(
                      player: player,
                      showPrice: true,
                      showAverage: true,
                      trailing: [
                        IconButton(
                          icon: const Icon(
                            Icons.remove_circle_outline_rounded,
                            color: AppColors.error,
                          ),
                          tooltip: 'Rimuovi dalla rosa',
                          onPressed: () => context.read<MarketBloc>().add(
                            RemovePlayer(player),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}
