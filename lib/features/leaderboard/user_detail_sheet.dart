import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/models/user_model.dart';
import '../../core/models/player_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/score_colors.dart';
import '../team/services/lineup_service.dart';
import 'bloc/user_detail_bloc.dart';
import 'bloc/user_detail_event.dart';
import 'bloc/user_detail_state.dart';

/// Apre il dettaglio squadra in una bottom sheet modale draggabile
/// (Material 3), al posto della vecchia navigazione a pagina intera.
Future<void> showUserDetailSheet(BuildContext context, UserModel user) {
  return showModalBottomSheet<void>(
    context: context,
    // Root navigator: la sheet deve coprire anche la bottom nav bar della
    // shell, come faceva la vecchia pagina (rootNavigator: true).
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BlocProvider(
      create: (_) => UserDetailBloc(LineupService())..add(LoadUserDetail(user.id)),
      child: UserDetailSheet(user: user),
    ),
  );
}

class UserDetailSheet extends StatelessWidget {
  final UserModel user;

  const UserDetailSheet({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Drag handle (Material 3)
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              _SheetHeader(user: user),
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
                        controller: scrollController,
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
        );
      },
    );
  }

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
          return _PlayerCard(player: player, order: showOrder ? index + 1 : null);
        }),
      ],
    );
  }
}

// Header con i dati già disponibili dalla classifica (nessuna query extra).
class _SheetHeader extends StatelessWidget {
  final UserModel user;

  const _SheetHeader({required this.user});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          const Icon(Icons.account_circle_rounded, size: 48, color: AppColors.electricBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.teamName,
                  style: const TextStyle(color: Colors.black87, fontSize: 18, fontWeight: FontWeight.w900),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text('Mister: ${user.username}', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                user.punteggioTotale.toStringAsFixed(1),
                style: const TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900, fontSize: 20),
              ),
              Text('PT', style: TextStyle(color: Colors.grey.shade500, fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }
}

// Card giocatore: gerarchia visiva con il voto dominante e prezzo de-enfatizzato.
class _PlayerCard extends StatelessWidget {
  final PlayerModel player;
  final int? order;

  const _PlayerCard({required this.player, this.order});

  @override
  Widget build(BuildContext context) {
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
                const SizedBox(height: 2),
                // Prezzo de-enfatizzato: accorpato ai metadati, piccolo e grigio.
                Text(
                  'Cat: ${player.categoria}ª ${player.sesso} · ${player.prezzo} CR',
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _VoteBadge(voto: player.punteggioMedio > 0 ? player.punteggioMedio : null),
        ],
      ),
    );
  }
}

/// Badge "pill" del voto: l'elemento visivamente dominante della card.
/// [voto] null ⇒ SV (senza voto).
class _VoteBadge extends StatelessWidget {
  final double? voto;

  const _VoteBadge({required this.voto});

  @override
  Widget build(BuildContext context) {
    // Copia locale per abilitare la type promotion del campo nullable.
    final voto = this.voto;
    final color = scoreColor(voto);
    final label = voto == null ? 'SV' : voto.toStringAsFixed(1);

    return Container(
      constraints: const BoxConstraints(minWidth: 56),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Text(
        label,
        semanticsLabel: voto == null ? 'Senza voto' : 'Voto $label',
        style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 18),
      ),
    );
  }
}
