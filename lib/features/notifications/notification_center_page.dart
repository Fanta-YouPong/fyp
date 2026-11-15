import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeletons.dart';
import 'bloc/notification_center_cubit.dart';
import 'models/app_notification.dart';
import 'services/notification_navigation_service.dart';
import 'services/notification_repository.dart';
import 'widgets/notification_tile.dart';

/// Centro notifiche interno (rotta full-screen `/notifications`).
class NotificationCenterPage extends StatelessWidget {
  const NotificationCenterPage({super.key, this.repository});

  final NotificationRepository? repository;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      // Difesa: la rotta è dietro auth, ma non diamo per scontato il contesto.
      return const Scaffold(
        body: Center(child: Text('Accedi per vedere le notifiche.')),
      );
    }
    return BlocProvider(
      create: (_) => NotificationCenterCubit(
        uid: uid,
        repository: repository ?? NotificationRepository(),
      )..avvia(),
      child: const _CenterView(),
    );
  }
}

class _CenterView extends StatefulWidget {
  const _CenterView();

  @override
  State<_CenterView> createState() => _CenterViewState();
}

class _CenterViewState extends State<_CenterView> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        context.read<NotificationCenterCubit>().caricaAltre();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _apri(AppNotification n) async {
    final cubit = context.read<NotificationCenterCubit>();
    final nav = NotificationNavigationScope.of(context);
    final lettura = cubit.segnaLetta(n);
    nav.handleTapNotification(n);
    if (!await lettura && mounted) {
      showAppSnack(
        context,
        'Impossibile segnare la notifica come letta.',
        kind: SnackKind.error,
      );
    }
  }

  Future<void> _segnaTutte() async {
    final cubit = context.read<NotificationCenterCubit>();
    if (!await cubit.segnaTutteLette() && mounted) {
      showAppSnack(
        context,
        'Impossibile aggiornare tutte le notifiche. Riprova.',
        kind: SnackKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      // Colori e tipografia dall'AppBarTheme: erano riscritti inline, e
      // questa era una delle sei pagine col titolo blu in peso 900.
      appBar: AppBar(
        title: const Text('Notifiche'),
        actions: [
          BlocBuilder<NotificationCenterCubit, NotificationCenterState>(
            builder: (context, state) {
              final ciSonoNonLette = state.items.any((n) => !n.isRead);
              if (!ciSonoNonLette && !state.hasMore && !state.markingAllRead) {
                return const SizedBox.shrink();
              }
              return TextButton(
                onPressed: state.markingAllRead ? null : _segnaTutte,
                child: Text(
                  state.markingAllRead ? 'Aggiornamento…' : 'Segna tutte',
                ),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<NotificationCenterCubit, NotificationCenterState>(
        builder: (context, state) {
          switch (state.status) {
            case CenterStatus.loading:
              // Scheletro condiviso invece dello spinner nudo: la lista ha
              // gia' la sua forma, e uno spinner al centro di uno schermo
              // vuoto non dice che sta arrivando un elenco.
              return const SkeletonList(count: 6);
            case CenterStatus.error:
              return ErrorState(
                message: 'Non è stato possibile caricare le notifiche.',
                onRetry: () => context.read<NotificationCenterCubit>().avvia(),
              );
            case CenterStatus.ready:
              if (state.items.isEmpty) {
                return const EmptyState(
                  icon: Icons.notifications_off_rounded,
                  title: 'Nessuna notifica',
                  message:
                      'Qui troverai gli aggiornamenti su mercato, formazione, '
                      'punteggi e classifica.',
                );
              }
              return ListView.separated(
                controller: _scroll,
                itemCount: state.items.length + (state.hasMore ? 1 : 0),
                // Il rientro allinea il divisore al testo, non alla
                // pastiglia dell'icona: 40 di pastiglia piu' 12 di gap piu'
                // il padding di pagina.
                separatorBuilder: (_, __) => const Divider(
                  height: 1,
                  indent: AppLayout.pagePadding + 40 + AppSpacing.md,
                ),
                itemBuilder: (context, i) {
                  if (i >= state.items.length) {
                    if (state.loadingMore) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return Center(
                      child: TextButton(
                        onPressed: () => context
                            .read<NotificationCenterCubit>()
                            .caricaAltre(riprova: true),
                        child: Text(
                          state.paginationFailed
                              ? 'Riprova a caricare altre notifiche'
                              : 'Carica altre notifiche',
                        ),
                      ),
                    );
                  }
                  final n = state.items[i];
                  return NotificationTile(
                    notification: n,
                    onTap: () => _apri(n),
                  );
                },
              );
          }
        },
      ),
    );
  }
}
