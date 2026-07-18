import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/fyp_rules.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/models/player_model.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/counters_header.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/finestra_builder.dart';
import '../../../core/widgets/player_tile.dart';
import '../bloc/lineup_bloc.dart';
import '../bloc/lineup_event.dart';
import '../bloc/lineup_state.dart';
import '../models/lineup_draft.dart';
import 'lineup_lock_badge.dart';

enum SelectorMode { titolari, panchina }

/// Selettore full-screen "tap-aggiungi": contatori live in alto, riga a
/// toggle che aggiunge/rimuove subito e resta al suo posto (tollerante ai
/// misclick), righe disabilitate CON MOTIVO a slot pieni. Va pushato con
/// BlocProvider.value del LineupBloc della pagina (il route ha context nuovo).
class LineupSelectorPage extends StatefulWidget {
  final String uid;
  final SelectorMode initialMode;

  const LineupSelectorPage({
    super.key,
    required this.uid,
    required this.initialMode,
  });

  @override
  State<LineupSelectorPage> createState() => _LineupSelectorPageState();
}

class _LineupSelectorPageState extends State<LineupSelectorPage> {
  late SelectorMode _mode = widget.initialMode;

  bool get _isTitolari => _mode == SelectorMode.titolari;

  @override
  Widget build(BuildContext context) {
    // La finestra può chiudersi MENTRE il selettore è aperto (route pushata):
    // in quel caso si blocca qui, senza lasciar credere che si possa salvare.
    return FinestraBuilder(
      builder: (context, finestra) {
        if (!finestra.aperta) return _buildFinestraChiusa(context, finestra);
        return _buildSelector(context);
      },
    );
  }

  Widget _buildFinestraChiusa(
    BuildContext context,
    FinestraSchieramento finestra,
  ) {
    return Scaffold(
      appBar: AppBar(title: const Text('Formazione bloccata')),
      body: ContentWidth(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              LineupLockBadge(finestra: finestra),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Torna al riepilogo'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelector(BuildContext context) {
    return BlocConsumer<LineupBloc, LineupState>(
      // Dialog di avanzamento sulla TRANSIZIONE a reparto completo
      // (una sola volta, non a ogni rebuild).
      listenWhen: (prev, curr) {
        if (prev is! LineupActive || curr is! LineupActive) return false;
        return _isTitolari
            ? !prev.draft.isTitolariCompleti && curr.draft.isTitolariCompleti
            : !prev.draft.isPanchinaCompleta && curr.draft.isPanchinaCompleta;
      },
      listener: (context, state) => _isTitolari
          ? _showTitolariCompletiDialog(context)
          : _showFormazioneCompletaDialog(context),
      builder: (context, state) {
        if (state is! LineupActive) return const SizedBox.shrink();
        final draft = state.draft;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              _isTitolari ? 'Scegli i titolari' : 'Componi la panchina',
            ),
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
              _buildCountersHeader(draft),
              Expanded(
                child: ContentWidth(child: _buildCandidatiList(context, draft)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCountersHeader(LineupDraft draft) {
    final items = _isTitolari
        ? <CounterItem>[
            (
              label: '1ª/2ª categoria',
              value: '${draft.titolariCat12} / ${FypRules.titolariCat12}',
              complete: draft.slotLiberiCat12 == 0,
            ),
            (
              label: '3ª/4ª categoria',
              value: '${draft.titolariCat34} / ${FypRules.titolariCat34}',
              complete: draft.slotLiberiCat34 == 0,
            ),
          ]
        : <CounterItem>[
            (
              label: 'Panchina',
              value: '${draft.panchina.length} / ${FypRules.maxPanchina}',
              complete: draft.isPanchinaCompleta,
            ),
          ];
    return CountersHeader(items: items);
  }

  /// Candidati del reparto corrente: TUTTA la rosa meno l'altro reparto,
  /// in ordine FISSO (categoria → rank → nome). L'ordinamento non dipende
  /// dallo stato di selezione: il toggle non causa alcun reflow visivo.
  List<PlayerModel> _candidati(LineupDraft draft) {
    final esclusi = (_isTitolari ? draft.panchina : draft.titolari)
        .map((p) => p.id)
        .toSet();
    return draft.roster.where((p) => !esclusi.contains(p.id)).toList()
      ..sort((a, b) {
        final cat = a.categoria.compareTo(b.categoria);
        if (cat != 0) return cat;
        final rank = a.rank.compareTo(b.rank);
        if (rank != 0) return rank;
        return a.nome.compareTo(b.nome);
      });
  }

  Widget _buildCandidatiList(BuildContext context, LineupDraft draft) {
    final candidati = _candidati(draft);
    if (candidati.isEmpty) {
      return const EmptyState(
        icon: Icons.person_search_outlined,
        title: 'Nessun giocatore disponibile',
        message: 'Tutti i giocatori della rosa sono già schierati.',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        for (var cat = 1; cat <= 4; cat++)
          ..._buildCategorySection(context, draft, cat, candidati),
      ],
    );
  }

  List<Widget> _buildCategorySection(
    BuildContext context,
    LineupDraft draft,
    int cat,
    List<PlayerModel> candidati,
  ) {
    final players = candidati.where((p) => p.categoria == cat).toList();
    if (players.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(
          bottom: AppSpacing.sm,
          top: AppSpacing.xs,
        ),
        child: Text(
          '$catª categoria',
          style: Theme.of(context).textTheme.labelMedium,
        ),
      ),
      for (final player in players) _buildToggleRow(context, draft, player),
    ];
  }

  /// Riga a toggle: il giocatore selezionato resta al suo posto evidenziato;
  /// un secondo tap lo deseleziona. A slot pieni si disabilitano SOLO i non
  /// selezionati, con il motivo scritto nella riga.
  Widget _buildToggleRow(
    BuildContext context,
    LineupDraft draft,
    PlayerModel player,
  ) {
    final bucket = _isTitolari ? draft.titolari : draft.panchina;
    final selezionato = bucket.any((p) => p.id == player.id);
    final bool aggiungibile = _isTitolari
        ? (player.categoria <= 2
              ? draft.slotLiberiCat12 > 0
              : draft.slotLiberiCat34 > 0)
        : !draft.isPanchinaCompleta;
    final abilitato = selezionato || aggiungibile;

    final String? motivoBlocco = abilitato
        ? null
        : (_isTitolari
              ? (player.categoria <= 2
                    ? 'Slot 1ª/2ª al completo'
                    : 'Slot 3ª/4ª al completo')
              : 'Panchina al completo');

    void toggle() {
      final bloc = context.read<LineupBloc>();
      if (selezionato) {
        bloc.add(MovePlayerToRiserve(player));
      } else {
        bloc.add(
          _isTitolari
              ? MovePlayerToTitolari(player)
              : MovePlayerToPanchina(player),
        );
      }
    }

    return PlayerTile(
      player: player,
      selected: selezionato,
      disabledReason: motivoBlocco,
      showAverage: true,
      onTap: abilitato ? toggle : null,
      trailing: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.sm),
          child: selezionato
              ? const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.success,
                  size: 26,
                )
              : (aggiungibile
                    ? const Icon(
                        Icons.add_circle_outline_rounded,
                        color: AppColors.brandBlue,
                        size: 26,
                      )
                    : const Icon(
                        Icons.block_rounded,
                        color: AppColors.textDisabled,
                        size: 24,
                      )),
        ),
      ],
    );
  }

  void _showTitolariCompletiDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Titolari al completo'),
        content: const Text(
          'Hai schierato tutti gli 11 titolari. Vuoi comporre subito la panchina (5 sostituti)?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context); // chiude anche il selettore
            },
            child: const Text('Più tardi'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              setState(() => _mode = SelectorMode.panchina);
            },
            child: const Text('Componi la panchina'),
          ),
        ],
      ),
    );
  }

  void _showFormazioneCompletaDialog(BuildContext context) {
    final bloc = context.read<LineupBloc>();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Formazione completa'),
        content: const Text(
          'Titolari e panchina sono al completo. Vuoi salvare subito la formazione?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context); // torna alla pagina per rivedere
            },
            child: const Text('Rivedi prima'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context);
              bloc.add(SaveLineup(widget.uid));
            },
            child: const Text('Salva formazione'),
          ),
        ],
      ),
    );
  }
}
