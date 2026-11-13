import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/moderation/blocked_users_store.dart';
import '../../core/utils/error_messages.dart';
import '../../core/utils/score_format.dart';
import '../../core/models/user_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/player_avatar_circle.dart';
import '../../core/widgets/report_sheet.dart';
import '../scores/pagelle_logic.dart';
import '../cups/cup_badge.dart';
import '../scores/widgets/pagella_widgets.dart';
import 'bloc/user_detail_bloc.dart';
import 'bloc/user_detail_event.dart';
import 'bloc/user_detail_state.dart';
import 'services/user_giornata_repository.dart';

/// Dettaglio squadra di un altro utente in una bottom sheet modale.
/// Mostra i VOTI REALI della giornata selezionata (dati pubblici), il
/// totale coerente con la classifica e — quando disponibile la proiezione
/// sanificata — subentri/politico per slot. Il caso d'ufficio mostra la
/// card 44 senza giocatori.
Future<void> showUserDetailSheet(BuildContext context, UserModel user) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BlocProvider(
      create: (_) =>
          UserDetailBloc(UserGiornataRepository(), user.id)
            ..add(LoadUserDetail(user.id)),
      child: UserDetailSheet(user: user),
    ),
  );
}

class UserDetailSheet extends StatelessWidget {
  const UserDetailSheet({super.key, required this.user});

  final UserModel user;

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
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppRadius.sheet),
            ),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              _SheetHeader(user: user),
              if (!BlockedUsersScope.isBloccato(context, user.id))
                CupAwardHistory(uid: user.id),
              Expanded(
                child: BlocBuilder<UserDetailBloc, UserDetailState>(
                  builder: (context, state) {
                    if (state is UserDetailLoading) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.brandBlue,
                        ),
                      );
                    }
                    if (state is UserDetailNessunaGiornata) {
                      return _messaggio(
                        'Nessuna giornata calcolata: i voti compariranno '
                        'dopo la prima pubblicazione.',
                      );
                    }
                    if (state is UserDetailError) {
                      return _messaggio(friendlyError(state.message));
                    }
                    if (state is UserDetailLoaded) {
                      return _Contenuto(
                        state: state,
                        scrollController: scrollController,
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

  Widget _messaggio(String testo) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        testo,
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary),
      ),
    ),
  );
}

class _Contenuto extends StatelessWidget {
  const _Contenuto({required this.state, required this.scrollController});

  final UserDetailLoaded state;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final detail = state.detail;
    return Column(
      children: [
        _selettore(context),
        Expanded(
          child: state.loadingGiornata
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.brandBlue),
                )
              : _corpo(context, detail),
        ),
      ],
    );
  }

  Widget _selettore(BuildContext context) {
    final giornate = state.giornate.reversed.toList();
    return SizedBox(
      height: 50,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (var i = 0; i < giornate.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(
                  etichettaGiornata(giornate[i].id) +
                      (i == 0 ? ' · ultima' : ''),
                ),
                selected: giornate[i].id == state.selectedGid,
                onSelected: (_) => context.read<UserDetailBloc>().add(
                  ChangeUserGiornata(giornate[i].id),
                ),
                selectedColor: AppColors.brandBlue.withValues(alpha: 0.15),
                labelStyle: TextStyle(
                  color: giornate[i].id == state.selectedGid
                      ? AppColors.brandBlue
                      : AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _corpo(BuildContext context, UserGiornataDetail detail) {
    if (detail.assente) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Questo utente non ha partecipato a questa giornata.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }
    if (detail.ufficio) {
      // L'entry pubblica non porta `ufficioMotivo`: testo neutro.
      return UfficioView(punteggio: detail.totale);
    }
    if (detail.aPronostici) {
      // Giornata a pronostici: nessuna formazione da mostrare, e la scheda
      // degli altri utenti non è pubblica. Il totale è quello della scheda.
      return ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(16),
        children: [
          _totaleGiornata(detail.totale),
          const SizedBox(height: 12),
          Text(
            'Giornata a pronostici: il punteggio viene dalla scheda di '
            'pronostici, non dalla formazione.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      );
    }

    final usaSlot = detail.slots.isNotEmpty;
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      children: [
        _totaleGiornata(detail.totale),
        const SizedBox(height: 12),
        _titolo('Titolari'),
        if (usaSlot)
          for (final slot in detail.slots)
            PagellaSlotCard(slot: slot, players: detail.players)
        else
          for (final r in detail.titolari)
            PagellaRosterRow(
              player: r.player,
              ruolo: RuoloPagella.titolare,
              voto: r.voto,
            ),
        if (detail.panchina.isNotEmpty) ...[
          const SizedBox(height: 8),
          _titolo('Panchina'),
          for (var i = 0; i < detail.panchina.length; i++)
            PagellaRosterRow(
              player: detail.panchina[i].player,
              ruolo: RuoloPagella.panchina,
              voto: detail.panchina[i].voto,
              order: i + 1,
            ),
        ],
      ],
    );
  }

  Widget _totaleGiornata(double totale) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.brandBlue,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              etichettaGiornata(state.selectedGid),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            formattaPunti(totale),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _titolo(String t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      t,
      style: TextStyle(
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w900,
        fontSize: 14,
      ),
    ),
  );
}

/// Header con i dati già disponibili dalla classifica (nessuna query
/// extra): squadra, mister e totale STAGIONE (la giornata ha il suo
/// totale nel corpo).
class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          // La foto della squadra, come nella riga di classifica da cui si e'
          // aperta la scheda: qui c'era un'icona fissa, e la foto non
          // compariva mai. Utente bloccato: iniziali, come nella riga.
          PlayerAvatarCircle(
            avatarUrl: urlMascherato(
              context,
              user.id,
              user.profileImageUrl ?? '',
            ),
            name: nomeMascherato(context, user.id, user.teamName),
            radius: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nomeMascherato(context, user.id, user.teamName),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  BlockedUsersScope.isBloccato(context, user.id)
                      ? 'Nascosto su questo dispositivo'
                      : 'Mister: ${user.username}',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Lo stesso campo è già scritto con [formattaPunti] in home e nel
              // profilo. Qui usciva `1204.5`, cioè lo stesso numero in due
              // lingue diverse a seconda della schermata.
              Text(
                formattaPunti(user.punteggioTotale),
                style: const TextStyle(
                  color: AppColors.brandBlue,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
              Text(
                'PT stagione',
                style: TextStyle(
                  color: AppColors.textDisabled,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          // Segnala e blocca. Questa scheda è il posto giusto: è l'unico
          // punto dell'app dove si guarda DA VICINO il profilo scelto da
          // un'altra persona — nome squadra, nome utente, immagine. Se
          // qualcosa è offensivo, è qui che lo si vede.
          _MenuModerazione(user: user),
        ],
      ),
    );
  }
}

class _MenuModerazione extends StatelessWidget {
  const _MenuModerazione({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    final store = BlockedUsersScope.maybeOf(context);
    final bloccato = store?.bloccato(user.id) ?? false;
    return PopupMenuButton<String>(
      tooltip: 'Altro',
      icon: Icon(
        Icons.more_vert_rounded,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      onSelected: (voce) async {
        switch (voce) {
          case 'segnala':
            await showReportSheet(
              context,
              target: ReportTarget(
                tipo: ReportTargetType.utente,
                id: user.id,
                nomeVisibile: user.teamName.isEmpty
                    ? user.username
                    : user.teamName,
              ),
            );
          case 'blocca':
            await store?.blocca(user.id);
            if (context.mounted) {
              showAppSnack(
                context,
                'Nome e immagine di questo utente non ti verranno più '
                'mostrati su questo dispositivo.',
                kind: SnackKind.success,
              );
            }
          case 'sblocca':
            await store?.sblocca(user.id);
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'segnala', child: Text('Segnala')),
        if (store != null)
          PopupMenuItem(
            value: bloccato ? 'sblocca' : 'blocca',
            child: Text(bloccato ? 'Sblocca utente' : 'Blocca utente'),
          ),
      ],
    );
  }
}
