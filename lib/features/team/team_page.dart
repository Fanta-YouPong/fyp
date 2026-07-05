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
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('La Mia Squadra',
            style: TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.electricBlue,
          labelColor: AppColors.electricBlue,
          unselectedLabelColor: Colors.grey.shade500,
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
          tabs: const [
            Tab(text: 'TITOLARI'),
            Tab(text: 'PANCHINA'),
            Tab(text: 'DISPONIBILI'),
          ],
        ),
      ),
      body: BlocConsumer<LineupBloc, LineupState>(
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
          }
        },
        builder: (context, state) {
          // Spinner full-body SOLO per il caricamento iniziale: durante il
          // salvataggio la squadra resta visibile (spinner inline nel bottone).
          if (state is LineupLoading) {
            return const Center(child: CircularProgressIndicator(color: AppColors.electricBlue));
          }
          if (state is LineupError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 60, color: AppColors.rubberRed),
                    const SizedBox(height: 16),
                    Text('Errore nel caricamento.\n${state.message}',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => context.read<LineupBloc>().add(LoadLineup(widget.uid)),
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
                    const Icon(Icons.warning_amber_rounded, size: 60, color: Colors.orangeAccent),
                    const SizedBox(height: 16),
                    Text('Roster vuoto.\nVai al Mercato per acquistare i giocatori.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 16)),
                  ],
                ),
              );
            }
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
          return const SizedBox.shrink();
        },
      ),
    );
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
      return _emptyHint('Nessun titolare.\nVai in "Disponibili" e promuovi i tuoi 11.');
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: draft.titolari.length,
      itemBuilder: (context, index) {
        final player = draft.titolari[index];
        return _buildPlayerCard(
          player: player,
          actions: [
            _actionButton(Icons.arrow_downward_rounded, AppColors.rubberRed, 'In riserva',
                () => context.read<LineupBloc>().add(MovePlayerToRiserve(player))),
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
      // MODIFICA QUI: Sostituisci onReorder con onReorderItem
      onReorderItem: (oldIndex, newIndex) =>
          context.read<LineupBloc>().add(ReorderPanchina(oldIndex, newIndex)),
      itemBuilder: (context, index) {
        final player = draft.panchina[index];
        return _buildPlayerCard(
          key: ValueKey(player.id),
          player: player,
          orderIndex: index + 1,
          actions: [
            _actionButton(Icons.close_rounded, AppColors.rubberRed, 'Rimuovi',
                () => context.read<LineupBloc>().add(MovePlayerToRiserve(player))),
            ReorderableDragStartListener(
                index: index, child: const Icon(Icons.drag_handle_rounded, color: Colors.black26)),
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
        return _buildPlayerCard(
          player: player,
          actions: [
            _actionButton(Icons.arrow_upward_rounded, Colors.green, 'Titolare',
                () => context.read<LineupBloc>().add(MovePlayerToTitolari(player))),
            _actionButton(Icons.event_seat_rounded, AppColors.electricBlue, 'In panchina',
                () => context.read<LineupBloc>().add(MovePlayerToPanchina(player))),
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

  Widget _buildPlayerCard({
    Key? key,
    required PlayerModel player,
    required List<Widget> actions,
    int? orderIndex,
  }) {
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 5, offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          if (orderIndex != null) ...[
            SizedBox(
                width: 24,
                child: Text('$orderIndexº',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.bold))),
            const SizedBox(width: 8),
          ],
          CircleAvatar(
              backgroundImage: NetworkImage(player.avatarUrl),
              backgroundColor: AppColors.electricBlue.withValues(alpha: 0.1)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(player.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 15)),
                Text('Cat: ${player.categoria}ª ${player.sesso}',
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
