import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/models/fantagiornata_model.dart';
import '../../core/services/fascia_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/score_colors.dart';
import 'bloc/top_players_bloc.dart';
import 'models/top_player_row.dart';
import 'services/top_players_repository.dart';

/// Pagina "MIGLIORI GIOCATORI" (piano v3 §12), raggiungibile da Home e
/// Classifica. Default: Migliori dell'ultima giornata pubblicata.
/// Chip condizionali: sulle giornate precedenti resta SOLO la
/// classifica di giornata (le altre chip sono nascoste).
class TopPlayersPage extends StatelessWidget {
  const TopPlayersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          TopPlayersBloc(TopPlayersRepository())..add(TopPlayersStarted()),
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
      if (_scroll.position.pixels >
          _scroll.position.maxScrollExtent - 300) {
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
      bloc.add(FiltersChanged(
          bloc.state.filters.copyWith(search: testo)));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text('Migliori giocatori',
            style: TextStyle(
                color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
      ),
      body: BlocBuilder<TopPlayersBloc, TopPlayersState>(
        builder: (context, state) {
          if (state.status == TopStatus.initial ||
              (state.status == TopStatus.loading && state.giornate.isEmpty)) {
            return const Center(
                child:
                    CircularProgressIndicator(color: AppColors.electricBlue));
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
          return Column(
            children: [
              _selettoreGiornata(context, state),
              _chips(context, state),
              _ricerca(),
              _filtri(context, state),
              const Divider(height: 1),
              Expanded(child: _lista(context, state)),
            ],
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
                label: Text(label(g) +
                    (g.id == state.ultimaGid ? ' (ultima)' : '')),
                selected: state.selectedGid == g.id,
                onSelected: (_) => context
                    .read<TopPlayersBloc>()
                    .add(GiornataChanged(g.id)),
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
                selectedColor:
                    AppColors.electricBlue.withValues(alpha: 0.15),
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
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: 'Cerca per nome (min 2 lettere)…',
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade200),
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

  Widget _filtri(BuildContext context, TopPlayersState state) {
    final bloc = context.read<TopPlayersBloc>();
    final f = state.filters;
    final fasce =
        f.sesso == null ? const <FasciaDef>[] : fasceUfficiali.tabellaFor(f.sesso!);

    void applica(TopFilters nuovi) => bloc.add(FiltersChanged(nuovi));

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        children: [
          FilterChip(
            label: const Text('M'),
            selected: f.sesso == 'M',
            onSelected: (_) => applica(f.copyWith(
              sesso: () => f.sesso == 'M' ? null : 'M',
              categoria: () => null,
              fascia: () => null,
            )),
          ),
          const SizedBox(width: 4),
          FilterChip(
            label: const Text('F'),
            selected: f.sesso == 'F',
            onSelected: (_) => applica(f.copyWith(
              sesso: () => f.sesso == 'F' ? null : 'F',
              categoria: () => null,
              fascia: () => null,
            )),
          ),
          const SizedBox(width: 10),
          for (var c = 1; c <= 4; c++) ...[
            FilterChip(
              label: Text('$cª'),
              selected: f.categoria == c && f.fascia == null,
              onSelected: f.sesso == null
                  ? null
                  : (_) => applica(f.copyWith(
                        categoria: () => f.categoria == c ? null : c,
                        fascia: () => null,
                      )),
            ),
            const SizedBox(width: 4),
          ],
          const SizedBox(width: 6),
          for (final fa in fasce) ...[
            FilterChip(
              label: Text(fa.label),
              selected: f.fascia == fa.label,
              onSelected: (_) => applica(f.copyWith(
                fascia: () => f.fascia == fa.label ? null : fa.label,
                categoria: () => null,
              )),
            ),
            const SizedBox(width: 4),
          ],
          const SizedBox(width: 6),
          if (state.chip == TopChip.giornata)
            FilterChip(
              label: const Text('Solo con voto'),
              selected: f.soloConVoto,
              onSelected: (_) =>
                  applica(f.copyWith(soloConVoto: !f.soloConVoto)),
            ),
        ],
      ),
    );
  }

  Widget _lista(BuildContext context, TopPlayersState state) {
    if (state.status == TopStatus.loading) {
      return const Center(
          child: CircularProgressIndicator(color: AppColors.electricBlue));
    }
    if (state.status == TopStatus.error && state.rows.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text('Errore: ${state.errore}',
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.electricBlue),
              onPressed: () =>
                  context.read<TopPlayersBloc>().add(TopPlayersRefreshed()),
              child:
                  const Text('Riprova', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }
    if (state.rows.isEmpty) {
      return const Center(
          child: Text('Nessun giocatore per i filtri correnti.'));
    }
    return RefreshIndicator(
      color: AppColors.electricBlue,
      onRefresh: () async =>
          context.read<TopPlayersBloc>().add(TopPlayersRefreshed()),
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: state.rows.length + 1,
        itemBuilder: (context, i) {
          if (i == state.rows.length) {
            if (!state.hasMore) return const SizedBox(height: 40);
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                  child: CircularProgressIndicator(
                      color: AppColors.electricBlue)),
            );
          }
          return _TopPlayerCard(
            row: state.rows[i],
            posizione: i + 1,
            chip: state.chip,
            inRicerca: state.filters.hasSearch,
          );
        },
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
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          if (!inRicerca)
            SizedBox(
              width: 32,
              child: Text('$posizione',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: posizione <= 3
                          ? AppColors.metallicGold
                          : Colors.grey.shade600)),
            ),
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.electricBlue.withValues(alpha: 0.08),
            backgroundImage:
                row.avatarUrl.isNotEmpty ? NetworkImage(row.avatarUrl) : null,
            child: row.avatarUrl.isEmpty
                ? const Icon(Icons.person, color: AppColors.electricBlue)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.black87)),
                const SizedBox(height: 2),
                Text(
                  '${row.sesso} · ${row.categoria}ª'
                  '${row.fascia != null ? ' · ${row.fascia}' : ''}'
                  ' · ${row.prezzo} FP',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  _rigaSecondaria(),
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                ),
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
          voto == null ? Colors.grey : scoreColor(voto),
        );
      case TopChip.media:
        final media = row.media;
        return _badge(
          media == null ? '—' : _fmt(media),
          media == null ? Colors.grey : scoreColor(media),
        );
      case TopChip.acquistati:
        return _badge('${row.acquisti}', AppColors.electricBlue,
            sotto: 'rose');
      case TopChip.schierati:
        return _badge('${row.schierati}', AppColors.electricBlue,
            sotto: 'titolare');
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
          Text(testo,
              style: TextStyle(
                  color: colore, fontWeight: FontWeight.w900, fontSize: 17)),
          if (sotto != null)
            Text(sotto, style: TextStyle(color: colore, fontSize: 9)),
        ],
      ),
    );
  }
}
