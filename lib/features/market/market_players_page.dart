import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/player_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/counters_header.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/player_tile.dart';
import 'bloc/market_bloc.dart';
import 'bloc/market_event.dart';
import 'bloc/market_state.dart';
import 'models/market_draft.dart';

enum PlayerSort { prezzoDesc, prezzoAsc, nomeAsc, nomeDesc }

extension on PlayerSort {
  String get label => switch (this) {
    PlayerSort.prezzoDesc => 'Prezzo: più alto',
    PlayerSort.prezzoAsc => 'Prezzo: più basso',
    PlayerSort.nomeAsc => 'Nome A–Z',
    PlayerSort.nomeDesc => 'Nome Z–A',
  };
}

/// Pagina "Acquista": ricerca, filtri con riepilogo visibile e azzeramento,
/// lista virtualizzata del catalogo con stato selezionato persistente
/// (le card non spariscono: si deselezionano con un tap).
class MarketPlayersPage extends StatefulWidget {
  const MarketPlayersPage({super.key});

  @override
  State<MarketPlayersPage> createState() => _MarketPlayersPageState();
}

class _MarketPlayersPageState extends State<MarketPlayersPage> {
  String _searchQuery = '';
  String _selectedSesso = 'Tutti';
  RangeValues? _selectedPriceRange;
  bool _showFilters = false;
  PlayerSort _selectedSort = PlayerSort.prezzoDesc;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  // Cache del sottoinsieme di categoria (e min/max prezzo): il catalogo è
  // grande (~1400) e ogni tasto di ricerca fa un rebuild — il .where per
  // categoria va rifatto solo se cambiano catalogo o categoria.
  List<PlayerModel>? _categoryPlayers;
  List<PlayerModel>? _categorySource;
  int? _categoryCached;
  double _categoryMin = 0;
  double _categoryMax = 0;

  List<PlayerModel> _playersInCategory(List<PlayerModel> all, int categoria) {
    if (!identical(all, _categorySource) || categoria != _categoryCached) {
      _categorySource = all;
      _categoryCached = categoria;
      final list = all.where((p) => p.categoria == categoria).toList();
      _categoryPlayers = list;
      if (list.isNotEmpty) {
        _categoryMin = list.map((p) => p.prezzo.toDouble()).reduce(min);
        _categoryMax = list.map((p) => p.prezzo.toDouble()).reduce(max);
      }
    }
    return _categoryPlayers!;
  }

  bool get _hasActiveFilters =>
      _selectedSesso != 'Tutti' || _selectedPriceRange != null;

  void _azzeraFiltri() {
    setState(() {
      _selectedSesso = 'Tutti';
      _selectedPriceRange = null;
    });
    _scrollToTop();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MarketBloc, MarketState>(
      builder: (context, state) {
        final draft = state.draft;
        final currentTargetCategory = state.currentCategoryIndex + 1;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Acquista giocatori'),
            actions: [
              TextButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.check_rounded),
                label: const Text('Fine'),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
          body: Column(
            children: [
              _buildCountersHeader(draft, currentTargetCategory),
              Expanded(
                child: ContentWidth(
                  child: Column(
                    children: [
                      _buildSearchRow(),
                      if (_hasActiveFilters && !_showFilters)
                        _buildActiveFiltersRow(),
                      Expanded(
                        child: _buildList(state, draft, currentTargetCategory),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCountersHeader(MarketDraft draft, int category) {
    final catCount = draft.getPlayersByCategory(category).length;
    final catMax = MarketDraft.categoryLimits[category] ?? 0;
    return CountersHeader(
      items: [
        (
          label: 'Categoria $category',
          value: '$catCount / $catMax',
          complete: catCount == catMax,
        ),
        (
          label: 'Rosa totale',
          value: '${draft.players.length} / ${MarketDraft.totalRosterSize}',
          complete: draft.players.length == MarketDraft.totalRosterSize,
        ),
      ],
      trailing: Semantics(
        label: 'Budget residuo: ${draft.remainingBudget} crediti',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Text(
              'Budget',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${draft.remainingBudget} CR',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchRow() {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cerca per nome…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Cancella ricerca',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                fillColor: AppColors.surfaceDim,
              ),
              onChanged: (value) =>
                  setState(() => _searchQuery = value.toLowerCase()),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton.filledTonal(
            icon: Icon(
              _showFilters
                  ? Icons.filter_list_off_rounded
                  : Icons.filter_list_rounded,
            ),
            style: IconButton.styleFrom(
              backgroundColor: _showFilters || _hasActiveFilters
                  ? AppColors.brandBlueSoft
                  : AppColors.surfaceDim,
              foregroundColor: _showFilters || _hasActiveFilters
                  ? AppColors.brandDark
                  : AppColors.textPrimary,
              minimumSize: const Size(
                AppLayout.minTouchTarget,
                AppLayout.minTouchTarget,
              ),
            ),
            onPressed: () => setState(() => _showFilters = !_showFilters),
            tooltip: _showFilters ? 'Nascondi filtri' : 'Mostra filtri',
          ),
        ],
      ),
    );
  }

  /// Riepilogo dei filtri attivi quando il pannello è chiuso: i filtri non
  /// devono mai agire "invisibili".
  Widget _buildActiveFiltersRow() {
    final range = _selectedPriceRange;
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (_selectedSesso != 'Tutti')
            InputChip(
              label: Text('Sesso: $_selectedSesso'),
              onDeleted: () => setState(() => _selectedSesso = 'Tutti'),
              deleteButtonTooltipMessage: 'Rimuovi filtro sesso',
            ),
          if (range != null)
            InputChip(
              label: Text(
                'Prezzo: ${range.start.round()}–${range.end.round()} CR',
              ),
              onDeleted: () => setState(() => _selectedPriceRange = null),
              deleteButtonTooltipMessage: 'Rimuovi filtro prezzo',
            ),
          TextButton(
            onPressed: _azzeraFiltri,
            child: const Text('Azzera filtri'),
          ),
        ],
      ),
    );
  }

  Widget _buildList(MarketState state, MarketDraft draft, int category) {
    final allPlayersInCategory = _playersInCategory(state.allPlayers, category);

    if (allPlayersInCategory.isEmpty) {
      return const EmptyState(
        icon: Icons.person_search_outlined,
        title: 'Nessun giocatore disponibile',
        message: 'In questa categoria non ci sono giocatori nel listino.',
      );
    }

    double dataMin = _categoryMin;
    double dataMax = _categoryMax;
    if (dataMin == dataMax) {
      dataMin = (dataMin - 5).clamp(1.0, 999.0);
      dataMax = (dataMax + 5).clamp(dataMin + 1.0, 999.0);
    }

    RangeValues currentRange =
        _selectedPriceRange ?? RangeValues(dataMin, dataMax);
    final safeStart = currentRange.start.clamp(dataMin, dataMax);
    final safeEnd = currentRange.end.clamp(safeStart, dataMax);
    currentRange = RangeValues(safeStart, safeEnd);

    final filteredPlayers = allPlayersInCategory.where((p) {
      final matchName = p.nome.toLowerCase().contains(_searchQuery);
      final matchSesso = _selectedSesso == 'Tutti' || p.sesso == _selectedSesso;
      final matchPrezzo =
          p.prezzo >= currentRange.start && p.prezzo <= currentRange.end;
      return matchName && matchSesso && matchPrezzo;
    }).toList();

    filteredPlayers.sort((a, b) {
      switch (_selectedSort) {
        case PlayerSort.prezzoDesc:
          return b.prezzo.compareTo(a.prezzo);
        case PlayerSort.prezzoAsc:
          return a.prezzo.compareTo(b.prezzo);
        case PlayerSort.nomeAsc:
          return a.nome.compareTo(b.nome);
        case PlayerSort.nomeDesc:
          return b.nome.compareTo(a.nome);
      }
    });

    return Column(
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          child: _showFilters
              ? _buildFiltersPanel(dataMin, dataMax, currentRange)
              : const SizedBox.shrink(),
        ),
        Expanded(
          child: filteredPlayers.isEmpty
              ? EmptyState(
                  icon: Icons.filter_alt_off_outlined,
                  title: 'Nessun risultato',
                  message:
                      'Nessun giocatore corrisponde a ricerca e filtri attivi.',
                  action: _hasActiveFilters
                      ? OutlinedButton(
                          onPressed: _azzeraFiltri,
                          child: const Text('Azzera filtri'),
                        )
                      : null,
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  itemCount: filteredPlayers.length,
                  itemBuilder: (context, index) {
                    final player = filteredPlayers[index];
                    return _buildPlayerRow(context, draft, player, category);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildPlayerRow(
    BuildContext context,
    MarketDraft draft,
    PlayerModel player,
    int category,
  ) {
    final isAlreadySelected = draft.players.any((p) => p.id == player.id);
    final isCategoryFull = draft.isCategoryComplete(category);
    final isBudgetInsufficient = draft.remainingBudget < player.prezzo;
    final isSelectable =
        !isAlreadySelected && !isBudgetInsufficient && !isCategoryFull;

    final String? disabledReason = isAlreadySelected
        ? null
        : isCategoryFull
        ? 'Categoria al completo'
        : isBudgetInsufficient
        ? 'Budget insufficiente'
        : null;

    void toggle() {
      final bloc = context.read<MarketBloc>();
      if (isAlreadySelected) {
        final exactDraftInstance = draft.players.firstWhere(
          (p) => p.id == player.id,
        );
        bloc.add(RemovePlayer(exactDraftInstance));
      } else if (isSelectable) {
        bloc.add(AddPlayer(player));
      }
    }

    return PlayerTile(
      player: player,
      selected: isAlreadySelected,
      disabledReason: disabledReason,
      showPrice: true,
      showAverage: true,
      onTap: (isSelectable || isAlreadySelected) ? toggle : null,
      trailing: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.sm),
          child: isAlreadySelected
              ? IconButton(
                  icon: const Icon(
                    Icons.remove_circle_outline_rounded,
                    color: AppColors.error,
                    size: 26,
                  ),
                  tooltip: 'Rimuovi dalla rosa',
                  onPressed: toggle,
                )
              : isSelectable
              ? IconButton(
                  icon: const Icon(
                    Icons.add_circle_outline_rounded,
                    color: AppColors.brandBlue,
                    size: 26,
                  ),
                  tooltip: 'Aggiungi alla rosa',
                  onPressed: toggle,
                )
              : Icon(
                  isBudgetInsufficient
                      ? Icons.money_off_rounded
                      : Icons.block_rounded,
                  color: AppColors.textDisabled,
                  size: 24,
                ),
        ),
      ],
    );
  }

  Widget _buildFiltersPanel(
    double dataMin,
    double dataMax,
    RangeValues currentRange,
  ) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Filtri',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (_hasActiveFilters)
                TextButton(
                  onPressed: _azzeraFiltri,
                  child: const Text('Azzera'),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('Sesso', style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final value in const ['Tutti', 'M', 'F'])
                ChoiceChip(
                  label: Text(value),
                  selected: _selectedSesso == value,
                  onSelected: (_) {
                    setState(() => _selectedSesso = value);
                    _scrollToTop();
                  },
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Fascia di prezzo',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          Row(
            children: [
              SizedBox(
                width: 56,
                child: Text(
                  '${currentRange.start.round()} CR',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandDark,
                    fontSize: 13,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Expanded(
                child: RangeSlider(
                  values: currentRange,
                  min: dataMin,
                  max: dataMax,
                  divisions: max(1, (dataMax - dataMin).toInt()),
                  labels: RangeLabels(
                    '${currentRange.start.round()}',
                    '${currentRange.end.round()}',
                  ),
                  onChanged: (val) => setState(() => _selectedPriceRange = val),
                  onChangeEnd: (val) => _scrollToTop(),
                ),
              ),
              SizedBox(
                width: 56,
                child: Text(
                  '${currentRange.end.round()} CR',
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandDark,
                    fontSize: 13,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Ordina per', style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final sort in PlayerSort.values)
                ChoiceChip(
                  label: Text(sort.label),
                  selected: _selectedSort == sort,
                  onSelected: (selected) {
                    if (selected) setState(() => _selectedSort = sort);
                    _scrollToTop();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
