import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/player_detail_sheet.dart';
import '../bloc/lineup_bloc.dart';
import '../bloc/lineup_event.dart';
import '../bloc/lineup_state.dart';
import '../models/lineup_draft.dart';
import '../models/lineup_validation.dart';
import 'player_row.dart';

enum SelectorMode { titolari, panchina }

/// Selettore full-screen "tap-aggiungi" (stile pagina Acquista del Mercato):
/// contatori live in alto, riga con + che aggiunge subito e resta aperto,
/// righe disabilitate a slot di categoria pieni. Va pushato con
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

  // Scroll automatico verso il blocco ancora incompleto (mobile + web).
  // Guidato dalle TRANSIZIONI di stato del bloc (edge-triggered), non dai
  // rebuild: una sola animazione per completamento, mai al caricamento.
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _catKeys = {
    1: GlobalKey(),
    2: GlobalKey(),
    3: GlobalKey(),
    4: GlobalKey(),
  };

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Porta in vista l'inizio della categoria [cat] dopo il frame corrente
  /// (layout assestato), verificando che widget e target siano montati.
  void _scrollToCat(int cat) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _catKeys[cat]?.currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  /// Dopo un cambio di modalità (via modal), attende il render della NUOVA
  /// lista e scorre al suo inizio — senza riusare la posizione della lista
  /// precedente. Una sola animazione per passaggio.
  void _scrollInizioNuovaLista() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LineupBloc, LineupState>(
      // Reagisce alle TRANSIZIONI di completamento (edge-triggered), sia per
      // i dialog sia per lo scroll automatico: mai a ogni rebuild.
      listenWhen: (prev, curr) {
        if (prev is! LineupActive || curr is! LineupActive) return false;
        final p = prev.draft;
        final c = curr.draft;
        if (_isTitolari) {
          final titolariEdge = !p.isTitolariCompleti && c.isTitolariCompleti;
          final cat12Edge = p.slotLiberiCat12 > 0 && c.slotLiberiCat12 == 0;
          final cat34Edge = p.slotLiberiCat34 > 0 && c.slotLiberiCat34 == 0;
          return titolariEdge || cat12Edge || cat34Edge;
        }
        return !p.isPanchinaCompleta && c.isPanchinaCompleta;
      },
      listener: (context, state) {
        if (state is! LineupActive) return;
        final d = state.draft;
        if (!_isTitolari) {
          // La panchina piena NON significa formazione valida: se l'utente
          // compone la panchina prima dei titolari, qui si apriva il dialog
          // "Titolari e panchina sono al completo" — falso — e il pulsante
          // "Salva formazione" finiva nella guardia del bloc, che rifiutava.
          // Invito e rifiuto si contraddicevano nel giro di un tap.
          if (d.isLineupValid) {
            _showFormazioneCompletaDialog(context);
          } else {
            _showCosaMancaDialog(context, d);
          }
          return;
        }
        // Priorità: 1) titolari completi → dialog panchina (la lista panchina
        // riparte da cima al cambio modalità); 2) 1ª/2ª complete → 3ª;
        // 3) 3ª/4ª complete → 1ª.
        if (d.isTitolariCompleti) {
          _showTitolariCompletiDialog(context);
        } else if (d.slotLiberiCat12 == 0 && d.slotLiberiCat34 > 0) {
          _scrollToCat(3);
        } else if (d.slotLiberiCat34 == 0 && d.slotLiberiCat12 > 0) {
          _scrollToCat(1);
        }
      },
      builder: (context, state) {
        if (state is! LineupActive) return const SizedBox.shrink();
        final draft = state.draft;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              _isTitolari ? 'Scegli i titolari' : 'Componi la panchina',
              style: const TextStyle(
                color: AppColors.brandBlue,
                fontWeight: FontWeight.w900,
              ),
            ),
            actions: [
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
              draft.slotLiberiCat12 == 0,
            ),
            (
              '3ª/4ª categoria',
              '${draft.titolariCat34} / ${FypRules.titolariCat34}',
              draft.slotLiberiCat34 == 0,
            ),
          ]
        : [
            (
              'Panchina',
              '${draft.panchina.length} / ${FypRules.maxPanchina}',
              draft.isPanchinaCompleta,
            ),
          ];
    return Container(
      color: AppColors.brandBlue,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final (label, value, complete) in items)
            Column(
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
                    color: complete ? AppColors.gold : Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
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
          child: Text(
            'Nessun giocatore disponibile.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textDisabled, fontSize: 15),
          ),
        ),
      );
    }
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.all(16),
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
        // Key stabile: bersaglio dello scroll automatico verso questa
        // categoria (inizio sezione in cima al viewport).
        key: _catKeys[cat],
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(
          '$catª categoria',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
        ),
      ),
      for (final player in players) _buildToggleRow(context, draft, player),
    ];
  }

  /// Riga a toggle, tollerante ai misclick: il giocatore selezionato resta
  /// al suo posto evidenziato in verde; un secondo tap lo deseleziona.
  /// A slot pieni si disabilitano SOLO i non selezionati.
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

    return Opacity(
      opacity: abilitato ? 1.0 : 0.4,
      child: PlayerRow(
        player: player,
        selected: selezionato,
        showMedia: true,
        onTap: abilitato ? toggle : null,
        // Il tap schiera/toglie, quindi la scheda sta sul long-press:
        // consultabile anche per un giocatore non selezionabile.
        onLongPress: () => showPlayerDetailSheet(context, player),
        actions: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: selezionato
                ? const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.selectedInk,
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
                          color: AppColors.error,
                          size: 24,
                        )),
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
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandBlue,
            ),
            onPressed: () {
              Navigator.pop(dialogContext);
              setState(() => _mode = SelectorMode.panchina);
              // Nuovo posizionamento all'inizio della Panchina (la lista è
              // stata ricostruita dal cambio modalità).
              _scrollInizioNuovaLista();
            },
            child: const Text(
              'Componi la panchina',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Panchina completata ma formazione non ancora valida.
  ///
  /// Non invita a salvare (il salvataggio verrebbe rifiutato) e non toglie
  /// nulla di ciò che l'utente ha già scelto: dice cosa manca e offre di
  /// andarci. "Resta qui" è la prima azione perché l'utente potrebbe voler
  /// ancora riordinare la panchina appena composta.
  void _showCosaMancaDialog(BuildContext context, LineupDraft draft) {
    final validazione = draft.validazione;
    final manca = validazione.riepilogo(draft.conteggi);
    if (manca == null) return;
    final vaiAiTitolari =
        validazione.sezioneDaCompletare == LineupSezione.titolari;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Panchina completa'),
        content: Text('$manca\n\nLa formazione non si può ancora salvare.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Resta qui'),
          ),
          if (vaiAiTitolari)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandBlue,
              ),
              onPressed: () {
                Navigator.pop(dialogContext);
                setState(() => _mode = SelectorMode.titolari);
                _scrollInizioNuovaLista();
              },
              child: const Text(
                'Completa i titolari',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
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
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandBlue,
            ),
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context);
              bloc.add(SaveLineup(widget.uid));
            },
            child: const Text(
              'Salva formazione',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
