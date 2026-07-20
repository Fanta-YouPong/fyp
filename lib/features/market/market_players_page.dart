import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/models/player_model.dart';
import '../../core/services/fascia_config.dart';
import '../../core/widgets/dismiss_keyboard.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/player_detail_sheet.dart';
import '../../core/theme/score_colors.dart';
import 'bloc/market_bloc.dart';
import 'bloc/market_event.dart';
import 'bloc/market_state.dart';
import 'models/market_draft.dart';

enum PlayerSort { prezzoDesc, prezzoAsc, mediaDesc, nomeAsc, nomeDesc }

/// Badge compatto della media voti VIVA (`stats.media`): colore della scala
/// punteggi FYP + presenze a voto; "—" grigio per chi non ha ancora voti.
/// Riusato dalla pagina acquisti e dal listino in consultazione.
class MediaBadge extends StatelessWidget {
  const MediaBadge({super.key, required this.player});

  final PlayerModel player;

  @override
  Widget build(BuildContext context) {
    final media = player.media;
    final colore = scoreColor(media);
    final testo = media == null
        ? 'media S.V.'
        : 'media ${media.toStringAsFixed(1)} · ${player.presenzeAVoto} pres.';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        testo,
        style: TextStyle(
          color: colore,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }
}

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

  /// Fascia selezionata (dipende dal sesso: chips visibili solo a sesso
  /// scelto; il cambio sesso la azzera).
  String? _selectedFascia;

  /// Nasconde i giocatori già nella rosa in composizione.
  bool _hideInRoster = false;

  /// Azzera TUTTI i filtri (pulsante "Azzera" della barra chips e dello
  /// stato vuoto). L'ordinamento resta: non è un filtro.
  void _azzeraFiltri() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _selectedSesso = 'Tutti';
      _selectedFascia = null;
      _selectedPriceRange = null;
      _hideInRoster = false;
    });
    _scrollToTop();
  }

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

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MarketBloc, MarketState>(
      builder: (context, state) {
        final draft = state.draft;
        final currentTargetCategory = state.currentCategoryIndex + 1;

        return Scaffold(
          appBar: AppBar(
            iconTheme: const IconThemeData(color: AppColors.textPrimary),
            title: const Text(
              'Acquista',
              style: TextStyle(
                color: AppColors.brandBlue,
                fontWeight: FontWeight.w900,
              ),
            ),
            actions: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text(
                    '${draft.remainingBudget} CR',
                    style: const TextStyle(
                      color: AppColors.selected,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.check_rounded),
                label: const Text(
                  'Fine',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.brandBlue,
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Column(
            children: [
              _buildCountersHeader(draft, currentTargetCategory),
              Container(
                color: AppColors.surface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 8.0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        // La ricerca filtra già a ogni carattere: "Cerca" non
                        // ha altro da fare che togliersi di mezzo e mostrare i
                        // risultati.
                        onSubmitted: (_) => chiudiTastiera(),
                        decoration: InputDecoration(
                          hintText: 'Cerca per nome...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.brandBlue,
                          ),
                          filled: true,
                          fillColor: AppColors.surfaceDim,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                        onChanged: (value) =>
                            setState(() => _searchQuery = value.toLowerCase()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: _showFilters
                            ? AppColors.brandBlue.withValues(alpha: 0.1)
                            : AppColors.surfaceDim,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: IconButton(
                        icon: Icon(
                          _showFilters
                              ? Icons.filter_list_off_rounded
                              : Icons.filter_list_rounded,
                          color: _showFilters
                              ? AppColors.brandBlue
                              : AppColors.textPrimary,
                        ),
                        onPressed: () =>
                            setState(() => _showFilters = !_showFilters),
                        tooltip: 'Mostra/Nascondi Filtri',
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Builder(
                  builder: (context) {
                    // FIX 2: Otteniamo i giocatori in memoria dal BLoC invece che da Firestore
                    final allPlayersInCategory = _playersInCategory(
                      state.allPlayers,
                      currentTargetCategory,
                    );

                    if (allPlayersInCategory.isEmpty) {
                      return const Center(
                        child: Text(
                          'Nessun giocatore disponibile in questa categoria.',
                        ),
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
                    double safeStart = currentRange.start.clamp(
                      dataMin,
                      dataMax,
                    );
                    double safeEnd = currentRange.end.clamp(safeStart, dataMax);
                    currentRange = RangeValues(safeStart, safeEnd);

                    final inRosaIds = draft.players.map((p) => p.id).toSet();
                    var filteredPlayers = allPlayersInCategory.where((p) {
                      final matchName = p.nome.toLowerCase().contains(
                        _searchQuery,
                      );
                      final matchSesso =
                          _selectedSesso == 'Tutti' ||
                          p.sesso == _selectedSesso;
                      final matchFascia =
                          _selectedFascia == null ||
                          p.fascia == _selectedFascia;
                      final matchPrezzo =
                          p.prezzo >= currentRange.start &&
                          p.prezzo <= currentRange.end;
                      final matchRosa =
                          !_hideInRoster || !inRosaIds.contains(p.id);
                      return matchName &&
                          matchSesso &&
                          matchFascia &&
                          matchPrezzo &&
                          matchRosa;
                    }).toList();

                    filteredPlayers.sort((a, b) {
                      switch (_selectedSort) {
                        case PlayerSort.prezzoDesc:
                          return b.prezzo.compareTo(a.prezzo);
                        case PlayerSort.prezzoAsc:
                          return a.prezzo.compareTo(b.prezzo);
                        // Media viva desc; i senza-voto (null) in coda.
                        case PlayerSort.mediaDesc:
                          return (b.media ?? -1).compareTo(a.media ?? -1);
                        case PlayerSort.nomeAsc:
                          return a.nome.compareTo(b.nome);
                        case PlayerSort.nomeDesc:
                          return b.nome.compareTo(a.nome);
                      }
                    });

                    final rangeAttivo =
                        _selectedPriceRange != null &&
                        (currentRange.start > dataMin ||
                            currentRange.end < dataMax);

                    return Column(
                      children: [
                        AnimatedSize(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                          child: _showFilters
                              ? _buildFiltersPanel(
                                  dataMin,
                                  dataMax,
                                  currentRange,
                                  currentTargetCategory,
                                )
                              : const SizedBox.shrink(),
                        ),
                        _buildActiveFiltersBar(rangeAttivo, currentRange),
                        if (filteredPlayers.isEmpty)
                          Expanded(
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: 42,
                                    color: AppColors.textDisabled,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Nessun giocatore con questi filtri.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _azzeraFiltri,
                                    child: const Text('Azzera filtri'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: ListView.builder(
                              controller: _scrollController,
                              itemCount: filteredPlayers.length,
                              itemBuilder: (context, index) {
                                final player = filteredPlayers[index];
                                final isAlreadySelected = draft.players.any(
                                  (p) => p.id == player.id,
                                );
                                final isBudgetInsufficient =
                                    draft.remainingBudget < player.prezzo;
                                final isCategoryFull = draft.isCategoryComplete(
                                  currentTargetCategory,
                                );
                                final isSelectable =
                                    !isAlreadySelected &&
                                    !isBudgetInsufficient &&
                                    !isCategoryFull;

                                final isCardActive =
                                    isSelectable || isAlreadySelected;

                                return Opacity(
                                  opacity: isCardActive ? 1.0 : 0.4,
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 4,
                                    ),
                                    // Il colore sta sul Material e non qui:
                                    // rendendo tappabile il ListTile, l'ink
                                    // splash dipinge sul Material piu' vicino,
                                    // e uno sfondo sul Container lo coprirebbe.
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isAlreadySelected
                                            ? AppColors.selected.withValues(
                                                alpha: 0.4,
                                              )
                                            : AppColors.border,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Material(
                                      color: isAlreadySelected
                                          ? AppColors.selectedSoft
                                          : AppColors.surface,
                                      child: ListTile(
                                        // Il tap apre la scheda: l'azione di
                                        // acquisto vive nel trailing e ha il suo
                                        // onPressed, quindi non si sovrappongono.
                                        onTap: () => showPlayerDetailSheet(
                                          context,
                                          player,
                                        ),
                                        leading: CircleAvatar(
                                          backgroundImage:
                                              player.avatarUrl.trim().isEmpty
                                              ? null
                                              : NetworkImage(player.avatarUrl),
                                          child: player.avatarUrl.trim().isEmpty
                                              ? const Icon(
                                                  Icons.person_outline_rounded,
                                                )
                                              : null,
                                        ),
                                        title: Text(
                                          player.nome,
                                          style: TextStyle(
                                            color: isSelectable
                                                ? AppColors.textPrimary
                                                : AppColors.textSecondary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        // Gerarchia (audit M1): categoria/sesso/
                                        // fascia, poi prezzo + media viva.
                                        isThreeLine: true,
                                        subtitle: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${player.categoria}ª ${player.sesso}'
                                              '${player.fascia != null ? ' · fascia ${player.fascia}' : ''}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: isSelectable
                                                    ? AppColors.textSecondary
                                                    : AppColors.textSecondary,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              children: [
                                                Text(
                                                  '${player.prezzo} CR',
                                                  style: const TextStyle(
                                                    color: AppColors.warning,
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                MediaBadge(player: player),
                                              ],
                                            ),
                                          ],
                                        ),
                                        trailing: AbsorbPointer(
                                          absorbing: !isCardActive,
                                          child: _buildTrailingAction(
                                            context,
                                            player,
                                            isAlreadySelected,
                                            isCategoryFull,
                                            isBudgetInsufficient,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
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
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Widget _buildFiltersPanel(
    double dataMin,
    double dataMax,
    RangeValues currentRange,
    int categoria,
  ) {
    // Fasce della categoria corrente per il sesso scelto (le fasce sono
    // PER SESSO: chips visibili solo dopo aver scelto M o F).
    final fasce = _selectedSesso == 'Tutti'
        ? const <FasciaDef>[]
        : fasceUfficiali
              .tabellaFor(_selectedSesso)
              .where((f) => f.categoria == categoria)
              .toList();
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text(
                'Sesso:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              _buildGenderButton('Tutti', AppColors.textSecondary),
              const SizedBox(width: 8),
              _buildGenderButton('M', AppColors.genderM),
              const SizedBox(width: 8),
              _buildGenderButton('F', AppColors.genderF),
            ],
          ),
          if (fasce.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Fascia:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in fasce)
                  ChoiceChip(
                    label: Text(f.label),
                    selected: _selectedFascia == f.label,
                    onSelected: (sel) {
                      setState(() => _selectedFascia = sel ? f.label : null);
                      _scrollToTop();
                    },
                    selectedColor: AppColors.brandBlue.withValues(alpha: 0.15),
                    backgroundColor: AppColors.surfaceDim,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          // Nasconde chi è già nella rosa in composizione.
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text(
              'Nascondi già in rosa',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
                fontSize: 14,
              ),
            ),
            value: _hideInRoster,
            activeThumbColor: AppColors.brandBlue,
            onChanged: (v) {
              setState(() => _hideInRoster = v);
              _scrollToTop();
            },
          ),
          const Text(
            'Fascia di Prezzo:',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
            ),
          ),
          Row(
            children: [
              Text(
                '${currentRange.start.round()} CR',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.brandBlue,
                ),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppColors.brandBlue,
                    inactiveTrackColor: AppColors.brandBlue.withValues(
                      alpha: 0.1,
                    ),
                    thumbColor: AppColors.brandBlue,
                    overlayColor: AppColors.brandBlue.withValues(alpha: 0.2),
                    trackHeight: 4.0,
                  ),
                  child: RangeSlider(
                    values: currentRange,
                    min: dataMin,
                    max: dataMax,
                    divisions: max(1, (dataMax - dataMin).toInt()),
                    onChanged: (val) =>
                        setState(() => _selectedPriceRange = val),
                    onChangeEnd: (val) => _scrollToTop(),
                  ),
                ),
              ),
              Text(
                '${currentRange.end.round()} CR',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.brandBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Ordina per:',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8.0,
            runSpacing: 8.0,
            children: [
              _buildSortChip('Prezzo ↓', PlayerSort.prezzoDesc),
              _buildSortChip('Prezzo ↑', PlayerSort.prezzoAsc),
              _buildSortChip('Media ↓', PlayerSort.mediaDesc),
              _buildSortChip('A - Z', PlayerSort.nomeAsc),
              _buildSortChip('Z - A', PlayerSort.nomeDesc),
            ],
          ),
        ],
      ),
    );
  }

  /// Barra dei FILTRI ATTIVI (audit M1): un chip per filtro con la sua ×
  /// e il pulsante "Azzera" per toglierli tutti. Visibile solo quando
  /// almeno un filtro è attivo, così i filtri applicati non restano mai
  /// invisibili a pannello chiuso.
  Widget _buildActiveFiltersBar(bool rangeAttivo, RangeValues range) {
    final chips = <Widget>[];
    void aggiungi(String label, VoidCallback rimuovi) {
      chips.add(
        InputChip(
          label: Text(label, style: const TextStyle(fontSize: 12)),
          onDeleted: () {
            rimuovi();
            _scrollToTop();
          },
          deleteIconColor: AppColors.textSecondary,
          backgroundColor: AppColors.brandBlue.withValues(alpha: 0.08),
          side: BorderSide.none,
          visualDensity: VisualDensity.compact,
        ),
      );
    }

    if (_searchQuery.isNotEmpty) {
      aggiungi(
        '"$_searchQuery"',
        () => setState(() {
          _searchQuery = '';
          _searchController.clear();
        }),
      );
    }
    if (_selectedSesso != 'Tutti') {
      aggiungi(
        'Sesso: $_selectedSesso',
        () => setState(() {
          _selectedSesso = 'Tutti';
          _selectedFascia = null; // la fascia dipende dal sesso
        }),
      );
    }
    if (_selectedFascia != null) {
      aggiungi(
        'Fascia $_selectedFascia',
        () => setState(() => _selectedFascia = null),
      );
    }
    if (rangeAttivo) {
      aggiungi(
        '${range.start.round()}–${range.end.round()} CR',
        () => setState(() => _selectedPriceRange = null),
      );
    }
    if (_hideInRoster) {
      aggiungi(
        'Senza già in rosa',
        () => setState(() => _hideInRoster = false),
      );
    }

    if (chips.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
      child: Row(
        children: [
          Expanded(child: Wrap(spacing: 6, runSpacing: 4, children: chips)),
          TextButton(
            onPressed: _azzeraFiltri,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: AppColors.error,
            ),
            child: const Text(
              'Azzera',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSortChip(String label, PlayerSort sortType) {
    final isSelected = _selectedSort == sortType;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (bool selected) {
        if (selected) setState(() => _selectedSort = sortType);
        _scrollToTop();
      },
      selectedColor: AppColors.brandBlue.withValues(alpha: 0.15),
      backgroundColor: AppColors.surfaceDim,
      side: BorderSide(
        color: isSelected ? AppColors.brandBlue : Colors.transparent,
      ),
      labelStyle: TextStyle(
        color: isSelected ? AppColors.brandBlue : AppColors.textPrimary,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }

  Widget _buildTrailingAction(
    BuildContext context,
    PlayerModel player,
    bool isAlreadySelected,
    bool isCategoryFull,
    bool isBudgetInsufficient,
  ) {
    final draft = context.read<MarketBloc>().state.draft;

    if (isAlreadySelected) {
      return IconButton(
        icon: const Icon(
          Icons.remove_circle_outline,
          color: AppColors.error,
          size: 28,
        ),
        onPressed: () {
          final exactDraftInstance = draft.players.firstWhere(
            (p) => p.id == player.id,
          );
          context.read<MarketBloc>().add(RemovePlayer(exactDraftInstance));
        },
        tooltip: 'Rimuovi dal roster',
      );
    }

    if (isCategoryFull) {
      return const Icon(Icons.block_rounded, color: AppColors.error, size: 28);
    }
    if (isBudgetInsufficient) {
      return const Icon(
        Icons.money_off_rounded,
        color: AppColors.error,
        size: 28,
      );
    }

    return IconButton(
      icon: const Icon(
        Icons.add_circle_rounded,
        color: AppColors.brandBlue,
        size: 28,
      ),
      onPressed: () {
        context.read<MarketBloc>().add(AddPlayer(player));
      },
    );
  }

  Widget _buildGenderButton(String value, Color baseColor) {
    final isSelected = _selectedSesso == value;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedSesso = value;
          _selectedFascia = null; // le fasce sono per sesso: reset
        });
        _scrollToTop();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? baseColor : baseColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? baseColor : Colors.transparent,
          ),
        ),
        child: Text(
          value,
          style: TextStyle(
            color: isSelected ? Colors.white : baseColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildCountersHeader(var draft, int category) {
    final catCount = draft.getPlayersByCategory(category).length;
    final catMax = MarketDraft.categoryLimits[category] ?? 0;
    final totalCount = draft.players.length;
    final totalMax = MarketDraft.totalRosterSize;

    return Container(
      color: AppColors.brandBlue,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildCounterItem(
            'Cat. $category',
            '$catCount / $catMax',
            catCount == catMax,
          ),
          Container(
            width: 1,
            height: 30,
            color: Colors.white.withValues(alpha: 0.3),
          ),
          _buildCounterItem(
            'Roster Totale',
            '$totalCount / $totalMax',
            totalCount == totalMax,
          ),
        ],
      ),
    );
  }

  Widget _buildCounterItem(String label, String value, bool isComplete) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: isComplete ? AppColors.gold : Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
