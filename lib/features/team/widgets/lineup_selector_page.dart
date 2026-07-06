import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../bloc/lineup_bloc.dart';
import '../bloc/lineup_event.dart';
import '../bloc/lineup_state.dart';
import '../models/lineup_draft.dart';
import 'player_row.dart';

enum SelectorMode { titolari, panchina }

/// Selettore full-screen "tap-aggiungi" (stile pagina Acquista del Mercato):
/// contatori live in alto, riga con + che aggiunge subito e resta aperto,
/// righe disabilitate a slot di categoria pieni. Va pushato con
/// BlocProvider.value del LineupBloc della pagina (il route ha context nuovo).
class LineupSelectorPage extends StatefulWidget {
  final String uid;
  final SelectorMode initialMode;

  const LineupSelectorPage(
      {super.key, required this.uid, required this.initialMode});

  @override
  State<LineupSelectorPage> createState() => _LineupSelectorPageState();
}

class _LineupSelectorPageState extends State<LineupSelectorPage> {
  late SelectorMode _mode = widget.initialMode;

  bool get _isTitolari => _mode == SelectorMode.titolari;

  @override
  Widget build(BuildContext context) {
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
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            iconTheme: const IconThemeData(color: Colors.black87),
            title: Text(
                _isTitolari ? 'Scegli i titolari' : 'Componi la panchina',
                style: const TextStyle(
                    color: AppColors.electricBlue,
                    fontWeight: FontWeight.w900)),
            actions: [
              TextButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.check_rounded),
                label: const Text('Fine',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.electricBlue),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Column(
            children: [
              _buildCountersHeader(draft),
              Expanded(child: _buildRiserveList(context, draft)),
            ],
          ),
        );
      },
    );
  }

  /// Header contatori stile Mercato: oro quando il reparto è completo.
  Widget _buildCountersHeader(LineupDraft draft) {
    final items = _isTitolari
        ? [
            (
              '1ª/2ª categoria',
              '${draft.titolariCat12} / ${FypRules.titolariCat12}',
              draft.slotLiberiCat12 == 0
            ),
            (
              '3ª/4ª categoria',
              '${draft.titolariCat34} / ${FypRules.titolariCat34}',
              draft.slotLiberiCat34 == 0
            ),
          ]
        : [
            (
              'Panchina',
              '${draft.panchina.length} / ${FypRules.maxPanchina}',
              draft.isPanchinaCompleta
            ),
          ];
    return Container(
      color: AppColors.electricBlue,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final (label, value, complete) in items)
            Column(
              children: [
                Text(label,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(value,
                    style: TextStyle(
                        color: complete
                            ? AppColors.metallicGold
                            : Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
              ],
            ),
        ],
      ),
    );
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

  Widget _buildRiserveList(BuildContext context, LineupDraft draft) {
    final candidati = _candidati(draft);
    if (candidati.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Nessun giocatore disponibile.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (var cat = 1; cat <= 4; cat++)
          ..._buildCategorySection(context, draft, cat, candidati),
      ],
    );
  }

  List<Widget> _buildCategorySection(BuildContext context, LineupDraft draft,
      int cat, List<PlayerModel> candidati) {
    final players = candidati.where((p) => p.categoria == cat).toList();
    if (players.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text('$catª categoria',
            style: TextStyle(
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w900,
                fontSize: 13)),
      ),
      for (final player in players) _buildToggleRow(context, draft, player),
    ];
  }

  /// Riga a toggle, tollerante ai misclick: il giocatore selezionato resta
  /// al suo posto evidenziato in verde; un secondo tap lo deseleziona.
  /// A slot pieni si disabilitano SOLO i non selezionati.
  Widget _buildToggleRow(
      BuildContext context, LineupDraft draft, PlayerModel player) {
    final bucket = _isTitolari ? draft.titolari : draft.panchina;
    final selezionato = bucket.any((p) => p.id == player.id);
    final bool aggiungibile = _isTitolari
        ? (player.categoria <= 2
            ? draft.slotLiberiCat12 > 0
            : draft.slotLiberiCat34 > 0)
        : !draft.isPanchinaCompleta;
    final abilitato = selezionato || aggiungibile;

    void toggle() {
      final bloc = context.read<LineupBloc>();
      if (selezionato) {
        bloc.add(MovePlayerToRiserve(player));
      } else {
        bloc.add(_isTitolari
            ? MovePlayerToTitolari(player)
            : MovePlayerToPanchina(player));
      }
    }

    return Opacity(
      opacity: abilitato ? 1.0 : 0.4,
      child: PlayerRow(
        player: player,
        selected: selezionato,
        onTap: abilitato ? toggle : null,
        actions: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: selezionato
                ? const Icon(Icons.check_circle_rounded,
                    color: Colors.green, size: 26)
                : (aggiungibile
                    ? const Icon(Icons.add_circle_outline_rounded,
                        color: AppColors.electricBlue, size: 26)
                    : const Icon(Icons.block_rounded,
                        color: AppColors.rubberRed, size: 24)),
          ),
        ],
      ),
    );
  }

  void _showTitolariCompletiDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Titolari al completo!'),
        content: const Text(
            'Hai schierato tutti gli 11 titolari. Vuoi comporre subito la panchina (5 sostituti)?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context); // chiude anche il selettore
            },
            child: const Text('Più tardi'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.electricBlue),
            onPressed: () {
              Navigator.pop(dialogContext);
              setState(() => _mode = SelectorMode.panchina);
            },
            child: const Text('Componi la panchina',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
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
        title: const Text('Formazione completa!'),
        content: const Text(
            'Titolari e panchina sono al completo. Vuoi salvare subito la formazione?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context); // torna alla pagina per rivedere
            },
            child: const Text('Rivedi prima'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.electricBlue),
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context);
              bloc.add(SaveLineup(widget.uid));
            },
            child: const Text('Salva formazione',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
