import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/app_colors.dart';
import 'bloc/leaderboard_bloc.dart';
import 'bloc/leaderboard_event.dart';
import 'bloc/leaderboard_state.dart';
import 'services/leaderboard_service.dart';
import 'user_detail_page.dart';

class LeaderboardPage extends StatelessWidget {
  const LeaderboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => LeaderboardBloc(LeaderboardService())..add(LoadLeaderboard()),
      child: const _LeaderboardView(),
    );
  }
}

class _LeaderboardView extends StatelessWidget {
  const _LeaderboardView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('Classifica Generale', style: TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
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
                    onPressed: () => context.read<LeaderboardBloc>().add(LoadLeaderboard()),
                    child: const Text('Riprova', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            );
          }
          
          if (state is LeaderboardLoaded) {
            final users = state.users;
            
            if (users.isEmpty) {
              return RefreshIndicator(
                color: AppColors.electricBlue,
                onRefresh: () async => context.read<LeaderboardBloc>().add(LoadLeaderboard()),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Container(
                    height: MediaQuery.of(context).size.height * 0.7,
                    alignment: Alignment.center,
                    child: Text('Nessuna squadra presente.', style: TextStyle(color: Colors.grey.shade500)),
                  ),
                ),
              );
            }
            
            return RefreshIndicator(
              color: AppColors.electricBlue,
              onRefresh: () async => context.read<LeaderboardBloc>().add(LoadLeaderboard()),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                itemCount: users.length,
                itemBuilder: (context, index) {
                  final user = users[index];
                  final position = index + 1;
                  
                  Color positionColor = Colors.grey.shade400;
                  if (position == 1) {
                    positionColor = AppColors.metallicGold;
                  } else if (position == 2) {
                    positionColor = const Color(0xFF9A9A9A);
                  } else if (position == 3) {
                    positionColor = const Color(0xFFCD7F32);
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: GestureDetector(
                      onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => UserDetailPage(user: user))),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: position <= 3 ? positionColor.withValues(alpha: 0.5) : Colors.grey.shade200, 
                            width: position <= 3 ? 2 : 1
                          ),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 3))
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
                              child: Text('$positionº', style: TextStyle(color: positionColor, fontWeight: FontWeight.bold, fontSize: 16)),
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
                                // MODIFICA: Ripristinato toStringAsFixed(1) ora che punteggioTotale è correttamente un double
                                Text(user.punteggioTotale.toStringAsFixed(1), style: const TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900, fontSize: 20)),
                                Text('PT', style: TextStyle(color: Colors.grey.shade500, fontSize: 12, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}