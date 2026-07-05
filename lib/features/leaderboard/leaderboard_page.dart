import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Necessario per recuperare l'ID corrente

import '../../core/models/user_model.dart';
import '../../core/theme/app_colors.dart';
import 'bloc/leaderboard_bloc.dart';
import 'bloc/leaderboard_event.dart';
import 'bloc/leaderboard_state.dart';
import 'services/leaderboard_service.dart';
import 'user_detail_page.dart';


import '../../core/services/mock_data_service.dart';

class LeaderboardPage extends StatelessWidget {
  const LeaderboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Recupero l'ID dell'utente attualmente loggato
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    
    return BlocProvider(
      create: (context) => LeaderboardBloc(LeaderboardService())..add(LoadLeaderboard(currentUserId)),
      child: const _LeaderboardView(),
    );
  }
}

class _LeaderboardView extends StatelessWidget {
  const _LeaderboardView();

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('Classifica', style: TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
      ),
      body: BlocBuilder<LeaderboardBloc, LeaderboardState>(
        builder: (context, state) {
          if (state is LeaderboardLoading) {
            return const Center(child: CircularProgressIndicator(color: AppColors.electricBlue));
          }
          
          if (state is LeaderboardError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Errore: ${state.message}', style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.electricBlue),
                    onPressed: () => context.read<LeaderboardBloc>().add(LoadLeaderboard(currentUserId)),
                    child: const Text('Riprova', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            );
          }
          
          
          if (state is LeaderboardLoaded) {
            final topUsers = state.topUsers;
            
            return RefreshIndicator(
              color: AppColors.electricBlue,
              onRefresh: () async => context.read<LeaderboardBloc>().add(LoadLeaderboard(currentUserId)),
              child: Column(
                children: [
                  Expanded(
                    child: topUsers.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            Container(
                              height: MediaQuery.of(context).size.height * 0.7,
                              alignment: Alignment.center,
                              child: Text('Nessuna squadra presente.', style: TextStyle(color: Colors.grey.shade500)),
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16.0),
                          itemCount: topUsers.length,
                          itemBuilder: (context, index) {
                            return _UserLeaderboardCard(
                              user: topUsers[index],
                              position: index + 1,
                            );
                          },
                        ),
                  ),
                  
                  // Sticky Row se l'utente è fuori dalla Top 50
                  if (!state.isCurrentUserInTop && state.currentUserOutsideTop != null && state.currentUserRank != null)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -4))
                        ],
                      ),
                      padding: const EdgeInsets.only(top: 16.0, left: 16.0, right: 16.0, bottom: 24.0),
                      child: SafeArea(
                        top: false,
                        child: _UserLeaderboardCard(
                          user: state.currentUserOutsideTop!,
                          position: state.currentUserRank!,
                          isSticky: true, // Applica uno stile visivo differente
                        ),
                      ),
                    ),
                ],
              ),
            );
          }
          return const SizedBox.shrink();
        },
      ),
            floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await MockDataService.generateMockUsersAndLineups();
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// Widget estratto per evitare duplicazione del codice tra la lista principale e la riga sticky
class _UserLeaderboardCard extends StatelessWidget {
  final UserModel user;
  final int position;
  final bool isSticky;

  const _UserLeaderboardCard({
    required this.user,
    required this.position,
    this.isSticky = false,
  });

  @override
  Widget build(BuildContext context) {
    Color positionColor = Colors.grey.shade400;
    
    // Gestione colori medaglie (le medaglie ci sono solo nella Top 50)
    // Gestione colori medaglie (le medaglie ci sono solo nella Top 50)
    if (!isSticky) {
      if (position == 1) {
        positionColor = AppColors.metallicGold;
      } else if (position == 2) {
        positionColor = const Color(0xFF9A9A9A);
      } else if (position == 3) {
        positionColor = const Color(0xFFCD7F32);
      }
    } else {
      positionColor = AppColors.electricBlue; // Colore per evidenziare l'utente loggato fuori Top 50
    }

    return Padding(
      padding: EdgeInsets.only(bottom: isSticky ? 0 : 12.0),
      child: GestureDetector(
        onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => UserDetailPage(user: user))),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSticky ? AppColors.electricBlue.withValues(alpha: 0.05) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: position <= 3 || isSticky ? positionColor.withValues(alpha: 0.5) : Colors.grey.shade200, 
              width: position <= 3 || isSticky ? 2 : 1
            ),
            boxShadow: [
              if (!isSticky) BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 3))
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40, height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle, 
                  color: positionColor.withValues(alpha: 0.1), 
                  border: Border.all(color: positionColor, width: 2)
                ),
                child: Text('$positionº', style: TextStyle(
                  color: positionColor, 
                  fontWeight: FontWeight.bold, 
                  // Riduciamo il font se la posizione è a 3+ cifre per evitare overflow (es: 154º)
                  fontSize: position > 99 ? 12 : 16)
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.teamName, style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 16), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text('Mister: ${user.username}', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(user.punteggioTotale.toStringAsFixed(1), style: const TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900, fontSize: 20)),
                  Text('PT', style: TextStyle(color: Colors.grey.shade500, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}