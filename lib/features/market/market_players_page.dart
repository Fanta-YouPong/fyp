import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/models/player_model.dart';
import '../../core/widgets/dismiss_keyboard.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/player_row_card.dart';
import '../../core/widgets/player_detail_sheet.dart';
import '../../core/theme/score_colors.dart';
import 'bloc/market_bloc.dart';
import 'bloc/market_event.dart';
import 'bloc/market_state.dart';
import 'models/market_draft.dart';
import 'widgets/crediti_widgets.dart';

enum PlayerSort { prezzoDesc, prezzoAsc, mediaDesc, nomeAsc, nomeDesc }

/// Badge compatto della media voti VIVA (`stats.media`): colore della scala
/// punteggi FYP + presenze a voto; "—" grigio per chi non ha ancora voti.
/// Riusato dalla pagina acquisti e dal listino in consultazione.
/// Media viva dell'atleta con il numero di presenze che la contestualizza.
///
/// Tre cose cambiate:
/// - il numero si scrive **all'italiana** (`6,2`), non `6.2`;
/// - i tre ruoli di colore arrivano dai token (`votePill`) invece che dalla
///   tinta con un'opacita' calcolata, che sulle fasce chiare non regge il
///   contrasto AA;
/// - la cifra e' in **Archivo tabulare**: in una colonna di medie le cifre
///   ballavano fra le righe.
///
/// Resta un chip e non una `VoteBadge`: la pastiglia del voto dice UN voto, qui
/// si dice una media insieme al numero di partite su cui e' calcolata — che
/// senza le presenze sarebbe un numero senza peso.
class MediaBadge extends StatelessWidget {
  const MediaBadge({super.key, required this.player});

  final PlayerModel player;

  @override
  Widget build(BuildContext context) {
    final media = player.media;
    // Le soglie restano in `scoreColor()`: qui si prende la tinta gia' decisa.
    final tinta = scoreColor(media);
    final pastiglia = AppColors.votePill(tinta);
    final valore = media == null
        ? 'S.V.'
        : media.toStringAsFixed(1).replaceAll('.', ',');
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: pastiglia.fondo,
        borderRadius: BorderRadius.circular(AppRadius.xs),
        border: Border.all(color: tinta),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            valore,
            style: AppNumeric.delta.copyWith(
              fontSize: 12,
              color: pastiglia.inchiostro,
            ),
          ),
          if (media != null) ...[
            const SizedBox(width: AppSpacing.xs),
            Text(
              '· ${player.presenzeAVoto}',
              style: AppNumeric.delta.copyWith(
                fontSize: 11,
                color: pastiglia.inchiostro,
              ),
            ),
          ],
        ],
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
  final _nestedKey = GlobalKey<NestedScrollViewState>();
  final TextEditingController _searchController = TextEditingController();

  /// Nasconde i giocatori già nella rosa in composizione.
  bool _hideInRoster = false;

  /// Azzera TUTTI i filtri (pulsante "Azzera" della barra chips e dello
  /// stato vuoto). L'ordinamento resta: non è un filtro.
  void _azzeraFiltri() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _selectedSesso = 'Tutti';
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
          body: Column(
            children: [
              // Testata del design system: il titolo dice cosa si sta
              // facendo, il sottotitolo PER QUALE categoria — che qui e' il
              // vincolo. Il budget residuo non e' piu' un'azione dell'AppBar:
              // e' un dato, e sta nella fascia dei contatori insieme agli
              // altri.
              PageHeader(
                leading: IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Chiudi',
                  onPressed: () => Navigator.pop(context),
                ),
                title: 'Scegli un atleta',
                subtitle: '$currentTargetCategoryª categoria · dal listino',
                trailing: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Fine'),
                ),
              ),
              // Contatori e ricerca SCORRONO con l'elenco: col testo al
              // 200% occupavano da soli tutta l'altezza sotto la testata e
              // all'elenco restavano 3 pt (stesso guasto della Mercato,
              // segnalato il 13/10/2026). La testata con «Chiudi» e «Fine»
              // resta fissa: e' l'uscita.
              Expanded(
                child: NestedScrollView(
                  key: _nestedKey,
                  headerSliverBuilder: (context, _) => [
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          _buildCountersHeader(
                            context,
                            draft,
                            currentTargetCategory,
                            state.minRequiredBudget,
                          ),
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
                                    onChanged: (value) => setState(
                                      () => _searchQuery = value.toLowerCase(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  decoration: BoxDecoration(
                                    color: _showFilters
                                        ? AppColors.brandBlue.withValues(
                                            alpha: 0.1,
                                          )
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
                                    onPressed: () => setState(
                                      () => _showFilters = !_showFilters,
                                    ),
                                    tooltip: 'Mostra/Nascondi Filtri',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  body: Builder(
                    builder: (context) {
                      // FIX 2: Otteniamo i giocatori in memoria dal BLoC invece che da Firestore
                      final allPlayersInCategory = _playersInCategory(
                        state.allPlayers,
                        currentTargetCategory,
                      );

                      // Il listino sta ancora arrivando: uno scheletro, non la
                      // frase «nessun giocatore disponibile». Quella frase è un
                      // FATTO, e mentre si sta ancora leggendo non è ancora
                      // vero: chi apriva il foglietto sulla rete lenta leggeva
                      // che la categoria era vuota, e solo dopo vedeva comparire
                      // i giocatori.
                      //
                      // Ricerca, filtri e contatori sopra restano al loro posto:
                      // non dipendono da questa lettura, e toglierli per poi
                      // rimetterli farebbe saltare la pagina.
                      if (allPlayersInCategory.isEmpty) {
                        if (state.status == MarketStatus.loading) {
                          return const SkeletonList(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.md,
                            ),
                          );
                        }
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
                      double safeEnd = currentRange.end.clamp(
                        safeStart,
                        dataMax,
                      );
                      currentRange = RangeValues(safeStart, safeEnd);

                      final inRosaIds = draft.players.map((p) => p.id).toSet();
                      var filteredPlayers = allPlayersInCategory.where((p) {
                        final matchName = p.nome.toLowerCase().contains(
                          _searchQuery,
                        );
                        final matchSesso =
                            _selectedSesso == 'Tutti' ||
                            p.sesso == _selectedSesso;
                        final matchPrezzo =
                            p.prezzo >= currentRange.start &&
                            p.prezzo <= currentRange.end;
                        final matchRosa =
                            !_hideInRoster || !inRosaIds.contains(p.id);
                        return matchName &&
                            matchSesso &&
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

                      // Pannello dei filtri e filtri attivi SCORRONO con l'elenco.
                      // Erano blocchi fissi in una `Column` sopra un
                      // `Expanded`: col testo grande e il pannello aperto
                      // occupavano tutta l'altezza e l'elenco restava alto zero
                      // (stesso guasto della Mercato, segnalato il 13/10/2026).
                      return CustomScrollView(
                        // Controller interno del `NestedScrollView`: scorrere
                        // l'elenco fa uscire prima contatori e ricerca.
                        primary: true,
                        slivers: [
                          SliverToBoxAdapter(
                            child: AnimatedSize(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 300),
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
                          ),
                          SliverToBoxAdapter(
                            child: _buildActiveFiltersBar(
                              rangeAttivo,
                              currentRange,
                            ),
                          ),
                          if (filteredPlayers.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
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
                            SliverList.builder(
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

                                // OGNI DIVIETO PORTA IL SUO MOTIVO.
                                //
                                // Prima la riga non acquistabile era resa con
                                // `Opacity(0.4)` e un'icona: un rifiuto muto, e
                                // per giunta con il nome reso illeggibile
                                // insieme al resto. Ora la riga dice se il
                                // problema sono i crediti o la quota gia'
                                // piena — due situazioni diverse, con due
                                // rimedi diversi.
                                final motivo = isCardActive
                                    ? null
                                    : isCategoryFull
                                    ? '$currentTargetCategoryª categoria già '
                                          'completa'
                                    : 'Ti mancano '
                                          '${player.prezzo - draft.remainingBudget} '
                                          'CR per prenderlo';

                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppLayout.pagePadding,
                                    0,
                                    AppLayout.pagePadding,
                                    AppSpacing.sm,
                                  ),
                                  child: PlayerRowCard(
                                    name: player.nome,
                                    // Niente media: mentre si compone la rosa
                                    // la scelta deve reggersi su categoria,
                                    // genere e prezzo, non sul rendimento
                                    // passato. La media resta nel riepilogo
                                    // della Rosa e nel listino.
                                    //
                                    // Il prezzo non sta piu' nella riga di
                                    // contesto: e' il dato che decide la
                                    // scelta, e ha la sua pastiglia a destra.
                                    meta:
                                        '${player.categoria}ª · '
                                        '${player.sesso}',
                                    reason: motivo,
                                    categoria: player.categoria,
                                    fascia: player.fascia,
                                    avatarUrl: player.avatarUrl,
                                    state: isAlreadySelected
                                        ? PlayerRowState.scelto
                                        : isCardActive
                                        ? PlayerRowState.normale
                                        : PlayerRowState.bloccato,
                                    // Il tap apre la scheda: l'azione di
                                    // acquisto vive in coda e ha il suo
                                    // onPressed, quindi non si sovrappongono.
                                    onTap: () =>
                                        showPlayerDetailSheet(context, player),
                                    trailing: [
                                      PrezzoCrediti(
                                        prezzo: player.prezzo,
                                        // Gia' in rosa il prezzo e' speso:
                                        // non e' ne' alla portata ne' fuori.
                                        stato: isAlreadySelected
                                            ? PrezzoStato.giaInRosa
                                            : isBudgetInsufficient
                                            ? PrezzoStato.fuoriPortata
                                            : PrezzoStato.allaPortata,
                                      ),
                                      AbsorbPointer(
                                        absorbing: !isCardActive,
                                        child: _buildTrailingAction(
                                          context,
                                          player,
                                          isAlreadySelected,
                                          isCategoryFull,
                                          isBudgetInsufficient,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                        ],
                      );
                    },
                  ),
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
    _searchController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    final elenco = _nestedKey.currentState?.innerController;
    if (elenco != null && elenco.hasClients) {
      if (MediaQuery.disableAnimationsOf(context)) {
        elenco.jumpTo(0);
        return;
      }
      elenco.animateTo(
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
    // `Material` e non `Container` colorato: lo `SwitchListTile` dipinge
    // fondo e ripple sul `Material` piu' vicino, e un `ColoredBox` in mezzo
    // li nascondeva (asserzione di `ListTile` in debug).
    return Material(
      color: Colors.white,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(height: 1),
            const SizedBox(height: 12),
            // `Wrap`, non `Row`: col testo grande i tre bottoni vanno a capo
            // invece di uscire dallo schermo.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Text(
                    'Sesso:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                _buildGenderButton('Tutti', AppColors.textSecondary),
                _buildGenderButton('M', AppColors.genderM),
                _buildGenderButton('F', AppColors.genderF),
              ],
            ),
            // Niente filtro per fascia: categoria, genere e prezzo bastano a
            // restringere, e la fascia si legge sulla pastiglia di ogni riga.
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
        () => setState(() => _selectedSesso = 'Tutti'),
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
          // Se il draft non contiene piu' quell'id, si rimuove comunque il
          // giocatore della riga: togliere qualcosa di gia' assente e' un
          // no-op, far cadere la pagina no.
          final istanzaDraft = draft.istanzaDi(player.id) ?? player;
          context.read<MarketBloc>().add(RemovePlayer(istanzaDraft));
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
        setState(() => _selectedSesso = value);
        _scrollToTop();
      },
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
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

  /// Contatori sulla **superficie di comando**: crediti, categoria, rosa.
  ///
  /// I CREDITI comandano: sono l'unica quota che cambia a ogni scelta e
  /// l'unica che, finita male, rende la rosa incompletabile. Per questo hanno
  /// una riga tutta loro con la cifra piu' grande della pagina, e il colore
  /// dice se bastano per gli slot ancora vuoti. Categoria e rosa restano
  /// sotto, piu' piccole.
  ///
  /// Il navy e' `brandDark`, i numeri in Archivo tabulare: senza, le cifre
  /// ballavano a ogni acquisto.
  Widget _buildCountersHeader(
    BuildContext context,
    MarketDraft draft,
    int category,
    int minimoNecessario,
  ) {
    final catCount = draft.getPlayersByCategory(category).length;
    final catMax = MarketDraft.categoryLimits[category] ?? 0;
    final totalCount = draft.players.length;
    final totalMax = MarketDraft.totalRosterSize;

    return ColoredBox(
      color: AppColors.brandDark,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CreditiResidui(
              residui: draft.remainingBudget,
              minimoNecessario: draft.isRosterComplete ? 0 : minimoNecessario,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              spacing: AppSpacing.sm,
              children: [
                _buildCounterItem(
                  context,
                  '$categoryª categoria',
                  '$catCount',
                  '/ $catMax',
                  catCount == catMax,
                ),
                _buildCounterItem(
                  context,
                  'Rosa',
                  '$totalCount',
                  '/ $totalMax',
                  totalCount == totalMax,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCounterItem(
    BuildContext context,
    String label,
    String valore,
    String quota,
    bool isComplete,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          // Bianco velato: l'unica trasparenza ammessa sul navy.
          color: AppColors.onBrandVeil,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.onBrandMuted,
                    ),
                  ),
                ),
                if (isComplete)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: AppColors.successBright,
                  ),
              ],
            ),
            const SizedBox(height: 2),
            // Cifra e quota sulla stessa riga: sono contatori secondari, e
            // l'altezza risparmiata va all'elenco degli atleti.
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  valore,
                  style: AppNumeric.price.copyWith(
                    fontSize: 18,
                    color: isComplete ? AppColors.successBright : Colors.white,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    quota,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.onBrandFaint,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
