import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/player_detail_sheet.dart';
import '../../../core/widgets/status_banner.dart';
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
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 400),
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
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(0);
        return;
      }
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
        // Le tre fasce del design system: testata, corpo, barra d'azione.
        // Prima erano due — una AppBar e una lista — e il grado di
        // completamento si leggeva solo da una fila di numeri sul blu.
        return Scaffold(
          body: Column(
            children: [
              PageHeader(
                leading: IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Chiudi',
                  onPressed: () => Navigator.pop(context),
                ),
                title: _isTitolari
                    ? 'Scegli i titolari'
                    : 'Componi la panchina',
                subtitle: _isTitolari
                    ? 'Dalla tua rosa · ${FypRules.titolariCat12} di 1ª/2ª e '
                          '${FypRules.titolariCat34} di 3ª/4ª'
                    : 'Dalla tua rosa · in ordine di subentro',
                trailing: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Fine'),
                ),
              ),
              _buildCountersHeader(context, draft),
              Expanded(child: _buildRiserveList(context, draft)),
              _buildBarraAzione(context, draft),
            ],
          ),
        );
      },
    );
  }

  /// Contatori dei blocchi, sulla **superficie di comando**.
  ///
  /// Tre cose cambiate, tutte con un motivo:
  /// - il navy e' `brandDark`, non `brandBlue`: erano due superfici scure
  ///   diverse per lo stesso ruolo nella stessa app;
  /// - il completamento porta la **spunta**, non il solo colore — e non usa
  ///   piu' `gold`, che e' il token della 1ª CATEGORIA e qui significava
  ///   un'altra cosa;
  /// - la quota e' in Archivo tabulare: senza, le cifre ballavano a ogni tap.
  Widget _buildCountersHeader(BuildContext context, LineupDraft draft) {
    final items = _isTitolari
        ? [
            (
              'Blocco alto',
              '1ª e 2ª',
              draft.titolariCat12,
              FypRules.titolariCat12,
            ),
            (
              'Blocco basso',
              '3ª e 4ª',
              draft.titolariCat34,
              FypRules.titolariCat34,
            ),
          ]
        : [
            (
              'Panchina',
              // Ogni cambio entra solo nel suo blocco: quanti per blocco.
              'alto ${draft.panchinaDi(BloccoFormazione.alto).length} · '
                  'basso ${draft.panchinaDi(BloccoFormazione.basso).length}',
              draft.panchina.length,
              FypRules.maxPanchina,
            ),
          ];
    return ColoredBox(
      color: AppColors.brandDark,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            for (final (label, meta, fatto, totale) in items)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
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
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: AppColors.onBrandMuted),
                            ),
                          ),
                          if (fatto == totale)
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: AppColors.successBright,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$fatto',
                            style: AppNumeric.price.copyWith(
                              fontSize: 22,
                              color: fatto == totale
                                  ? AppColors.successBright
                                  : Colors.white,
                            ),
                          ),
                          Text(
                            ' / $totale',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.onBrandMuted,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.onBrandFaint,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Barra d'azione in fondo: **porta sempre lo stato**. Prima non esisteva, e
  /// l'unico modo di sapere cosa mancava era leggere i contatori in cima.
  Widget _buildBarraAzione(BuildContext context, LineupDraft draft) {
    final riepilogo = draft.validazione.riepilogo(draft.conteggi);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppLayout.pagePadding,
            vertical: AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (riepilogo != null) ...[
                StatusBanner(kind: StatusKind.warning, message: riepilogo),
                const SizedBox(height: AppSpacing.sm),
              ],
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  riepilogo == null
                      ? 'Fine'
                      : _isTitolari
                      ? 'Continua con i titolari scelti'
                      : 'Continua con la panchina scelta',
                ),
              ),
            ],
          ),
        ),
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
      return const EmptyState(
        icon: Icons.groups_rounded,
        title: 'Nessun atleta disponibile.',
        message:
            'Tutti quelli della rosa sono già schierati nell\'altro '
            'reparto.',
      );
    }
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.lg,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      children: [
        // Le categorie raggruppate per blocco: in panchina ogni scelta copre
        // solo i titolari del suo blocco.
        for (final blocco in BloccoFormazione.values)
          if (candidati.any(
            (p) => BloccoFormazione.di(p.categoria) == blocco,
          )) ...[
            _buildBloccoHeader(context, draft, blocco),
            for (final cat
                in blocco == BloccoFormazione.alto
                    ? const [1, 2]
                    : const [3, 4])
              ..._buildCategorySection(context, draft, cat, candidati),
            const SizedBox(height: AppSpacing.md),
          ],
      ],
    );
  }

  Widget _buildBloccoHeader(
    BuildContext context,
    LineupDraft draft,
    BloccoFormazione blocco,
  ) {
    final tema = Theme.of(context);
    final nCambi = draft.panchinaDi(blocco).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text.rich(
        TextSpan(
          text: _isTitolari ? blocco.titolo : 'Cambi del blocco ${blocco.nome}',
          children: [
            TextSpan(
              text: _isTitolari
                  ? '  · ${blocco.categorie}'
                  : '  · ${blocco.categorie} · '
                        '${nCambi == 1 ? '1 scelto' : '$nCambi scelti'}',
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        style: tema.textTheme.titleMedium,
      ),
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
        padding: const EdgeInsets.only(
          bottom: AppSpacing.sm,
          top: AppSpacing.xs,
        ),
        child: Text(
          '$catª categoria'.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall,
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

    // OGNI DIVIETO PORTA IL SUO MOTIVO, CON I NUMERI.
    //
    // Prima la riga non selezionabile era resa con `Opacity(0.4)` e un'icona di
    // divieto: un rifiuto muto, e per giunta reso illeggibile insieme al nome.
    // Ora la riga dice quale blocco e' pieno e con quale quota.
    final motivo = abilitato
        ? null
        : _isTitolari
        ? (player.categoria <= 2
              ? 'Blocco alto già completo · ${FypRules.titolariCat12} su '
                    '${FypRules.titolariCat12}'
              : 'Blocco basso già completo · ${FypRules.titolariCat34} su '
                    '${FypRules.titolariCat34}')
        : 'Panchina già completa · ${FypRules.maxPanchina} su '
              '${FypRules.maxPanchina}';

    // In panchina il selezionato porta il suo posto nella catena del blocco:
    // 1º entra per primo, nell'ordine in cui si sceglie.
    final posto = _isTitolari || !selezionato
        ? null
        : draft
                  .panchinaDi(BloccoFormazione.di(player.categoria))
                  .indexWhere((p) => p.id == player.id) +
              1;

    return PlayerRow(
      player: player,
      orderIndex: posto,
      selected: selezionato,
      showMedia: true,
      disabledReason: motivo,
      onTap: abilitato ? toggle : null,
      // Il tap schiera/toglie, quindi la scheda sta sul long-press:
      // consultabile anche per un giocatore non selezionabile.
      onLongPress: () => showPlayerDetailSheet(context, player),
      actions: [
        // Casella di spunta del design: quadrata a raggio `sm`, verde piena
        // quando e' scelta. Un'icona sola non dice che si puo' togliere.
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selezionato ? AppColors.successInk : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(
              color: selezionato ? AppColors.successInk : AppColors.border,
            ),
          ),
          child: selezionato
              ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
              : abilitato
              ? const Icon(
                  Icons.add_rounded,
                  size: 20,
                  color: AppColors.brandBlue,
                )
              : const Icon(
                  Icons.block_rounded,
                  size: 18,
                  color: AppColors.textDisabled,
                ),
        ),
      ],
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
