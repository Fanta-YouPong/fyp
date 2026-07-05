import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/models/user_model.dart';
import '../../core/models/player_model.dart';
import '../../core/theme/app_colors.dart';
import '../../team/services/lineup_service.dart';
import 'bloc/user_detail_bloc.dart';
import 'bloc/user_detail_event.dart';
import 'bloc/user_detail_state.dart';

class UserDetailPage extends StatelessWidget {
  final UserModel user;

  const UserDetailPage({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => UserDetailBloc(LineupService())..add(LoadUserDetail(user.id)),
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          title: Text(user.teamName, style: const TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
          iconTheme: const IconThemeData(color: Colors.black87),
        ),
        body: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: BlocBuilder<UserDetailBloc, UserDetailState>(
                builder: (context, state) {
                  if (state is UserDetailLoading) {
                    return const Center(child: CircularProgressIndicator(color: AppColors.electricBlue));
                  }

                  if (state is UserDetailError) {
                    return Center(
                      child: Text('Errore: ${state.message}', style: const TextStyle(color: AppColors.rubberRed)),
                    );
                  }

                  if (state is UserDetailLoaded) {
                    final draft = state.draft;

                    if (draft.roster.isEmpty) {
                      return Center(
                        child: Text(
                          'Questa squadra non ha ancora completato il mercato.',
                          style: TextStyle(color: Colors.grey.shade500),
                        ),
                      );
                    }

                    // Se ha completato il mercato ma non ha inserito la formazione,
                    // tutti i giocatori figureranno in automatico come "riserve".
                    return ListView(
                      padding: const EdgeInsets.only(bottom: 24.0),
                      children: [
                        _buildPlayerSection('Titolari (11)', draft.titolari),
                        _buildPlayerSection('Panchina (in ordine di subentro)', draft.panchina, showOrder: true),
                        _buildPlayerSection(
                          draft.titolari.isEmpty ? 'Rosa Completa' : 'Riserve (Non convocati)',
                          draft.riserve,
                        ),
                      ],
                    );
                  }

                  return const SizedBox.shrink();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 1. Header Info Allenatore (Identico a prima, ricicla i dati passati dalla Classifica)
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            const Icon(Icons.account_circle_rounded, size: 60, color: AppColors.electricBlue),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mister: ${user.username}', style: const TextStyle(color: Colors.black87, fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('Punteggio: ${user.punteggioTotale.toStringAsFixed(1)} PT',
                      style: const TextStyle(color: AppColors.electricBlue, fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 2. Metodo helper per costruire dinamicamente le tre sezioni della squadra
  Widget _buildPlayerSection(String title, List<PlayerModel> players, {bool showOrder = false}) {
    if (players.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Text(title, style: TextStyle(color: Colors.grey.shade600, fontSize: 14, fontWeight: FontWeight.w600)),
        ),
        ...players.asMap().entries.map((entry) {
          final index = entry.key;
          final player = entry.value;
          return _buildPlayerCard(player, order: showOrder ? index + 1 : null);
        }),
      ],
    );
  }

  // 3. Singola card del giocatore
  Widget _buildPlayerCard(PlayerModel player, {int? order}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8.0, left: 16.0, right: 16.0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          if (order != null) ...[
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                shape: BoxShape.circle,
              ),
              child: Text('$order', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            const SizedBox(width: 12),
          ],
          CircleAvatar(
            backgroundImage: NetworkImage(player.avatarUrl),
            backgroundColor: AppColors.electricBlue.withValues(alpha: 0.1),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(player.nome, style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                Text('Cat: ${player.categoria}ª ${player.sesso}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              ],
            ),
          ),
          Text('${player.prezzo} CR', style: const TextStyle(color: AppColors.metallicGold, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}