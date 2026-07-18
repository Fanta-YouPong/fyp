import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/fyp_rules.dart';
import '../../core/layout/responsive.dart';
import '../../core/models/player_model.dart';
import '../../core/models/schieramento_window.dart';
import '../../core/models/user_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/finestra_builder.dart';
import '../../core/widgets/player_tile.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeletons.dart';
import 'bloc/lineup_bloc.dart';
import 'bloc/lineup_event.dart';
import 'bloc/lineup_state.dart';
import 'models/lineup_draft.dart';
import 'services/lineup_service.dart';
import 'widgets/add_cta.dart';
import 'widgets/deadline_banner.dart';
import 'widgets/lineup_selector_page.dart';
import 'widgets/lineup_summary_view.dart';
import 'widgets/swap_sheet.dart';

/// Modalità della pagina Squadra:
/// - [composizione]: flusso guidato del primo schieramento (CTA + selettore);
/// - [modifica]: gestione a tab della formazione esistente;
/// - [riepilogo]: vista read-only, destinazione del redirect post-salvataggio
///   e unica vista possibile a finestra di schieramento chiusa.
enum _TeamViewMode { composizione, modifica, riepilogo }

class TeamPage extends StatelessWidget {
  const TeamPage({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = AuthServiceScope.of(context).currentUser?.uid;
    if (uid == null) {
      return const ErrorState(
        message: 'Sessione scaduta. Esci e accedi di nuovo.',
      );
    }

    return BlocProvider(
      create: (context) => LineupBloc(LineupService())..add(LoadLineup(uid)),
      child: _TeamPageView(uid: uid),
    );
  }
}

class _TeamPageView extends StatefulWidget {
  final String uid;
  const _TeamPageView({required this.uid});

  @override
  State<_TeamPageView> createState() => _TeamPageViewState();
}

class _TeamPageViewState extends State<_TeamPageView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  /// Modalità scelta dall'utente, decisa al PRIMO caricamento (A1: niente
  /// flip durante l'editing). A finestra chiusa il riepilogo è FORZATO
  /// senza toccare questo campo. null = primo LineupActive non ancora
  /// arrivato.
  _TeamViewMode? _mode;

  /// Snapshot del draft all'ingresso in modifica: l'uscita con la X chiede
  /// conferma SOLO se il draft è cambiato (niente dialog inutili).
  LineupDraft? _draftIngressoModifica;

  /// Enfasi temporanea sulle chip incomplete dopo un tentativo di
  /// salvataggio con formazione invalida (modello "quieto finché non salvi").
  bool _evidenziaMancanze = false;
  Timer? _evidenziaTimer;

  /// Hint di validazione persistente vicino al bottone Salva, acceso dal
  /// primo tentativo fallito e spento quando la formazione torna valida.
  bool _mostraHintValidazione = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _evidenziaTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FinestraBuilder(
      builder: (context, finestra) {
        return BlocConsumer<LineupBloc, LineupState>(
          listener: (context, state) {
            if (state is LineupActive && state.errorMessage != null) {
              showAppSnack(
                context,
                friendlyError(state.errorMessage!),
                kind: SnackKind.error,
              );
              // Errore di composizione ⇒ enfasi sulle chip + hint contestuale.
              if (!state.draft.isLineupValid) {
                _accendiEvidenza();
                setState(() => _mostraHintValidazione = true);
              }
            } else if (state is LineupActive &&
                state.saveStatus == LineupSaveStatus.success) {
              showAppSnack(
                context,
                'Formazione salvata.',
                kind: SnackKind.success,
              );
              // Redirect obbligato al riepilogo: SOLO sul successo del
              // salvataggio (l'errore resta in modifica per il retry).
              setState(() {
                _mode = _TeamViewMode.riepilogo;
                _mostraHintValidazione = false;
                _draftIngressoModifica = null;
              });
            }
          },
          builder: (context, state) {
            final mode = _decidiModalita(state, finestra);
            return Scaffold(
              appBar: AppBar(
                leading: mode == _TeamViewMode.modifica
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Torna al riepilogo',
                        onPressed: () => _tornaAlRiepilogo(context),
                      )
                    : null,
                title: Text(switch (mode) {
                  _TeamViewMode.composizione => 'Componi la squadra',
                  _TeamViewMode.modifica => 'Modifica formazione',
                  _TeamViewMode.riepilogo => 'La mia squadra',
                }),
                bottom: mode == _TeamViewMode.modifica
                    ? TabBar(
                        controller: _tabController,
                        tabs: const [
                          Tab(text: 'Titolari'),
                          Tab(text: 'Panchina'),
                          Tab(text: 'Riserve'),
                        ],
                      )
                    : null,
              ),
              body: ContentWidth(
                child: _buildBody(context, state, finestra, mode),
              ),
            );
          },
        );
      },
    );
  }

  /// A finestra chiusa il riepilogo è forzato (senza consumare [_mode]);
  /// a finestra aperta la modalità è decisa al primo caricamento e cambia
  /// solo per azioni esplicite (Modifica / salvataggio riuscito / selettore).
  _TeamViewMode _decidiModalita(
    LineupState state,
    FinestraSchieramento finestra,
  ) {
    if (state is! LineupActive) return _mode ?? _TeamViewMode.riepilogo;
    if (!finestra.aperta) return _TeamViewMode.riepilogo;
    _mode ??= (state.draft.isTitolariCompleti && state.draft.isPanchinaCompleta)
        ? _TeamViewMode.riepilogo
        : _TeamViewMode.composizione;
    return _mode!;
  }

  void _accendiEvidenza() {
    _evidenziaTimer?.cancel();
    setState(() => _evidenziaMancanze = true);
    _evidenziaTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _evidenziaMancanze = false);
    });
  }

  void _entraInModifica(LineupDraft draftCorrente) {
    setState(() {
      _mode = _TeamViewMode.modifica;
      _draftIngressoModifica = draftCorrente;
    });
  }

  /// Uscita dalla modifica: se il draft è cambiato chiede conferma, poi
  /// scarta esplicitamente ricaricando dal server e torna al riepilogo.
  Future<void> _tornaAlRiepilogo(BuildContext context) async {
    final bloc = context.read<LineupBloc>();
    final s = bloc.state;
    final modificato =
        s is LineupActive &&
        _draftIngressoModifica != null &&
        s.draft != _draftIngressoModifica;

    if (modificato) {
      final scarta = await showConfirmDialog(
        context,
        title: 'Scartare le modifiche?',
        message:
            'Le modifiche alla formazione non sono state salvate e andranno perse.',
        confirmLabel: 'Scarta',
        cancelLabel: 'Continua a modificare',
        destructive: true,
      );
      if (!scarta || !mounted) return;
    }

    bloc.add(LoadLineup(widget.uid));
    setState(() {
      _mode = _TeamViewMode.riepilogo;
      _mostraHintValidazione = false;
      _draftIngressoModifica = null;
    });
  }

  Widget _buildBody(
    BuildContext context,
    LineupState state,
    FinestraSchieramento finestra,
    _TeamViewMode mode,
  ) {
    // Skeleton SOLO per il caricamento iniziale: durante il salvataggio la
    // squadra resta visibile (spinner inline nel bottone).
    if (state is LineupLoading) {
      return const SkeletonList(count: 8);
    }
    if (state is LineupError) {
      return ErrorState(
        message: friendlyError(state.message),
        onRetry: () => context.read<LineupBloc>().add(LoadLineup(widget.uid)),
      );
    }
    if (state is LineupActive) {
      final draft = state.draft;
      if (draft.roster.length < FypRules.totalRosterSize) {
        // La formazione si compone SOLO a rosa completa: il mercato salva la
        // bozza una categoria alla volta, quindi a metà mercato la rosa
        // conterrebbe solo le prime categorie confermate. Inoltre la pagina
        // vive nella shell a tab e il bloc carica una volta sola: la vista
        // si auto-ripara quando il mercato viene completato.
        return _RosterIncompletoView(uid: widget.uid);
      }
      return switch (mode) {
        _TeamViewMode.riepilogo => LineupSummaryView(
          draft: draft,
          finestra: finestra,
          onModifica: finestra.aperta ? () => _entraInModifica(draft) : null,
        ),
        _TeamViewMode.composizione => _buildGuidedFlow(
          context,
          state,
          finestra,
        ),
        _TeamViewMode.modifica => _buildTabsFlow(context, state, finestra),
      };
    }
    return const SizedBox.shrink();
  }

  // ---------------------------------------------------------------------
  // Composizione guidata: un solo scroll a sezioni con CTA verso il
  // selettore full-screen.
  // ---------------------------------------------------------------------

  Widget _buildGuidedFlow(
    BuildContext context,
    LineupActive state,
    FinestraSchieramento finestra,
  ) {
    final draft = state.draft;
    return Column(
      children: [
        DeadlineBanner(finestra: finestra),
        _buildProgressChips(draft),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            children: [
              SectionHeader(
                title: 'Titolari',
                count: '${draft.titolari.length}/${FypRules.totalTitolari}',
                complete: draft.isTitolariCompleti,
              ),
              for (final player in draft.titolari)
                PlayerTile(
                  player: player,
                  showAverage: true,
                  trailing: [
                    _actionButton(
                      Icons.close_rounded,
                      AppColors.error,
                      'Rimuovi dai titolari',
                      () => context.read<LineupBloc>().add(
                        MovePlayerToRiserve(player),
                      ),
                    ),
                  ],
                ),
              if (!draft.isTitolariCompleti)
                AddCta(
                  label: 'Aggiungi titolari',
                  sublabel:
                      '${FypRules.titolariCat12} di 1ª/2ª + ${FypRules.titolariCat34} di 3ª/4ª categoria',
                  onTap: () => _openSelector(context, SelectorMode.titolari),
                ),
              const SizedBox(height: AppSpacing.sm),
              SectionHeader(
                title: 'Panchina',
                count: '${draft.panchina.length}/${FypRules.maxPanchina}',
                complete: draft.isPanchinaCompleta,
              ),
              if (draft.panchina.isNotEmpty)
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: draft.panchina.length,
                  onReorderItem: (oldIndex, newIndex) => context
                      .read<LineupBloc>()
                      .add(ReorderPanchina(oldIndex, newIndex)),
                  itemBuilder: (context, index) {
                    final player = draft.panchina[index];
                    return PlayerTile(
                      key: ValueKey(player.id),
                      player: player,
                      orderIndex: index + 1,
                      trailing: [
                        _actionButton(
                          Icons.close_rounded,
                          AppColors.error,
                          'Rimuovi dalla panchina',
                          () => context.read<LineupBloc>().add(
                            MovePlayerToRiserve(player),
                          ),
                        ),
                        ReorderableDragStartListener(
                          index: index,
                          child: const Padding(
                            padding: EdgeInsets.all(AppSpacing.sm),
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: AppColors.textDisabled,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              if (!draft.isPanchinaCompleta)
                AddCta(
                  label: 'Aggiungi panchinari',
                  sublabel:
                      'Scegli i ${FypRules.maxPanchina} sostituti in ordine di subentro',
                  onTap: () => _openSelector(context, SelectorMode.panchina),
                ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
        _buildSaveArea(context, state),
      ],
    );
  }

  Future<void> _openSelector(BuildContext context, SelectorMode mode) async {
    final bloc = context.read<LineupBloc>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        // Il route ha un context nuovo: senza value il bloc non è raggiungibile.
        builder: (_) => BlocProvider.value(
          value: bloc,
          child: LineupSelectorPage(uid: widget.uid, initialMode: mode),
        ),
      ),
    );
    // Composizione conclusa dal selettore: si passa alla modifica a tab per
    // la revisione (il salvataggio dal dialog porta invece al riepilogo via
    // listener del success).
    if (!mounted) return;
    final s = bloc.state;
    if (_mode == _TeamViewMode.composizione &&
        s is LineupActive &&
        s.draft.isTitolariCompleti &&
        s.draft.isPanchinaCompleta) {
      _entraInModifica(s.draft);
    }
  }

  // ---------------------------------------------------------------------
  // Gestione a tab (modifica): promozioni/declassamenti con scambio
  // guidato quando il reparto di destinazione è pieno.
  // ---------------------------------------------------------------------

  Widget _buildTabsFlow(
    BuildContext context,
    LineupActive state,
    FinestraSchieramento finestra,
  ) {
    final draft = state.draft;
    return Column(
      children: [
        DeadlineBanner(finestra: finestra),
        _buildProgressChips(draft),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildTitolariList(context, draft),
              _buildPanchinaList(context, draft),
              _buildRiserveList(context, draft),
            ],
          ),
        ),
        _buildSaveArea(context, state),
      ],
    );
  }

  /// Promuove ai titolari, o apre lo scambio se gli slot della categoria
  /// dell'entrante sono pieni.
  void _promuoviATitolare(BuildContext context, PlayerModel player) {
    final bloc = context.read<LineupBloc>();
    final s = bloc.state;
    if (s is! LineupActive) return;
    final libero = player.categoria <= 2
        ? s.draft.slotLiberiCat12 > 0
        : s.draft.slotLiberiCat34 > 0;
    if (libero) {
      bloc.add(MovePlayerToTitolari(player));
    } else {
      showSwapSheet(
        context: context,
        bloc: bloc,
        entrante: player,
        versoTitolari: true,
      );
    }
  }

  /// Sposta in panchina, o apre lo scambio se la panchina è piena.
  void _spostaInPanchina(BuildContext context, PlayerModel player) {
    final bloc = context.read<LineupBloc>();
    final s = bloc.state;
    if (s is! LineupActive) return;
    if (s.draft.isPanchinaCompleta) {
      showSwapSheet(
        context: context,
        bloc: bloc,
        entrante: player,
        versoTitolari: false,
      );
    } else {
      bloc.add(MovePlayerToPanchina(player));
    }
  }

  /// Chip di progresso "quiete": neutre finché si compone, verdi a reparto
  /// completo, rosse SOLO per qualche secondo dopo un tentativo di
  /// salvataggio invalido (guidare senza sensazione di errore continuo).
  Widget _buildProgressChips(LineupDraft draft) {
    Widget chip(String label, int fatto, int totale) {
      final completo = fatto == totale;
      final evidenzia = _evidenziaMancanze && !completo;
      final (Color fg, Color bg) = evidenzia
          ? (AppColors.error, AppColors.errorSoft)
          : completo
          ? (AppColors.success, AppColors.successSoft)
          : (AppColors.textSecondary, AppColors.surfaceDim);
      return Semantics(
        label:
            '$label: $fatto su $totale'
            '${completo ? ', completo' : ''}',
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(
              color: fg.withValues(alpha: evidenzia ? 0.8 : 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (completo) ...[
                Icon(Icons.check_circle_rounded, size: 15, color: fg),
                const SizedBox(width: AppSpacing.xs),
              ],
              Text(
                '$label $fatto/$totale',
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          chip('1ª/2ª', draft.titolariCat12, FypRules.titolariCat12),
          chip('3ª/4ª', draft.titolariCat34, FypRules.titolariCat34),
          chip('Panchina', draft.panchina.length, FypRules.maxPanchina),
        ],
      ),
    );
  }

  Widget _buildTitolariList(BuildContext context, LineupDraft draft) {
    if (draft.titolari.isEmpty) {
      return const EmptyState(
        icon: Icons.groups_outlined,
        title: 'Nessun titolare',
        message: 'Promuovi i tuoi 11 dalla tab "Riserve".',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      itemCount: draft.titolari.length,
      itemBuilder: (context, index) {
        final player = draft.titolari[index];
        return PlayerTile(
          player: player,
          showAverage: true,
          trailing: [
            _actionButton(
              Icons.event_seat_rounded,
              AppColors.brandBlue,
              'Sposta in panchina',
              () => _spostaInPanchina(context, player),
            ),
            _actionButton(
              Icons.close_rounded,
              AppColors.error,
              'Sposta tra le riserve',
              () => context.read<LineupBloc>().add(MovePlayerToRiserve(player)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPanchinaList(BuildContext context, LineupDraft draft) {
    if (draft.panchina.isEmpty) {
      return EmptyState(
        icon: Icons.event_seat_outlined,
        title: 'Panchina vuota',
        message:
            'Aggiungi i ${FypRules.maxPanchina} sostituti dalla tab "Riserve".',
      );
    }
    return ReorderableListView.builder(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      itemCount: draft.panchina.length,
      onReorderItem: (oldIndex, newIndex) =>
          context.read<LineupBloc>().add(ReorderPanchina(oldIndex, newIndex)),
      itemBuilder: (context, index) {
        final player = draft.panchina[index];
        return PlayerTile(
          key: ValueKey(player.id),
          player: player,
          orderIndex: index + 1,
          trailing: [
            _actionButton(
              Icons.arrow_upward_rounded,
              AppColors.success,
              'Promuovi titolare',
              () => _promuoviATitolare(context, player),
            ),
            _actionButton(
              Icons.close_rounded,
              AppColors.error,
              'Sposta tra le riserve',
              () => context.read<LineupBloc>().add(MovePlayerToRiserve(player)),
            ),
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.all(AppSpacing.sm),
                child: Icon(
                  Icons.drag_handle_rounded,
                  color: AppColors.textDisabled,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRiserveList(BuildContext context, LineupDraft draft) {
    final riserve = draft.riserve;
    if (riserve.isEmpty) {
      return const EmptyState(
        icon: Icons.done_all_rounded,
        title: 'Tutti schierati',
        message: 'Tutti i giocatori della rosa sono titolari o in panchina.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      itemCount: riserve.length,
      itemBuilder: (context, index) {
        final player = riserve[index];
        return PlayerTile(
          player: player,
          showAverage: true,
          trailing: [
            _actionButton(
              Icons.arrow_upward_rounded,
              AppColors.success,
              'Promuovi titolare',
              () => _promuoviATitolare(context, player),
            ),
            _actionButton(
              Icons.event_seat_rounded,
              AppColors.brandBlue,
              'Sposta in panchina',
              () => _spostaInPanchina(context, player),
            ),
          ],
        );
      },
    );
  }

  /// Testo dell'hint di validazione: dice ESATTAMENTE cosa manca.
  String _hintMancanze(LineupDraft draft) {
    final mancanze = <String>[
      if (draft.slotLiberiCat12 > 0)
        '${draft.slotLiberiCat12} titolari di 1ª/2ª',
      if (draft.slotLiberiCat34 > 0)
        '${draft.slotLiberiCat34} titolari di 3ª/4ª',
      if (!draft.isPanchinaCompleta)
        '${FypRules.maxPanchina - draft.panchina.length} panchinari',
    ];
    if (mancanze.isEmpty) return '';
    return 'Mancano: ${mancanze.join(', ')}.';
  }

  Widget _buildSaveArea(BuildContext context, LineupActive state) {
    final isSaving = state.saveStatus == LineupSaveStatus.saving;
    final draft = state.draft;
    final mostraHint = _mostraHintValidazione && !draft.isLineupValid;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (mostraHint) ...[
            Text(
              _hintMancanze(draft),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.error,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          FilledButton(
            // Sempre attivo (tranne durante il salvataggio): un tap con
            // formazione invalida passa dal ramo di validazione del bloc, che
            // spiega cosa manca (snackbar + enfasi chip + hint).
            onPressed: isSaving
                ? null
                : () => context.read<LineupBloc>().add(SaveLineup(widget.uid)),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              // Durante il salvataggio resta blu: rende visibile lo spinner
              // bianco inline.
              disabledBackgroundColor: AppColors.brandBlue,
            ),
            child: isSaving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text('Salva formazione'),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(
    IconData icon,
    Color color,
    String tooltip,
    VoidCallback onTap,
  ) {
    return IconButton(
      icon: Icon(icon, color: color),
      tooltip: tooltip,
      onPressed: onTap,
    );
  }
}

/// Vista "rosa non pronta" AUTO-RIPARANTE: ascolta il profilo utente e fa
/// ripartire LoadLineup da sola quando il mercato risulta COMPLETATO
/// (rosterCompletato: il mercato salva la bozza una categoria alla volta,
/// una rosa parziale non basta). Mostra il progresso live degli acquisti e
/// la scorciatoia per il Mercato.
class _RosterIncompletoView extends StatefulWidget {
  final String uid;
  const _RosterIncompletoView({required this.uid});

  @override
  State<_RosterIncompletoView> createState() => _RosterIncompletoViewState();
}

class _RosterIncompletoViewState extends State<_RosterIncompletoView> {
  late final Stream<UserModel?> _userStream;
  bool _didInitDeps = false;
  bool _reloadInviato = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Stream creato una sola volta (pattern anti-risottoscrizione della home).
    if (!_didInitDeps) {
      _userStream = AuthServiceScope.of(context).getUserProfile();
      _didInitDeps = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserModel?>(
      stream: _userStream,
      builder: (context, snap) {
        final user = snap.data;
        final rosaPronta =
            user != null &&
            user.rosterCompletato &&
            user.roster.length >= FypRules.totalRosterSize;
        if (rosaPronta && !_reloadInviato) {
          _reloadInviato = true;
          // Fuori dal build: il dispatch fa transitare il bloc su Loading.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              context.read<LineupBloc>().add(LoadLineup(widget.uid));
            }
          });
        }
        if (rosaPronta) {
          return const Center(child: CircularProgressIndicator());
        }
        final acquistati = user?.roster.length ?? 0;
        return EmptyState(
          icon: acquistati == 0
              ? Icons.storefront_outlined
              : Icons.hourglass_top_rounded,
          title: acquistati == 0
              ? 'La tua rosa è vuota'
              : 'Mercato in corso: $acquistati/${FypRules.totalRosterSize}',
          message: acquistati == 0
              ? 'Vai al Mercato per acquistare i tuoi 25 giocatori.'
              : 'Completa la rosa per poter schierare la formazione.',
          action: FilledButton(
            onPressed: () => context.go('/market'),
            child: const Text('Vai al Mercato'),
          ),
        );
      },
    );
  }
}
