import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/user_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/metric_card.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/status_banner.dart';
import 'widgets/incomplete_lineup_card.dart';
import 'widgets/last_matchday_card.dart';
import 'widgets/next_matchday_card.dart';
import 'widgets/rank_info_card.dart';
import 'widgets/top_players_slider.dart';

/// Dashboard: gerarchia esplicita — 1) l'azione richiesta ORA, 2) la
/// prossima giornata, 3) le metriche (posizione/punti), 4) approfondimenti.
class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  late final AuthService _authService;
  late final Stream<UserModel?> _userProfileStream;
  bool _didInitDeps = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Stream creato una sola volta (non in build): evita la ri-sottoscrizione
    // continua dello StreamBuilder che azzerava il saluto a ogni rebuild.
    if (!_didInitDeps) {
      _authService = AuthServiceScope.of(context);
      _userProfileStream = _authService.getUserProfile();
      _didInitDeps = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<UserModel?>(
          stream: _userProfileStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SkeletonList(count: 5);
            }
            if (snapshot.hasError) {
              return const ErrorState(
                message:
                    'Impossibile caricare il profilo. Controlla la connessione.',
              );
            }
            final user = snapshot.data;
            if (user == null) {
              return ErrorState(
                message: 'Nessun profilo utente trovato.',
                onRetry: () => _authService.signOut(),
              );
            }

            final needsMarket =
                user.hasSeenOnboarding && !user.rosterCompletato;

            return ContentWidth(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context, user),
                    const SizedBox(height: AppSpacing.lg),

                    // 1) L'AZIONE RICHIESTA ORA: completare il mercato o
                    //    schierare la formazione (mutuamente esclusive).
                    if (needsMarket) ...[
                      StatusBanner(
                        kind: StatusKind.warning,
                        icon: Icons.storefront_rounded,
                        title: 'Completa la tua rosa',
                        message:
                            'Ti mancano ancora dei giocatori per riempire i 25 '
                            'slot. Senza rosa completa non ricevi punti.',
                        action: FilledButton(
                          onPressed: () => context.go('/market'),
                          child: const Text('Vai al Mercato'),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                    if (user.rosterCompletato)
                      IncompleteLineupCard(uid: user.id),

                    // 2) La prossima giornata (countdown e stato).
                    const NextMatchdayCard(),
                    const SizedBox(height: AppSpacing.xl),

                    // 3) Le metriche.
                    Row(
                      children: [
                        Expanded(
                          child: RankInfoCard(punteggio: user.punteggioTotale),
                        ),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(
                          child: MetricCard(
                            icon: Icons.sports_score_rounded,
                            iconColor: AppColors.brandDark,
                            value: user.punteggioTotale.toStringAsFixed(1),
                            label: 'Punti totali',
                            onTap: () => context.go('/leaderboard'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),

                    // 4) Approfondimenti.
                    LastMatchdayCard(uid: user.id),
                    Text(
                      'I tuoi top player',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TopPlayersSlider(uid: user.id),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, UserModel user) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ciao, ${user.username}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        if (user.teamName.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(user.teamName, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    );
  }
}
