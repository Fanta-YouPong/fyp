import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/responsive.dart';
import '../../core/utils/score_format.dart';
import '../../core/models/league_invite.dart';
import '../../core/models/league_model.dart';
import '../../core/services/leagues_service.dart';
import '../../core/services/pending_invite_coordinator.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeletons.dart';
import 'bloc/invite_confirmation_cubit.dart';
import 'widgets/league_visuals.dart';
import '../../core/widgets/avviso_chiudibile.dart';

/// Pagina di conferma di un invito.
///
/// È la porta d'ingresso alle leghe private, e l'unico punto in cui un utente
/// vede una lega di cui non fa parte. Mostra abbastanza da poter decidere —
/// stemma, nome, chi invita, modalità, quanti sono — e niente che serva a chi
/// non entrerà mai.
///
/// Non decide NIENTE da sola: sia l'anteprima sia l'ingresso passano dal
/// server, e la seconda chiamata non si fida della prima.
class InviteConfirmationPage extends StatefulWidget {
  const InviteConfirmationPage({
    super.key,
    required this.inviteId,
    this.coordinator,
    this.serviceOverride,
  });

  final String inviteId;
  final PendingInviteCoordinator? coordinator;
  final LeaguesService? serviceOverride;

  @override
  State<InviteConfirmationPage> createState() => _InviteConfirmationPageState();
}

class _InviteConfirmationPageState extends State<InviteConfirmationPage> {
  late final InviteConfirmationCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = InviteConfirmationCubit(
      service: widget.serviceOverride ?? LeaguesService(),
      inviteId: widget.inviteId,
      coordinator: widget.coordinator,
    )..risolvi();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _apriLega(String leagueId) => context.go('/leghe/$leagueId');

  Future<void> _esci() async {
    await _cubit.rinuncia();
    if (!mounted) return;
    // `go` e non `pop`: da un link esterno questa è la prima schermata dello
    // stack, e non c'è niente dietro cui tornare.
    context.go('/leghe');
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocListener<InviteConfirmationCubit, InviteConfirmationState>(
        listenWhen: (_, dopo) => dopo is InviteJoined,
        listener: (context, state) =>
            _apriLega((state as InviteJoined).leagueId),
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Invito'),
            leading: IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: _esci,
            ),
          ),
          body: SafeArea(
            child: ContentWidth(
              maxWidth: AppLayout.formMaxWidth,
              child:
                  BlocBuilder<InviteConfirmationCubit, InviteConfirmationState>(
                    builder: (context, state) => switch (state) {
                      InviteResolving() => const _Scheletro(),
                      InviteResolveFailed(:final message) => ErrorState(
                        message: message,
                        onRetry: _cubit.risolvi,
                      ),
                      InviteInvalid() => _InvitoNonValido(
                        state: state,
                        onEsci: _esci,
                      ),
                      InviteReady() => _Anteprima(
                        state: state,
                        cubit: _cubit,
                        onApriLega: _apriLega,
                        onEsci: _esci,
                      ),
                      // Transitorio: il listener sta già navigando.
                      InviteJoined() => const _Scheletro(),
                    },
                  ),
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
        SkeletonBox(height: 96, width: 96),
        SizedBox(height: AppSpacing.lg),
        SkeletonBox(height: 24),
        SizedBox(height: AppSpacing.sm),
        SkeletonBox(height: 120),
      ],
    ),
  );
}

/// Invito rotto in modo definitivo.
///
/// Non c'è «Riprova»: riprovare non lo aggiusterebbe. C'è però una via
/// d'uscita e l'unica azione che risolve davvero — chiedere un altro link.
class _InvitoNonValido extends StatelessWidget {
  const _InvitoNonValido({required this.state, required this.onEsci});

  final InviteInvalid state;
  final VoidCallback onEsci;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: const BoxDecoration(
                color: AppColors.errorSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.key_off_outlined,
                size: 32,
                color: AppColors.error,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Invito non valido',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              state.message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              onPressed: onEsci,
              child: const Text('Vai alle mie leghe'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Anteprima extends StatelessWidget {
  const _Anteprima({
    required this.state,
    required this.cubit,
    required this.onApriLega,
    required this.onEsci,
  });

  final InviteReady state;
  final InviteConfirmationCubit cubit;
  final void Function(String leagueId) onApriLega;
  final VoidCallback onEsci;

  @override
  Widget build(BuildContext context) {
    final p = state.preview;
    final invitante = p.inviterUsername ?? p.ownerUsername;

    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppLayout.pagePadding,
        vertical: AppSpacing.lg,
      ),
      children: [
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: LeagueLogo(name: p.name, logoUrl: p.logoUrl, size: 96),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          p.name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        if (invitante != null && invitante.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            '$invitante ti invita a entrare',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            LeagueModeChip(mode: p.mode),
            LeagueMembersChip(memberCount: p.memberCount),
            LeagueStatusChip(status: p.status),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Sfida i tuoi amici e scopri chi ne capisce davvero di ping pong.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          p.mode == LeagueMode.headToHead
              ? 'In questa lega si gioca a scontri diretti: sfide uno contro '
                    'uno, ${HeadToHeadPoints.win} punti a vittoria e '
                    '${HeadToHeadPoints.draw} a pareggio.'
              : 'In questa lega vince chi accumula più punti FantaYouPong: '
                    'stesso punteggio della classifica generale, ristretto ai '
                    'membri.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (p.standingsPreview.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _AnteprimaClassifica(righe: p.standingsPreview),
        ],
        const SizedBox(height: AppSpacing.xl),
        _Azione(
          state: state,
          cubit: cubit,
          onApriLega: onApriLega,
          onEsci: onEsci,
        ),
      ],
    );
  }
}

class _AnteprimaClassifica extends StatelessWidget {
  const _AnteprimaClassifica({required this.righe});

  final List<LeagueStanding> righe;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceDim,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Chi comanda', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          ...righe.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${r.rank}',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      r.username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  Text(
                    // Stessa scrittura della classifica che si vedrà entrando
                    // (`league_detail_page`): l'anteprima di una lega non può
                    // scrivere i punti in un altro modo dalla lega stessa.
                    r.punti == null ? '—' : formattaPunti(r.punti!),
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Il blocco di azione, che cambia forma con lo stato di chi guarda.
///
/// Ogni stato ha una via d'uscita concreta: mai un messaggio e un vicolo
/// cieco. Chi è già membro apre la lega, chi ha troppe leghe sa quante ne può
/// avere, chi non è abbonato sa cosa gli manca.
class _Azione extends StatelessWidget {
  const _Azione({
    required this.state,
    required this.cubit,
    required this.onApriLega,
    required this.onEsci,
  });

  final InviteReady state;
  final InviteConfirmationCubit cubit;
  final void Function(String leagueId) onApriLega;
  final VoidCallback onEsci;

  @override
  Widget build(BuildContext context) {
    final leagueId = state.preview.leagueId;

    return switch (state.statoEffettivo) {
      InviteViewerState.joinable => Column(
        children: [
          if (state.erroreJoin != null) ...[
            _Avviso(
              messaggio: state.erroreJoin!,
              colore: AppColors.error,
              sfondo: AppColors.errorSoft,
              icona: Icons.error_outline_rounded,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: state.puoEntrare ? cubit.entra : null,
              child: state.joinInCorso
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Entra nella lega'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(onPressed: onEsci, child: const Text('Non ora')),
        ],
      ),

      InviteViewerState.alreadyMember => Column(
        children: [
          const _Avviso(
            messaggio: 'Sei già in questa lega',
            colore: AppColors.successInk,
            sfondo: AppColors.successSoft,
            icona: Icons.check_circle_outline_rounded,
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => onApriLega(leagueId),
              child: const Text('Apri lega'),
            ),
          ),
        ],
      ),

      InviteViewerState.userAtLeagueLimit => Column(
        children: [
          _Avviso(
            messaggio:
                'Non puoi entrare in altre leghe.\n'
                'Puoi far parte di ${LeagueRules.maxLeaguePerUtente} leghe al '
                'massimo: per accettare questo invito devi prima uscire da '
                'un\'altra.',
            colore: AppColors.warning,
            sfondo: AppColors.warningSoft,
            icona: Icons.block_rounded,
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onEsci,
              child: const Text('Vai alle mie leghe'),
            ),
          ),
        ],
      ),

      InviteViewerState.leagueFull => Column(
        children: [
          _Avviso(
            messaggio:
                'Questa lega è al completo: ha raggiunto i '
                '${LeagueRules.maxMembri} membri. Chiedi a chi la amministra '
                'di avvisarti se si libera un posto.',
            colore: AppColors.warning,
            sfondo: AppColors.warningSoft,
            icona: Icons.groups_rounded,
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onEsci,
              child: const Text('Vai alle mie leghe'),
            ),
          ),
        ],
      ),

      // L'iscrizione non si completa da qui, e la pagina non rimanda
      // altrove: nessun invito a completare qualcosa fuori dall'app. L'invito
      // resta messo da parte, quindi al ritorno questa stessa pagina si
      // riapre da sola con il pulsante attivo.
      InviteViewerState.entitlementMissing => Column(
        children: [
          const _Avviso(
            messaggio:
                'Per partecipare alle leghe private serve l\'iscrizione alla '
                'stagione. L\'invito resta salvato: ti aspetta qui.',
            colore: AppColors.brandBlue,
            sfondo: AppColors.brandBlueSoft,
            icona: Icons.lock_outline_rounded,
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onEsci,
              child: const Text('Ho capito'),
            ),
          ),
        ],
      ),

      // Il motivo del server VINCE sulla frase generica quando c'è: «la
      // competizione è già iniziata» e «la lega è stata sciolta» sono due
      // fatti diversi, e nessuno dei due è «forse è archiviata». Il generico
      // resta per l'anteprima, che quel motivo non ce l'ha: il contratto lo
      // dice esplicitamente, `resolveLeagueInvite` risponde
      // `leagueUnavailable` per entrambi e la distinzione arriva solo dal
      // rifiuto di `joinLeague`.
      InviteViewerState.leagueUnavailable => Column(
        children: [
          _Avviso(
            messaggio:
                state.motivoChiusura ??
                'Questa lega non è più disponibile: potrebbe essere stata '
                    'archiviata da chi la amministra, oppure la sua '
                    'competizione è già iniziata.',
            colore: AppColors.textSecondary,
            sfondo: AppColors.surfaceDim,
            icona: Icons.inventory_2_outlined,
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onEsci,
              child: const Text('Vai alle mie leghe'),
            ),
          ),
        ],
      ),
    };
  }
}

class _Avviso extends StatelessWidget {
  const _Avviso({
    required this.messaggio,
    required this.colore,
    required this.sfondo,
    required this.icona,
  });

  final String messaggio;
  final Color colore;
  final Color sfondo;
  final IconData icona;

  @override
  Widget build(BuildContext context) {
    return AvvisoChiudibile(
      contenuto: messaggio,
      builder: (context, chiudi) => _avviso(context, chiudi),
    );
  }

  Widget _avviso(BuildContext context, VoidCallback chiudi) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: sfondo,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icona, size: 20, color: colore),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              messaggio,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colore),
            ),
          ),
          ChiudiAvvisoButton(color: colore, onPressed: chiudi),
        ],
      ),
    );
  }
}
