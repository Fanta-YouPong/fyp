import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';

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
    // 1. Recupero dell'ID corrente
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
                            final user = topUsers[index];
                            // 2. Controllo se l'utente della riga è l'utente loggato
                            final isCurrentUser = user.id == currentUserId;

                            return _UserLeaderboardCard(
                              user: user,
                              position: index + 1,
                              isCurrentUser: isCurrentUser, // Passaggio del flag
                            );
                          },
                        ),
                  ),
                  
                  if (!state.isCurrentUserInTop && state.currentUserOutsideTop != null && state.currentUserRank != null)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4))
                        ],
                      ),
                      padding: const EdgeInsets.only(top: 16.0, left: 16.0, right: 16.0, bottom: 24.0),
                      child: SafeArea(
                        top: false,
                        child: _UserLeaderboardCard(
                          user: state.currentUserOutsideTop!,
                          position: state.currentUserRank!,
                          isSticky: true, 
                          isCurrentUser: true, // La riga sticky è per forza l'utente corrente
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

class _UserLeaderboardCard extends StatelessWidget {
  final UserModel user;
  final int position;
  final bool isSticky;
  final bool isCurrentUser; // 3. Nuovo parametro per gestire lo stile

  const _UserLeaderboardCard({
    required this.user,
    required this.position,
    this.isSticky = false,
    this.isCurrentUser = false,
  });

  @override
  Widget build(BuildContext context) {
    Color positionColor = Colors.grey.shade400;
    
    // Assegnazione colori: priorità alle medaglie, poi all'utente corrente
    if (position == 1) {
      positionColor = AppColors.metallicGold;
    } else if (position == 2) {
      positionColor = const Color(0xFF9A9A9A);
    } else if (position == 3) {
      positionColor = const Color(0xFFCD7F32);
    } else if (isCurrentUser) {
      positionColor = AppColors.electricBlue;
    }

    // Unifichiamo la logica visiva: applichiamo lo sfondo e il bordo accentuato 
    // se è l'utente corrente, indipendentemente dal fatto che sia sticky o in Top 50.
    final bool shouldHighlight = isCurrentUser || isSticky;

    return Padding(
      padding: EdgeInsets.only(bottom: isSticky ? 0 : 12.0),
      child: GestureDetector(
        onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => UserDetailPage(user: user))),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: shouldHighlight ? AppColors.electricBlue.withOpacity(0.05) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: position <= 3 || shouldHighlight ? positionColor.withOpacity(0.5) : Colors.grey.shade200, 
              width: position <= 3 || shouldHighlight ? 2 : 1
            ),
            boxShadow: [
              if (!isSticky) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 6, offset: const Offset(0, 3))
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40, height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle, 
                  color: positionColor.withOpacity(0.1), 
                  border: Border.all(color: positionColor, width: 2)
                ),
                child: Text('$positionº', style: TextStyle(
                  color: positionColor, 
                  fontWeight: FontWeight.bold, 
                  fontSize: position > 99 ? 12 : 16)
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            user.teamName, 
                            style: TextStyle(
                              color: Colors.black87, 
                              fontWeight: shouldHighlight ? FontWeight.w900 : FontWeight.bold, 
                              fontSize: 16
                            ), 
                            maxLines: 1, 
                            overflow: TextOverflow.ellipsis
                          ),
                        ),
                        // 4. Badge visivo "TU" per identificazione immediata
                        if (isCurrentUser) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.electricBlue,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'TU',
                              style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Mister: ${user.username}', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    user.punteggioTotale.toStringAsFixed(1), 
                    style: TextStyle(
                      color: shouldHighlight ? AppColors.electricBlue : Colors.black87, 
                      fontWeight: FontWeight.w900, 
                      fontSize: 20
                    )
                  ),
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