import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/user_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/player_tile.dart';
import '../../core/widgets/skeletons.dart';
import '../team/services/lineup_service.dart';
import 'bloc/user_detail_bloc.dart';
import 'bloc/user_detail_event.dart';
import 'bloc/user_detail_state.dart';

/// Apre il dettaglio squadra di un utente della classifica:
/// - compact (telefono): bottom sheet trascinabile;
/// - medium/expanded (tablet/desktop): dialog centrale — niente pattern
///   mobile allargati sul web.
Future<void> showUserDetail(BuildContext context, UserModel user) {
  final content = BlocProvider(
    create: (_) =>
        UserDetailBloc(LineupService())..add(LoadUserDetail(user.id)),
    child: UserDetailContent(user: user),
  );

  if (context.isCompact) {
    return showModalBottomSheet<void>(
      context: context,
      // Root navigator: la sheet deve coprire anche la bottom nav della shell.
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.45,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => PrimaryScrollController(
          controller: scrollController,
          child: content,
        ),
      ),
    );
  }

  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (_) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
        child: content,
      ),
    ),
  );
}

/// Dettaglio squadra: header con i dati già disponibili dalla classifica
/// (nessuna query extra) + sezioni Titolari/Panchina/Riserve dal
/// [UserDetailBloc], che riusa LineupService e LineupDraft reali.
class UserDetailContent extends StatelessWidget {
  final UserModel user;

  const UserDetailContent({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SheetHeader(user: user),
        const Divider(),
        Flexible(
          child: BlocBuilder<UserDetailBloc, UserDetailState>(
            builder: (context, state) {
              if (state is UserDetailLoading) {
                return const SkeletonList(count: 6);
              }

              if (state is UserDetailError) {
                return ErrorState(
                  message: friendlyError(state.message),
                  onRetry: () => context.read<UserDetailBloc>().add(
                    LoadUserDetail(user.id),
                  ),
                );
              }

              if (state is UserDetailLoaded) {
                final draft = state.draft;

                if (draft.roster.isEmpty) {
                  return const EmptyState(
                    icon: Icons.storefront_outlined,
                    title: 'Mercato non completato',
                    message: 'Questa squadra non ha ancora completato la rosa.',
                  );
                }

                // Se ha completato il mercato ma non ha inserito la
                // formazione, tutti i giocatori figurano come "rosa completa".
                return ListView(
                  primary: true,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  children: [
                    ..._buildPlayerSection(context, 'Titolari', draft.titolari),
                    ..._buildPlayerSection(
                      context,
                      'Panchina (in ordine di subentro)',
                      draft.panchina,
                      showOrder: true,
                    ),
                    ..._buildPlayerSection(
                      context,
                      draft.titolari.isEmpty
                          ? 'Rosa completa'
                          : 'Riserve (non convocati)',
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
    );
  }

  List<Widget> _buildPlayerSection(
    BuildContext context,
    String title,
    List players, {
    bool showOrder = false,
  }) {
    if (players.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Text(title, style: Theme.of(context).textTheme.labelMedium),
      ),
      for (var i = 0; i < players.length; i++)
        PlayerTile(
          player: players[i],
          orderIndex: showOrder ? i + 1 : null,
          showPrice: true,
          showAverage: true,
        ),
    ];
  }
}

// Header con i dati già disponibili dalla classifica (nessuna query extra).
class _SheetHeader extends StatelessWidget {
  final UserModel user;

  const _SheetHeader({required this.user});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          const Icon(
            Icons.account_circle_rounded,
            size: 44,
            color: AppColors.brandDark,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.teamName,
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
                style: const TextStyle(
                  color: AppColors.brandDark,
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text('punti', style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
          if (!context.isCompact) ...[
            const SizedBox(width: AppSpacing.sm),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: 'Chiudi',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ],
      ),
    );
  }
}
