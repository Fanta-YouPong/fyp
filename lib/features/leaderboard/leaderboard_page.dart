import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/user_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeletons.dart';
import 'bloc/leaderboard_bloc.dart';
import 'bloc/leaderboard_event.dart';
import 'bloc/leaderboard_state.dart';
import 'services/leaderboard_service.dart';
import 'user_detail_sheet.dart';

/// Classifica: il PUNTEGGIO è il dato dominante. L'utente loggato è sempre
/// individuabile (badge "Tu" + riga sticky se fuori dalla top 50).
class LeaderboardPage extends StatelessWidget {
  const LeaderboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUserId = AuthServiceScope.of(context).currentUser?.uid ?? '';

    return BlocProvider(
      create: (context) =>
          LeaderboardBloc(LeaderboardService())
            ..add(LoadLeaderboard(currentUserId)),
      child: _LeaderboardView(currentUserId: currentUserId),
    );
  }
}

class _LeaderboardView extends StatelessWidget {
  final String currentUserId;

  const _LeaderboardView({required this.currentUserId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Classifica')),
      body: BlocBuilder<LeaderboardBloc, LeaderboardState>(
        builder: (context, state) {
          if (state is LeaderboardLoading) {
            return const ContentWidth(child: SkeletonList(count: 10));
          }

          if (state is LeaderboardError) {
            return ErrorState(
              message: friendlyError(state.message),
              onRetry: () => context.read<LeaderboardBloc>().add(
                LoadLeaderboard(currentUserId),
              ),
            );
          }

          if (state is LeaderboardLoaded) {
            final topUsers = state.topUsers;

            return RefreshIndicator(
              onRefresh: () async => context.read<LeaderboardBloc>().add(
                LoadLeaderboard(currentUserId),
              ),
              child: ContentWidth(
                child: Column(
                  children: [
                    Expanded(
                      child: topUsers.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: const [
                                SizedBox(height: 120),
                                EmptyState(
                                  icon: Icons.leaderboard_outlined,
                                  title: 'Classifica vuota',
                                  message: 'Nessuna squadra iscritta per ora.',
                                ),
                              ],
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              itemCount: topUsers.length,
                              itemBuilder: (context, index) {
                                final user = topUsers[index];
                                return _UserLeaderboardCard(
                                  user: user,
                                  position: index + 1,
                                  isCurrentUser: user.id == currentUserId,
                                );
                              },
                            ),
                    ),
                    if (!state.isCurrentUserInTop &&
                        state.currentUserOutsideTop != null &&
                        state.currentUserRank != null)
                      Container(
                        decoration: const BoxDecoration(
                          color: AppColors.surface,
                          border: Border(
                            top: BorderSide(color: AppColors.border),
                          ),
                        ),
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.lg,
                          AppSpacing.lg,
                          AppSpacing.xl,
                        ),
                        child: SafeArea(
                          top: false,
                          child: _UserLeaderboardCard(
                            user: state.currentUserOutsideTop!,
                            position: state.currentUserRank!,
                            isSticky: true,
                            isCurrentUser: true,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

class _UserLeaderboardCard extends StatelessWidget {
  final UserModel user;
  final int position;
  final bool isSticky;
  final bool isCurrentUser;

  const _UserLeaderboardCard({
    required this.user,
    required this.position,
    this.isSticky = false,
    this.isCurrentUser = false,
  });

  @override
  Widget build(BuildContext context) {
    // Podio: token dedicati; utente corrente: blu di brand.
    final (Color positionColor, Color positionBg) = switch (position) {
      1 => (AppColors.gold, AppColors.goldSoft),
      2 => (AppColors.silver, AppColors.silverSoft),
      3 => (AppColors.bronze, AppColors.bronzeSoft),
      _ =>
        isCurrentUser
            ? (AppColors.brandDark, AppColors.brandBlueSoft)
            : (AppColors.textSecondary, AppColors.surfaceDim),
    };

    final highlight = isCurrentUser || isSticky;

    return Padding(
      padding: EdgeInsets.only(bottom: isSticky ? 0 : AppSpacing.md),
      child: Material(
        color: highlight ? AppColors.brandBlueSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          onTap: () => showUserDetail(context, user),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: position <= 3 || highlight
                    ? positionColor.withValues(alpha: 0.5)
                    : AppColors.border,
                width: position <= 3 || highlight ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: positionBg,
                    border: Border.all(color: positionColor, width: 1.5),
                  ),
                  child: Text(
                    '$position°',
                    style: TextStyle(
                      color: positionColor,
                      fontWeight: FontWeight.w800,
                      fontSize: position > 99 ? 11 : 14,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.teamName,
                              style: Theme.of(context).textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isCurrentUser) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.brandDark,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                              child: const Text(
                                'Tu',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Mister: ${user.username}',
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      user.punteggioTotale.toStringAsFixed(1),
                      style: TextStyle(
                        color: highlight
                            ? AppColors.brandDark
                            : AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      'punti',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(width: AppSpacing.xs),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textDisabled,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
