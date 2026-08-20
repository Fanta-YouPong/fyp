import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/league_invite.dart';
import '../../core/models/league_model.dart';
import '../../core/services/leagues_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/player_avatar_circle.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeletons.dart';
import 'bloc/league_detail_cubit.dart';
import 'widgets/league_logo_editor.dart';
import 'widgets/league_visuals.dart';

/// Testo che accompagna l'invito condiviso. Uno solo, in un posto solo: se il
/// messaggio cambia deve cambiare ovunque, e riscriverlo a mano nelle due o
/// tre schermate che lo usano è il modo in cui divergono.
const String kInvitoMessaggio =
    'Sfida i tuoi amici e scopri chi ne capisce davvero di ping pong.';

/// Dettaglio di una lega privata.
class LeagueDetailPage extends StatefulWidget {
  const LeagueDetailPage({
    super.key,
    required this.leagueId,
    this.serviceOverride,
    this.uidOverride,
  });

  final String leagueId;
  final LeaguesService? serviceOverride;
  final String? uidOverride;

  @override
  State<LeagueDetailPage> createState() => _LeagueDetailPageState();
}

class _LeagueDetailPageState extends State<LeagueDetailPage> {
  late final LeagueDetailCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = LeagueDetailCubit(
      service: widget.serviceOverride ?? LeaguesService(),
      leagueId: widget.leagueId,
      currentUid:
          widget.uidOverride ?? FirebaseAuth.instance.currentUser?.uid ?? '',
    )..avvia();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: Scaffold(
        appBar: AppBar(title: const Text('Lega')),
        body: SafeArea(
          child: ContentWidth(
            child: BlocConsumer<LeagueDetailCubit, LeagueDetailState>(
              listenWhen: (prima, dopo) =>
                  dopo is LeagueDetailReady && dopo.errore != null,
              listener: (context, state) {
                if (state is! LeagueDetailReady) return;
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(state.errore!)));
              },
              builder: (context, state) => switch (state) {
                LeagueDetailLoading() => const _Scheletro(),
                LeagueDetailUnavailable() => const _NonDisponibile(),
                LeagueDetailError(:final message) => ErrorState(
                  message: message,
                  onRetry: _cubit.avvia,
                ),
                LeagueDetailReady() => _Contenuto(state: state, cubit: _cubit),
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Scheletro extends StatelessWidget {
  const _Scheletro();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(
      horizontal: AppLayout.pagePadding,
      vertical: AppSpacing.lg,
    ),
    child: Column(
      children: [
        SkeletonBox(height: 96),
        SizedBox(height: AppSpacing.lg),
        SkeletonBox(height: 220),
      ],
    ),
  );
}

class _NonDisponibile extends StatelessWidget {
  const _NonDisponibile();

  @override
  Widget build(BuildContext context) => const EmptyState(
    icon: Icons.lock_outline_rounded,
    title: 'Lega non disponibile',
    message:
        'Questa lega è stata archiviata, oppure non ne fai più parte. '
        'Se pensi sia un errore, chiedi a chi la amministra.',
  );
}

class _Contenuto extends StatelessWidget {
  const _Contenuto({required this.state, required this.cubit});

  final LeagueDetailReady state;
  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppLayout.pagePadding,
        vertical: AppSpacing.lg,
      ),
      children: [
        _Intestazione(state: state, cubit: cubit),
        if (state.logoErrore != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _ErroreLogo(messaggio: state.logoErrore!, cubit: cubit),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (state.headToHeadInFormazione) ...[
          _RiquadroFormazione(state: state),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (state.possoAmministrare) ...[
          _SezioneInvito(state: state, cubit: cubit),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (state.league.mode == LeagueMode.points) ...[
          const SectionHeader(title: 'Classifica'),
          _Classifica(state: state, cubit: cubit),
          const SizedBox(height: AppSpacing.lg),
        ],
        SectionHeader(
          title: 'Membri',
          count: '${state.membri.length}/${LeagueRules.maxMembri}',
          complete: state.league.piena,
        ),
        ...state.membri.map(
          (m) => _RigaMembro(membro: m, state: state, cubit: cubit),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (state.mioRuolo != LeagueRole.owner) _BottoneEsci(cubit: cubit),
      ],
    );
  }
}

class _Intestazione extends StatelessWidget {
  const _Intestazione({required this.state, required this.cubit});

  final LeagueDetailReady state;
  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    final lega = state.league;
    final posizione = state.miaPosizione;
    final fondatore = state.membri
        .where((m) => m.role == LeagueRole.owner)
        .map((m) => m.username)
        .firstOrNull;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LeagueLogoEditor(
          name: lega.name,
          logoUrl: lega.logoUrl,
          // Il comando compare solo a owner e admin. Non è la difesa: il
          // permesso lo riverifica `setLeagueLogo` a ogni chiamata.
          modificabile: state.possoAmministrare,
          inCorso: state.logoInCorso,
          onImmagineScelta: cubit.cambiaLogo,
          onRimuovi: cubit.rimuoviLogo,
          size: 64,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(lega.name, style: Theme.of(context).textTheme.titleLarge),
              if (fondatore != null && fondatore.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Fondata da $fondatore',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  LeagueModeChip(mode: lega.mode),
                  LeagueMembersChip(memberCount: lega.memberCount),
                  LeagueStatusChip(status: lega.status),
                  // La posizione compare solo quando esiste davvero: prima del
                  // primo calcolo stagionale non c'è, e un "1°" a tutti sarebbe
                  // una bugia gentile.
                  if (posizione != null)
                    _PillolaPosizione(posizione: posizione),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Esito negativo del solo logo, con il rinvio dello STESSO tentativo.
///
/// Separato dall'errore generale della pagina perché la via d'uscita è diversa:
/// qui «Riprova» non ricarica il dettaglio, rispedisce l'immagine già scelta —
/// con lo stesso identificativo di richiesta, così un rinvio dopo una risposta
/// persa non carica una seconda copia.
class _ErroreLogo extends StatelessWidget {
  const _ErroreLogo({required this.messaggio, required this.cubit});

  final String messaggio;
  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: schema.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: schema.onErrorContainer,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              messaggio,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: schema.onErrorContainer),
            ),
          ),
          TextButton(
            onPressed: cubit.riprovaLogo,
            child: const Text('Riprova'),
          ),
        ],
      ),
    );
  }
}

class _PillolaPosizione extends StatelessWidget {
  const _PillolaPosizione({required this.posizione});

  final int posizione;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        'Sei $posizione°',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.gold,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Stato di una lega a scontri diretti che non è ancora partita.
///
/// Dice cosa manca in modo verificabile — quanti membri e perché il numero
/// deve essere pari — invece di mostrare un calendario o dei match inventati.
/// Come si giocheranno quelle sfide non è ancora deciso, e questa schermata
/// non finge il contrario.
class _RiquadroFormazione extends StatelessWidget {
  const _RiquadroFormazione({required this.state});

  final LeagueDetailReady state;

  @override
  Widget build(BuildContext context) {
    final membri = state.league.memberCount;
    final mancanti = state.league.membriMancantiPerAvvio;
    final dispari = !membri.isEven;

    final requisiti = <(bool, String)>[
      (
        membri >= LeagueRules.minMembriHeadToHead,
        mancanti > 0
            ? 'Almeno ${LeagueRules.minMembriHeadToHead} membri — ne '
                  '${mancanti == 1 ? 'manca 1' : 'mancano $mancanti'}'
            : 'Almeno ${LeagueRules.minMembriHeadToHead} membri',
      ),
      (
        !dispari,
        dispari
            ? 'Numero pari di membri — ora siete $membri'
            : 'Numero pari di membri',
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.hourglass_top_rounded,
                size: 20,
                color: AppColors.warning,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'La competizione non è ancora iniziata',
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(color: AppColors.warning),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ...requisiti.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                children: [
                  Icon(
                    r.$1
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 16,
                    color: r.$1 ? AppColors.successInk : AppColors.textDisabled,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      r.$2,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (state.requisitiHeadToHeadOk)
            Text(
              'I requisiti sono soddisfatti: il calendario delle sfide arriverà '
              'con la prossima versione.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

class _SezioneInvito extends StatelessWidget {
  const _SezioneInvito({required this.state, required this.cubit});

  final LeagueDetailReady state;
  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    if (!state.puoInvitare) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceDim,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(
          state.league.piena
              ? 'La lega è al completo: ${LeagueRules.maxMembri} membri su '
                    '${LeagueRules.maxMembri}. Per invitare qualcuno deve prima '
                    'uscire qualcun altro.'
              : 'Questa lega è archiviata e non accetta nuovi membri.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }

    final invito = state.invitoGenerato;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Invita'),
        if (invito == null)
          OutlinedButton.icon(
            onPressed: state.invitoInCorso ? null : cubit.generaInvito,
            icon: state.invitoInCorso
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.person_add_alt_rounded),
            label: const Text('Genera link d\'invito'),
          )
        else
          _InvitoGenerato(invito: invito, state: state, cubit: cubit),
      ],
    );
  }
}

class _InvitoGenerato extends StatelessWidget {
  const _InvitoGenerato({
    required this.invito,
    required this.state,
    required this.cubit,
  });

  final LeagueInvite invito;
  final LeagueDetailReady state;
  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    final url = invito.url;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.brandBlueSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Chiunque abbia questo link può chiedere di entrare. Condividilo '
            'solo con chi vuoi in lega, e revocalo se finisce dove non deve.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          // Il link è visibile perché è ciò che l'utente sta per mandare: un
          // codice nascosto dietro «Copia» non si può controllare prima di
          // condividerlo. Non finisce nei log — solo negli appunti, su
          // richiesta.
          SelectableText(
            url,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.brandBlueDark,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  // Foglio di condivisione di SISTEMA: copre WhatsApp,
                  // Telegram, mail e tutto il resto senza integrare nessun SDK
                  // di terze parti e senza tracciare dove finisce il link.
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(
                      text:
                          '$kInvitoMessaggio\n\n'
                          'Entra in "${state.league.name}": $url',
                      subject: 'Invito alla lega ${state.league.name}',
                    ),
                  ),
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: const Text('Condividi'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton.outlined(
                tooltip: 'Copia link',
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(ClipboardData(text: url));
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Link copiato')),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton.outlined(
                tooltip: 'Revoca invito',
                onPressed: () async {
                  final ok = await showConfirmDialog(
                    context,
                    title: 'Revocare l\'invito?',
                    message:
                        'Il link smetterà di funzionare per tutti. Chi è già '
                        'entrato resta in lega.',
                    confirmLabel: 'Revoca',
                    destructive: true,
                  );
                  if (ok) await cubit.revocaInvito(invito.inviteId);
                },
                icon: const Icon(Icons.link_off_rounded, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Classifica extends StatelessWidget {
  const _Classifica({required this.state, required this.cubit});

  final LeagueDetailReady state;
  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    if (state.standingsInCorso && state.standings.isEmpty) {
      return const SkeletonBox(height: 160);
    }
    if (state.standingsErrore != null) {
      return ErrorState(
        message: state.standingsErrore!,
        onRetry: cubit.ricaricaStandings,
      );
    }
    if (state.standings.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text(
          'La classifica comparirà dopo il primo calcolo della stagione.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return Column(
      children: state.standings
          .map(
            (s) => _RigaClassifica(standing: s, io: s.uid == state.currentUid),
          )
          .toList(),
    );
  }
}

class _RigaClassifica extends StatelessWidget {
  const _RigaClassifica({required this.standing, required this.io});

  final LeagueStanding standing;
  final bool io;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: io ? AppColors.brandBlueSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: io ? AppColors.brandBlue : AppColors.border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '${standing.rank}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          PlayerAvatarCircle(
            avatarUrl: standing.profileImageUrl ?? '',
            name: standing.username,
            radius: 16,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  standing.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (standing.teamName.isNotEmpty)
                  Text(
                    standing.teamName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          // Chi non ha ancora un punteggio pubblicato mostra "—", mai 0: zero
          // punti e nessun punto sono due cose diverse.
          Text(
            standing.punti == null ? '—' : standing.punti!.toStringAsFixed(1),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}

class _RigaMembro extends StatelessWidget {
  const _RigaMembro({
    required this.membro,
    required this.state,
    required this.cubit,
  });

  final LeagueMember membro;
  final LeagueDetailReady state;
  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    // Il fondatore non si rimuove: cosa succede a una lega senza fondatore è
    // una decisione di prodotto ancora aperta. Nemmeno se stessi, per cui
    // esiste "Esci dalla lega" più in basso.
    final rimuovibile =
        state.puoRimuovereMembri &&
        membro.role != LeagueRole.owner &&
        membro.uid != state.currentUid;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: PlayerAvatarCircle(
        avatarUrl: membro.profileImageUrl ?? '',
        name: membro.username,
      ),
      title: Text(
        membro.username,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        membro.teamName.isEmpty ? membro.role.etichetta : membro.teamName,
      ),
      trailing: rimuovibile
          ? IconButton(
              tooltip: 'Rimuovi dalla lega',
              icon: const Icon(
                Icons.person_remove_outlined,
                color: AppColors.textSecondary,
              ),
              onPressed: () async {
                final ok = await showConfirmDialog(
                  context,
                  title: 'Rimuovere ${membro.username}?',
                  message:
                      'Uscirà dalla lega. Potrà rientrare solo con un nuovo '
                      'invito.',
                  confirmLabel: 'Rimuovi',
                  destructive: true,
                );
                if (ok) await cubit.rimuoviMembro(membro.uid);
              },
            )
          : membro.role == LeagueRole.owner
          ? const Icon(Icons.workspace_premium_rounded, color: AppColors.gold)
          : null,
    );
  }
}

class _BottoneEsci extends StatelessWidget {
  const _BottoneEsci({required this.cubit});

  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () async {
        final ok = await showConfirmDialog(
          context,
          title: 'Uscire dalla lega?',
          message:
              'Non vedrai più la sua classifica. Per rientrare ti servirà un '
              'nuovo invito.',
          confirmLabel: 'Esci',
          destructive: true,
        );
        if (ok) await cubit.esci();
      },
      icon: const Icon(Icons.logout_rounded, size: 18),
      label: const Text('Esci dalla lega'),
      style: TextButton.styleFrom(foregroundColor: AppColors.error),
    );
  }
}
