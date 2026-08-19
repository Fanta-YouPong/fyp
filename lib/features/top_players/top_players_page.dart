import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/utils/error_messages.dart';
import '../../core/models/fantagiornata_model.dart';
import '../../core/widgets/app_filter_chip.dart';
import '../../core/widgets/dismiss_keyboard.dart';
import '../../core/services/fascia_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/score_colors.dart';
import 'bloc/top_players_bloc.dart';
import 'models/top_player_row.dart';
import 'services/top_players_repository.dart';

/// Pagina "MIGLIORI GIOCATORI" (piano v3 §12), raggiungibile da Home e
/// Classifica. Default: Migliori dell'ultima giornata pubblicata.
/// Chip condizionali: sulle giornate precedenti resta SOLO la
/// classifica di giornata (le altre chip sono nascoste).
class TopPlayersPage extends StatelessWidget {
  const TopPlayersPage({super.key, this.repository});

  final TopPlayersRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          TopPlayersBloc(repository ?? TopPlayersRepository())
            ..add(TopPlayersStarted()),
      child: const _TopPlayersView(),
    );
  }
}

class _TopPlayersView extends StatefulWidget {
  const _TopPlayersView();

  @override
  State<_TopPlayersView> createState() => _TopPlayersViewState();
}

class _TopPlayersViewState extends State<_TopPlayersView> {
  final _scroll = ScrollController();
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        context.read<TopPlayersBloc>().add(NextPageRequested());
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearch(String testo) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final bloc = context.read<TopPlayersBloc>();
      bloc.add(FiltersChanged(bloc.state.filters.copyWith(search: testo)));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: const Text(
          'Migliori giocatori',
          style: TextStyle(
            color: AppColors.brandBlue,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: BlocBuilder<TopPlayersBloc, TopPlayersState>(
        builder: (context, state) {
          if (state.status == TopStatus.initial ||
              (state.status == TopStatus.loading && state.giornate.isEmpty)) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.brandBlue),
            );
          }
          if (state.giornate.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Nessuna giornata pubblicata finora.\nLe classifiche dei '
                  'giocatori compariranno dopo la prima giornata.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return LayoutBuilder(
            builder: (context, constraints) {
              return Column(
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight * 0.6,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _selettoreGiornata(context, state),
                          _chips(context, state),
                          _SortingCriterion(
                            chip: state.chip,
                            hasSearch: state.filters.hasSearch,
                          ),
                          _ricerca(),
                          _barraFiltri(context, state),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(child: _lista(context, state)),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _selettoreGiornata(BuildContext context, TopPlayersState state) {
    String label(FantagiornataModel g) {
      final d = g.dataInizio;
      final data = d == null
          ? ''
          : ' · ${d.day.toString().padLeft(2, '0')}/'
                '${d.month.toString().padLeft(2, '0')}';
      return 'G${g.numero}$data';
    }

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          for (final g in state.giornate)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(
                  label(g) + (g.id == state.ultimaGid ? ' (ultima)' : ''),
                ),
                selected: state.selectedGid == g.id,
                onSelected: (_) =>
                    context.read<TopPlayersBloc>().add(GiornataChanged(g.id)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chips(BuildContext context, TopPlayersState state) {
    final voci = <(TopChip, String)>[
      (TopChip.giornata, 'Migliori della giornata'),
      // Le altre chip valgono solo per l'ULTIMA giornata pubblicata:
      // sulle precedenti vengono NASCOSTE (non disabilitate).
      if (state.tutteLeChip) ...[
        (TopChip.acquistati, 'Più acquistati'),
        (TopChip.schierati, 'Più schierati'),
        (TopChip.media, 'Migliore media totale'),
      ],
    ];
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          for (final (chip, label) in voci)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(label),
                selected: state.chip == chip,
                selectedColor: AppColors.brandBlue.withValues(alpha: 0.15),
                onSelected: (_) =>
                    context.read<TopPlayersBloc>().add(ChipChanged(chip)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _ricerca() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: TextField(
        controller: _searchCtrl,
        onChanged: _onSearch,
        textInputAction: TextInputAction.search,
        // La ricerca filtra già a ogni carattere: "Cerca" non ha altro da fare
        // che togliersi di mezzo e mostrare i risultati.
        onSubmitted: (_) => chiudiTastiera(),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: 'Cerca per nome (min 2 lettere)…',
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.border),
          ),
          suffixIcon: _searchCtrl.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchCtrl.clear();
                    _onSearch('');
                    setState(() {});
                  },
                ),
        ),
      ),
    );
  }

  /// Barra filtri: un pulsante col conteggio degli attivi, e accanto i filtri
  /// applicati come chip rimovibili.
  ///
  /// Prima i filtri erano una riga di FilterChip che scorreva orizzontalmente
  /// — M/F, quattro categorie, fino a nove-undici fasce, "solo con voto" — e
  /// stava dentro un blocco alto fino al 60% dello schermo. Con tante voci
  /// interdipendenti (le fasce dipendono dal sesso) l'utente non vedeva a
  /// colpo d'occhio cosa fosse attivo ne' quante voci. Spostarli in un
  /// foglietto lascia la lista in primo piano e rende il conteggio esplicito.
  Widget _barraFiltri(BuildContext context, TopPlayersState state) {
    final bloc = context.read<TopPlayersBloc>();
    final attivi = _filtriAttivi(state.filters, state.chip);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
      child: Row(
        children: [
          OutlinedButton.icon(
            key: const Key('top-filters-button'),
            onPressed: () => _apriFogliettoFiltri(context),
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: Text(
              attivi.isEmpty ? 'Filtri' : 'Filtri · ${attivi.length}',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: attivi.isEmpty
                  ? AppColors.textSecondary
                  : AppColors.brandBlue,
              side: BorderSide(
                color: attivi.isEmpty ? AppColors.border : AppColors.brandBlue,
                width: attivi.isEmpty ? 1 : 1.6,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 8),
          // I filtri applicati restano visibili e rimovibili con un tap, senza
          // riaprire il foglietto: risponde a "quali filtri sono applicati" e
          // "come tornare al default".
          Expanded(
            child: attivi.isEmpty
                ? Text(
                    'Nessun filtro',
                    style: TextStyle(
                      color: AppColors.textDisabled,
                      fontSize: 13,
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final a in attivi) ...[
                          _ChipAttiva(
                            key: Key('top-active-filter-${a.label}'),
                            label: a.label,
                            onRemove: () =>
                                bloc.add(FiltersChanged(a.rimuovi())),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void _apriFogliettoFiltri(BuildContext context) {
    final bloc = context.read<TopPlayersBloc>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      // Il foglietto è un'altra rotta: il provider del bloc della pagina non
      // lo raggiunge da solo, va ripassato.
      builder: (_) =>
          BlocProvider.value(value: bloc, child: const _FiltriSheet()),
    );
  }

  /// Filtri attivi in ordine di comparsa, ciascuno con come rimuoverlo.
  /// La ricerca non c'è: ha un campo dedicato, non è un "filtro" del foglietto.
  List<_FiltroAttivo> _filtriAttivi(TopFilters f, TopChip chip) {
    return [
      if (f.sesso != null)
        _FiltroAttivo(
          f.sesso!,
          // Rimuovere il sesso azzera anche categoria e fascia, che senza
          // sesso non hanno significato.
          () => f.copyWith(
            sesso: () => null,
            categoria: () => null,
            fascia: () => null,
          ),
        ),
      if (f.categoria != null)
        _FiltroAttivo(
          '${f.categoria}ª',
          () => f.copyWith(categoria: () => null),
        ),
      if (f.fascia != null)
        _FiltroAttivo(f.fascia!, () => f.copyWith(fascia: () => null)),
      if (f.soloConVoto && chip == TopChip.giornata)
        _FiltroAttivo('Solo con voto', () => f.copyWith(soloConVoto: false)),
    ];
  }

  Widget _lista(BuildContext context, TopPlayersState state) {
    if (state.status == TopStatus.loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandBlue),
      );
    }
    if (state.status == TopStatus.error && state.rows.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                friendlyError(state.errore ?? ''),
                style: const TextStyle(color: AppColors.error),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandBlue,
              ),
              onPressed: () =>
                  context.read<TopPlayersBloc>().add(TopPlayersRefreshed()),
              child: const Text(
                'Riprova',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }
    if (state.rows.isEmpty) {
      return const Center(
        child: Text('Nessun giocatore per i filtri correnti.'),
      );
    }
    final mostraPodio = !state.filters.hasSearch;
    final podio = mostraPodio
        ? state.rows.take(3).toList(growable: false)
        : const <TopPlayerRow>[];
    final righeLista = mostraPodio
        ? state.rows.skip(podio.length).toList(growable: false)
        : state.rows;
    final offsetPodio = podio.length;
    final elementiPrimaDellaLista = mostraPodio ? 1 : 0;
    return RefreshIndicator(
      color: AppColors.brandBlue,
      onRefresh: () async =>
          context.read<TopPlayersBloc>().add(TopPlayersRefreshed()),
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: elementiPrimaDellaLista + righeLista.length + 1,
        itemBuilder: (context, i) {
          if (mostraPodio && i == 0) {
            return _TopThreePodium(rows: podio, chip: state.chip);
          }
          final indiceLista = i - elementiPrimaDellaLista;
          if (indiceLista == righeLista.length) {
            if (!state.hasMore) return const SizedBox(height: 40);
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.brandBlue),
              ),
            );
          }
          return _TopPlayerCard(
            row: righeLista[indiceLista],
            posizione: offsetPodio + indiceLista + 1,
            chip: state.chip,
            inRicerca: state.filters.hasSearch,
          );
        },
      ),
    );
  }
}

/// Un filtro applicato e il modo di rimuoverlo, senza dover ricalcolare la
/// logica di dipendenza (sesso ⇒ categoria/fascia) in due punti.
class _FiltroAttivo {
  const _FiltroAttivo(this.label, this.rimuovi);

  final String label;
  final TopFilters Function() rimuovi;
}

/// Chip di un filtro applicato, con la "x" per toglierlo al volo.
class _ChipAttiva extends StatelessWidget {
  const _ChipAttiva({super.key, required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.brandBlueSoft,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onRemove,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.brandBlue,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.close_rounded,
                size: 15,
                color: AppColors.brandBlue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Foglietto dei filtri secondari (sesso, categoria, fascia, solo con voto).
///
/// Applica le scelte in tempo reale sul bloc: la lista sotto si aggiorna
/// mentre si tocca, senza un passaggio "Applica" che nasconderebbe l'effetto
/// di ogni filtro. "Azzera" e "Mostra risultati" danno comunque le due uscite
/// esplicite che il tocco singolo non offre.
class _FiltriSheet extends StatelessWidget {
  const _FiltriSheet();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TopPlayersBloc, TopPlayersState>(
      builder: (context, state) {
        final bloc = context.read<TopPlayersBloc>();
        final f = state.filters;
        final fasce = f.sesso == null
            ? const <FasciaDef>[]
            : fasceUfficiali.tabellaFor(f.sesso!);
        final haFiltri =
            f.sesso != null ||
            f.categoria != null ||
            f.fascia != null ||
            f.soloConVoto;

        void applica(TopFilters nuovi) => bloc.add(FiltersChanged(nuovi));

        return SafeArea(
          // Con il sesso F la tabella fasce ha undici voci: su schermi piccoli
          // il foglietto supererebbe l'altezza disponibile. Scorre invece di
          // troncare, e non passa mai l'85% dello schermo per lasciare intuire
          // che sotto c'è ancora la pagina.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      const Text(
                        'Filtri',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      if (haFiltri)
                        TextButton(
                          key: const Key('top-filters-reset'),
                          // Azzera i filtri ma NON la ricerca: ha un campo suo,
                          // fuori dal foglietto.
                          onPressed: () =>
                              applica(TopFilters(search: f.search)),
                          child: const Text('Azzera'),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  _titoloSezione('Sesso'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in const ['M', 'F'])
                        AppFilterChip(
                          key: Key('top-filter-sesso-$s'),
                          label: s,
                          selected: f.sesso == s,
                          onTap: () => applica(
                            f.copyWith(
                              sesso: () => f.sesso == s ? null : s,
                              categoria: () => null,
                              fascia: () => null,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  _titoloSezione(
                    'Categoria',
                    hint: f.sesso == null ? 'scegli prima il sesso' : null,
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var c = 1; c <= 4; c++)
                        AppFilterChip(
                          key: Key('top-filter-cat-$c'),
                          label: '$cª',
                          selected: f.categoria == c && f.fascia == null,
                          // Disabilitata finché non c'è il sesso: la matrice di
                          // indici non ha una query "categoria senza sesso".
                          onTap: f.sesso == null
                              ? null
                              : () => applica(
                                  f.copyWith(
                                    categoria: () =>
                                        f.categoria == c ? null : c,
                                    fascia: () => null,
                                  ),
                                ),
                        ),
                    ],
                  ),

                  if (fasce.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    _titoloSezione('Fascia'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final fa in fasce)
                          AppFilterChip(
                            key: Key('top-filter-fascia-${fa.label}'),
                            label: fa.label,
                            selected: f.fascia == fa.label,
                            onTap: () => applica(
                              f.copyWith(
                                fascia: () =>
                                    f.fascia == fa.label ? null : fa.label,
                                categoria: () => null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],

                  if (state.chip == TopChip.giornata) ...[
                    const SizedBox(height: AppSpacing.lg),
                    _titoloSezione('Presenze'),
                    Wrap(
                      children: [
                        AppFilterChip(
                          key: const Key('top-filter-solo-voto'),
                          label: 'Solo con voto',
                          selected: f.soloConVoto,
                          onTap: () =>
                              applica(f.copyWith(soloConVoto: !f.soloConVoto)),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: AppSpacing.xl),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandBlue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(
                          AppLayout.minTouchTarget,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                      ),
                      child: const Text(
                        'Mostra risultati',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _titoloSezione(String testo, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Text(
            testo,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          if (hint != null) ...[
            const SizedBox(width: 8),
            Text(
              hint,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textDisabled,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SortingCriterion extends StatelessWidget {
  const _SortingCriterion({required this.chip, required this.hasSearch});

  final TopChip chip;
  final bool hasSearch;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.brandBlue.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.info_outline,
              size: 15,
              color: AppColors.brandBlue,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _testo,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _testo {
    if (hasSearch) {
      return 'Criterio ricerca: ordine alfabetico per nome.';
    }
    switch (chip) {
      case TopChip.giornata:
        return 'Criterio: voto della giornata; a parità di voto, presenze, '
            'ordine di fascia e nome.';
      case TopChip.media:
        return 'Criterio: media totale, S.V. esclusi; a parità di media, '
            'presenze, ordine di fascia e nome.';
      case TopChip.acquistati:
        return 'Criterio: numero di rose congelato alla chiusura mercato; '
            'a parità di rose, presenze, ordine di fascia e nome.';
      case TopChip.schierati:
        return 'Criterio: numero di schieramenti da titolare; a parità di '
            'schieramenti, presenze, ordine di fascia e nome.';
    }
  }
}

class _TopThreePodium extends StatelessWidget {
  const _TopThreePodium({required this.rows, required this.chip});

  final List<TopPlayerRow> rows;
  final TopChip chip;

  @override
  Widget build(BuildContext context) {
    final ordineVisuale = switch (rows.length) {
      1 => const [0],
      2 => const [1, 0],
      _ => const [1, 0, 2],
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final indice in ordineVisuale)
            Expanded(
              child: _posto(row: rows[indice], posizione: indice + 1),
            ),
        ],
      ),
    );
  }

  Widget _posto({required TopPlayerRow row, required int posizione}) {
    final coloreDecorativo = posizione == 1
        ? AppColors.podiumGold
        : posizione == 2
        ? AppColors.podiumSilver
        : AppColors.podiumBronze;
    final coloreForeground = posizione == 1
        ? AppColors.podiumGold
        : posizione == 2
        ? AppColors.podiumSilver
        : AppColors.podiumBronze;
    return Semantics(
      key: ValueKey('top-player-podium-$posizione'),
      container: true,
      sortKey: OrdinalSortKey(posizione.toDouble()),
      label:
          'Posizione $posizione, ${row.nome}, '
          '${_valoreSemantico(row, chip)}, '
          '${row.presenzeAVoto} presenze a voto'
          '${chip == TopChip.media && row.presenzeAVoto < 3 ? ', Poche presenze' : ''}',
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.fromLTRB(3, posizione == 1 ? 0 : 24, 3, 0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: coloreDecorativo.withValues(alpha: 0.55),
              ),
              boxShadow: [
                BoxShadow(
                  color: coloreDecorativo.withValues(alpha: 0.09),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$posizione°',
                  style: TextStyle(
                    color: coloreForeground,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                CircleAvatar(
                  radius: posizione == 1 ? 23 : 20,
                  backgroundColor: AppColors.brandBlue.withValues(alpha: 0.08),
                  backgroundImage: row.avatarUrl.isNotEmpty
                      ? NetworkImage(row.avatarUrl)
                      : null,
                  child: row.avatarUrl.isEmpty
                      ? const Icon(Icons.person, color: AppColors.brandBlue)
                      : null,
                ),
                const SizedBox(height: 6),
                Text(
                  row.nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _valoreBreve(row, chip),
                  maxLines: 1,
                  style: TextStyle(
                    color: coloreForeground,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (_unitaValore(chip) != null)
                  Text(
                    _unitaValore(chip)!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: coloreForeground,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (chip == TopChip.media && row.presenzeAVoto < 3) ...[
                  const SizedBox(height: 5),
                  const _SampleSizeBadge(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _valoreBreve(TopPlayerRow row, TopChip chip) {
    switch (chip) {
      case TopChip.giornata:
        return row.votoGiornata == null ? 'S.V.' : _fmt(row.votoGiornata!);
      case TopChip.media:
        return row.media == null ? 'S.V.' : _fmt(row.media!);
      case TopChip.acquistati:
        return '${row.acquisti}';
      case TopChip.schierati:
        return '${row.schierati}';
    }
  }

  String? _unitaValore(TopChip chip) {
    switch (chip) {
      case TopChip.giornata:
      case TopChip.media:
        return null;
      case TopChip.acquistati:
        return 'rose';
      case TopChip.schierati:
        return 'tit.';
    }
  }
}

String _valoreSemantico(TopPlayerRow row, TopChip chip) {
  switch (chip) {
    case TopChip.giornata:
      return row.votoGiornata == null
          ? 'senza voto'
          : 'voto della giornata ${_fmt(row.votoGiornata!)}';
    case TopChip.media:
      return row.media == null
          ? 'media non disponibile'
          : 'media totale ${_fmt(row.media!)}';
    case TopChip.acquistati:
      return '${row.acquisti} rose';
    case TopChip.schierati:
      return '${row.schierati} volte titolare';
  }
}

String _fmt(double value) => value.toStringAsFixed(value % 1 == 0 ? 0 : 1);

class _SampleSizeBadge extends StatelessWidget {
  const _SampleSizeBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
      ),
      child: const Text(
        'Poche presenze',
        maxLines: 2,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: AppColors.warning,
          fontSize: 9,
          height: 1.1,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _TopPlayerCard extends StatelessWidget {
  const _TopPlayerCard({
    required this.row,
    required this.posizione,
    required this.chip,
    required this.inRicerca,
  });

  final TopPlayerRow row;
  final int posizione;
  final TopChip chip;
  final bool inRicerca;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('top-player-list-${row.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          if (!inRicerca)
            SizedBox(
              width: 32,
              child: Text(
                '$posizione',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: posizione <= 3
                      ? AppColors.podiumGold
                      : AppColors.textSecondary,
                ),
              ),
            ),
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.brandBlue.withValues(alpha: 0.08),
            backgroundImage: row.avatarUrl.isNotEmpty
                ? NetworkImage(row.avatarUrl)
                : null,
            child: row.avatarUrl.isEmpty
                ? const Icon(Icons.person, color: AppColors.brandBlue)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${row.sesso} · ${row.categoria}ª'
                  '${row.fascia != null ? ' · ${row.fascia}' : ''}'
                  ' · ${row.prezzo} FP',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _rigaSecondaria(),
                  style: TextStyle(color: AppColors.textDisabled, fontSize: 11),
                ),
                if (chip == TopChip.media && row.presenzeAVoto < 3) ...[
                  const SizedBox(height: 4),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: _SampleSizeBadge(),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          _valorePrimario(),
        ],
      ),
    );
  }

  /// Info secondarie con meno enfasi (il valore della chip domina).
  String _rigaSecondaria() {
    final parti = <String>['${row.presenzeAVoto} pres. a voto'];
    switch (chip) {
      case TopChip.giornata:
        if (row.variazione != null) {
          final segno = row.variazione! >= 0 ? '+' : '';
          parti.add('$segno${row.variazione} vs prec.');
        }
      case TopChip.media:
        if (row.votoGiornata != null) {
          parti.add('ultima: ${row.votoGiornata}');
        }
      case TopChip.acquistati:
      case TopChip.schierati:
        if (row.media != null) parti.add('media ${row.media}');
    }
    return parti.join(' · ');
  }

  /// Il valore relativo alla chip selezionata ha priorità visiva.
  Widget _valorePrimario() {
    switch (chip) {
      case TopChip.giornata:
        final voto = row.votoGiornata;
        return _badge(
          voto == null ? 'S.V.' : _fmt(voto),
          // scoreColor(null) restituisce gia' il grigio S.V.: il ternario
          // scavalcava la scala unica usando il grigio Material, quindi qui
          // i chip senza voto erano di una tinta diversa dal resto dell'app.
          scoreColor(voto),
        );
      case TopChip.media:
        final media = row.media;
        return _badge(media == null ? 'S.V.' : _fmt(media), scoreColor(media));
      case TopChip.acquistati:
        return _badge('${row.acquisti}', AppColors.brandBlue, sotto: 'rose');
      case TopChip.schierati:
        return _badge(
          '${row.schierati}',
          AppColors.brandBlue,
          sotto: 'titolare',
        );
    }
  }

  String _fmt(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

  Widget _badge(String testo, Color colore, {String? sotto}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            testo,
            style: TextStyle(
              color: colore,
              fontWeight: FontWeight.w900,
              fontSize: 17,
            ),
          ),
          if (sotto != null)
            Text(sotto, style: TextStyle(color: colore, fontSize: 9)),
        ],
      ),
    );
  }
}
