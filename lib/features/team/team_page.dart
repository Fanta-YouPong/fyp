import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/app_colors.dart';
import '../../core/services/auth_service.dart';
import '../../core/constants/fyp_rules.dart';
import '../../core/models/player_model.dart';
import 'bloc/lineup_bloc.dart';
import 'bloc/lineup_event.dart';
import 'bloc/lineup_state.dart';
import 'models/lineup_draft.dart';
import 'services/lineup_service.dart';
import 'widgets/add_cta.dart';
import 'widgets/lineup_selector_page.dart';
import 'widgets/player_row.dart';
import 'widgets/swap_sheet.dart';

class TeamPage extends StatelessWidget {
  const TeamPage({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = AuthServiceScope.of(context).currentUser?.uid;
    if (uid == null) return const Center(child: Text('Errore di autenticazione'));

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

  /// Modalità della pagina, decisa al PRIMO caricamento (A1, niente flip
  /// durante l'editing): composizione guidata a sezioni se la formazione è
  /// incompleta, gestione a tab se completa. Si passa alle tab solo quando
  /// la formazione viene completata (chiusura selettore o save riuscito).
  /// null = primo LineupActive non ancora arrivato.
  bool? _guidedMode;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LineupBloc, LineupState>(
      listener: (context, state) {
        if (state is LineupActive && state.errorMessage != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: AppColors.rubberRed));
        } else if (state is LineupActive &&
            state.saveStatus == LineupSaveStatus.success) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(
                content: Text('Formazione salvata con successo!'),
                backgroundColor: Colors.green));
          // Dopo un salvataggio riuscito la composizione guidata ha finito
          // il suo compito: si passa alla gestione a tab.
          if (_guidedMode == true &&
              state.draft.isTitolariCompleti &&
              state.draft.isPanchinaCompleta) {
            setState(() => _guidedMode = false);
          }
        }
      },
      builder: (context, state) {
        if (state is LineupActive) {
          _guidedMode ??= !(state.draft.isTitolariCompleti &&
              state.draft.isPanchinaCompleta);
        }
        final guided = _guidedMode == true;
        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            title: Text(guided ? 'Componi la Squadra' : 'La Mia Squadra',
                style: const TextStyle(
                    color: AppColors.electricBlue,
                    fontWeight: FontWeight.w900)),
            bottom: guided
                ? null
                : TabBar(
                    controller: _tabController,
                    indicatorColor: AppColors.electricBlue,
                    labelColor: AppColors.electricBlue,
                    unselectedLabelColor: Colors.grey.shade500,
                    indicatorWeight: 3,
                    labelStyle: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 12.5),
                    tabs: const [
                      Tab(text: 'TITOLARI'),
                      Tab(text: 'PANCHINA'),
                      Tab(text: 'DISPONIBILI'),
                    ],
                  ),
          ),
          body: _buildBody(context, state),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, LineupState state) {
    // Spinner full-body SOLO per il caricamento iniziale: durante il
    // salvataggio la squadra resta visibile (spinner inline nel bottone).
    if (state is LineupLoading) {
      return const Center(
          child: CircularProgressIndicator(color: AppColors.electricBlue));
    }
    if (state is LineupError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded,
                  size: 60, color: AppColors.rubberRed),
              const SizedBox(height: 16),
              Text('Errore nel caricamento.\n${state.message}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600)),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () =>
                    context.read<LineupBloc>().add(LoadLineup(widget.uid)),
                child: const Text('Riprova'),
              ),
            ],
          ),
        ),
      );
    }
    if (state is LineupActive) {
      final draft = state.draft;
      if (draft.roster.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.warning_amber_rounded,
                  size: 60, color: Colors.orangeAccent),
              const SizedBox(height: 16),
              Text('Roster vuoto.\nVai al Mercato per acquistare i giocatori.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: Colors.grey.shade600, fontSize: 16)),
            ],
          ),
        );
      }
      return _guidedMode == true
          ? _buildGuidedFlow(context, state)
          : _buildTabsFlow(context, state);
    }
    return const SizedBox.shrink();
  }

  // ---------------------------------------------------------------------
  // Composizione guidata: un solo scroll a sezioni con CTA verso il
  // selettore full-screen.
  // ---------------------------------------------------------------------

  Widget _buildGuidedFlow(BuildContext context, LineupActive state) {
    final draft = state.draft;
    return Column(
      children: [
        _buildRequirementsBar(draft),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _buildSectionHeader('Titolari',
                  '${draft.titolari.length}/${FypRules.totalTitolari}'),
              for (final player in draft.titolari)
                PlayerRow(
                  player: player,
                  actions: [
                    _actionButton(Icons.close_rounded, AppColors.rubberRed,
                        'Rimuovi',
                        () => context
                            .read<LineupBloc>()
                            .add(MovePlayerToRiserve(player))),
                  ],
                ),
              if (!draft.isTitolariCompleti)
                AddCta(
                  label: 'Aggiungi titolari',
                  sublabel:
                      '${FypRules.titolariCat12} di 1ª/2ª + ${FypRules.titolariCat34} di 3ª/4ª',
                  onTap: () => _openSelector(context, SelectorMode.titolari),
                ),
              const SizedBox(height: 8),
              _buildSectionHeader('Panchina',
                  '${draft.panchina.length}/${FypRules.maxPanchina}'),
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
                    return PlayerRow(
                      key: ValueKey(player.id),
                      player: player,
                      orderIndex: index + 1,
                      actions: [
                        _actionButton(Icons.close_rounded, AppColors.rubberRed,
                            'Rimuovi',
                            () => context
                                .read<LineupBloc>()
                                .add(MovePlayerToRiserve(player))),
                        ReorderableDragStartListener(
                            index: index,
                            child: const Icon(Icons.drag_handle_rounded,
                                color: Colors.black26)),
                      ],
                    );
                  },
                ),
              if (!draft.isPanchinaCompleta)
                AddCta(
                  label: 'Aggiungi panchinari',
                  sublabel:
                      'Fino a ${FypRules.maxPanchina} sostituti in ordine di subentro',
                  onTap: () => _openSelector(context, SelectorMode.panchina),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        _buildSaveButton(context, state),
      ],
    );
  }

  Widget _buildSectionHeader(String title, String count) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Row(
        children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: Colors.black87)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
                color: AppColors.electricBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10)),
            child: Text(count,
                style: const TextStyle(
                    color: AppColors.electricBlue,
                    fontWeight: FontWeight.w900,
                    fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Future<void> _openSelector(BuildContext context, SelectorMode mode) async {
    final bloc = context.read<LineupBloc>();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      // Il route ha un context nuovo: senza value il bloc non è raggiungibile.
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: LineupSelectorPage(uid: widget.uid, initialMode: mode),
      ),
    ));
    // Al rientro con formazione completa si passa alla gestione a tab (A1).
    if (!mounted) return;
    final s = bloc.state;
    if (_guidedMode == true &&
        s is LineupActive &&
        s.draft.isTitolariCompleti &&
        s.draft.isPanchinaCompleta) {
      setState(() => _guidedMode = false);
    }
  }

  // ---------------------------------------------------------------------
  // Gestione a tab (formazione completa): promozioni/declassamenti con
  // scambio guidato quando il reparto di destinazione è pieno.
  // ---------------------------------------------------------------------

  Widget _buildTabsFlow(BuildContext context, LineupActive state) {
    final draft = state.draft;
    return Column(
      children: [
        _buildRequirementsBar(draft),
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
        _buildSaveButton(context, state),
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
          context: context, bloc: bloc, entrante: player, versoTitolari: true);
    }
  }

  /// Sposta in panchina, o apre lo scambio se la panchina è piena.
  void _spostaInPanchina(BuildContext context, PlayerModel player) {
    final bloc = context.read<LineupBloc>();
    final s = bloc.state;
    if (s is! LineupActive) return;
    if (s.draft.isPanchinaCompleta) {
      showSwapSheet(
          context: context, bloc: bloc, entrante: player, versoTitolari: false);
    } else {
      bloc.add(MovePlayerToPanchina(player));
    }
  }

  Widget _buildRequirementsBar(LineupDraft draft) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: draft.isLineupValid
                  ? Colors.green.shade300
                  : AppColors.rubberRed.withValues(alpha: 0.5),
              width: 1.5),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 4))
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildRequirementBadge('1ª/2ª Categoria', '${draft.titolariCat12}/${FypRules.titolariCat12}',
                draft.titolariCat12 == FypRules.titolariCat12),
            _buildRequirementBadge('3ª/4ª Categoria', '${draft.titolariCat34}/${FypRules.titolariCat34}',
                draft.titolariCat34 == FypRules.titolariCat34),
            _buildRequirementBadge('Titolari', '${draft.titolari.length}/${FypRules.totalTitolari}',
                draft.titolari.length == FypRules.totalTitolari),
            _buildRequirementBadge('Panchina', '${draft.panchina.length}/${FypRules.maxPanchina}',
                draft.panchina.length == FypRules.maxPanchina),
          ],
        ),
      ),
    );
  }

  Widget _buildTitolariList(BuildContext context, LineupDraft draft) {
    if (draft.titolari.isEmpty) {
      return _emptyHint(
          'Nessun titolare.\nPromuovi i tuoi 11 dai "Disponibili".');
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: draft.titolari.length,
      itemBuilder: (context, index) {
        final player = draft.titolari[index];
        return PlayerRow(
          player: player,
          actions: [
            _actionButton(Icons.event_seat_rounded, AppColors.electricBlue,
                'In panchina', () => _spostaInPanchina(context, player)),
            _actionButton(Icons.close_rounded, AppColors.rubberRed,
                'Tra i disponibili',
                () => context
                    .read<LineupBloc>()
                    .add(MovePlayerToRiserve(player))),
          ],
        );
      },
    );
  }

  Widget _buildPanchinaList(BuildContext context, LineupDraft draft) {
    if (draft.panchina.isEmpty) {
      return _emptyHint('Panchina vuota.\nAggiungi fino a ${FypRules.maxPanchina} sostituti dai "Disponibili".');
    }
    return ReorderableListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: draft.panchina.length,
      onReorderItem: (oldIndex, newIndex) =>
          context.read<LineupBloc>().add(ReorderPanchina(oldIndex, newIndex)),
      itemBuilder: (context, index) {
        final player = draft.panchina[index];
        return PlayerRow(
          key: ValueKey(player.id),
          player: player,
          orderIndex: index + 1,
          actions: [
            _actionButton(Icons.arrow_upward_rounded, Colors.green, 'Titolare',
                () => _promuoviATitolare(context, player)),
            _actionButton(Icons.close_rounded, AppColors.rubberRed,
                'Tra i disponibili',
                () => context
                    .read<LineupBloc>()
                    .add(MovePlayerToRiserve(player))),
            ReorderableDragStartListener(
                index: index,
                child: const Icon(Icons.drag_handle_rounded,
                    color: Colors.black26)),
          ],
        );
      },
    );
  }

  Widget _buildRiserveList(BuildContext context, LineupDraft draft) {
    final riserve = draft.riserve;
    if (riserve.isEmpty) {
      return _emptyHint('Tutti i giocatori della rosa sono schierati.');
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: riserve.length,
      itemBuilder: (context, index) {
        final player = riserve[index];
        return PlayerRow(
          player: player,
          actions: [
            _actionButton(Icons.arrow_upward_rounded, Colors.green, 'Titolare',
                () => _promuoviATitolare(context, player)),
            _actionButton(Icons.event_seat_rounded, AppColors.electricBlue,
                'In panchina', () => _spostaInPanchina(context, player)),
          ],
        );
      },
    );
  }

  Widget _buildSaveButton(BuildContext context, LineupActive state) {
    final draft = state.draft;
    final isSaving = state.saveStatus == LineupSaveStatus.saving;
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: ElevatedButton(
        onPressed: (draft.isLineupValid && !isSaving)
            ? () => context.read<LineupBloc>().add(SaveLineup(widget.uid))
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.electricBlue,
          // Durante il salvataggio resta blu: rende visibile lo spinner
          // bianco e distingue "sta salvando" da "formazione non valida".
          disabledBackgroundColor:
              isSaving ? AppColors.electricBlue : Colors.grey.shade300,
          minimumSize: const Size(double.infinity, 56),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: isSaving
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
            : const Text('SALVA FORMAZIONE',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16)),
      ),
    );
  }

  Widget _emptyHint(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
        ),
      );

  Widget _actionButton(IconData icon, Color color, String tooltip, VoidCallback onTap) {
    return IconButton(icon: Icon(icon, color: color), tooltip: tooltip, onPressed: onTap);
  }

  Widget _buildRequirementBadge(String label, String value, bool isValid) {
    final color = isValid ? Colors.green.shade600 : AppColors.rubberRed;
    return Column(
      children: [
        Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold)),
        Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
