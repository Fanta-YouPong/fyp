import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/app_snackbar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/league_invite.dart';
import '../../core/models/league_model.dart';
import '../../core/services/leagues_service.dart';
import '../../core/constants/store_links.dart';
import '../../core/moderation/blocked_users_store.dart';
import '../../core/widgets/report_sheet.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/utils/date_format_it.dart';
import '../../core/utils/score_format.dart';
import '../../core/widgets/player_avatar_circle.dart';
import '../../core/widgets/rank_row.dart';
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
        appBar: AppBar(
          title: const Text('Lega'),
          actions: [
            // Nome e stemma della lega sono contenuti scelti da una persona:
            // se sono offensivi serve un gesto per dirlo, e questo e' l'unico
            // posto dove si vedono.
            BlocBuilder<LeagueDetailCubit, LeagueDetailState>(
              builder: (context, state) => state is LeagueDetailReady
                  ? IconButton(
                      tooltip: 'Segnala questa lega',
                      icon: const Icon(Icons.flag_outlined),
                      onPressed: () => showReportSheet(
                        context,
                        target: ReportTarget(
                          tipo: ReportTargetType.lega,
                          id: widget.leagueId,
                          nomeVisibile: state.league.name,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
        body: SafeArea(
          child: ContentWidth(
            child: BlocConsumer<LeagueDetailCubit, LeagueDetailState>(
              listenWhen: (prima, dopo) =>
                  dopo is LeagueDetailReady && dopo.errore != null,
              listener: (context, state) {
                if (state is! LeagueDetailReady) return;
                // Un errore si annuncia come errore: la SnackBar neutra
                // (navy) diceva la stessa cosa di una conferma.
                showAppSnack(context, state.errore!, kind: SnackKind.error);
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      lega.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  // Il nome era un `Text` senza nulla accanto: l'unico modo di
                  // correggere un refuso era rifare la lega da capo.
                  if (state.puoRinominare)
                    IconButton(
                      tooltip: 'Rinomina la lega',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _apriRinomina(context, cubit),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                    ),
                ],
              ),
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
    final tema = Theme.of(context);
    final schema = tema.colorScheme;

    if (!state.puoInvitare) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: schema.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(
          state.league.piena
              ? 'La lega è al completo: ${LeagueRules.maxMembri} membri su '
                    '${LeagueRules.maxMembri}. Per invitare qualcuno deve prima '
                    'uscire qualcun altro.'
              : 'Questa lega è archiviata e non accetta nuovi membri.',
          style: tema.textTheme.bodySmall,
        ),
      );
    }

    final inviti = state.invitiVisibili;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Invita'),
        Text(
          'Chi ha uno di questi codici può chiedere di entrare. Dalli solo a '
          'chi vuoi in lega, e revoca quelli finiti dove non dovevano.',
          style: tema.textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.md),
        // Il comando resta SEMPRE disponibile, e non solo quando non c'è
        // nessun invito. Prima ne esisteva uno per volta perché il client ne
        // sapeva tenere uno solo, non perché il prodotto lo volesse: un codice
        // per il gruppo e uno per la persona a cui lo mandi di persona sono
        // due inviti legittimi, e ora si possono revocare separatamente.
        OutlinedButton.icon(
          onPressed: state.invitoInCorso ? null : cubit.generaInvito,
          icon: state.invitoInCorso
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.person_add_alt_rounded),
          label: Text(
            inviti.isEmpty
                ? 'Genera codice d\'invito'
                : 'Genera un altro codice',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _ElencoInviti(state: state, cubit: cubit),
      ],
    );
  }
}

/// Gli inviti attivi della lega, o il motivo per cui non se ne vede nessuno.
///
/// Distingue tre assenze che si assomigliano e non sono la stessa cosa: la
/// lettura ancora in volo, la lettura fallita (con «Riprova» accanto), e la
/// lega che davvero non ha nessun codice aperto. Mostrarle tutte e tre come un
/// elenco vuoto direbbe «non ci sono inviti» anche quando la risposta era solo
/// che non si è riusciti a chiederlo.
class _ElencoInviti extends StatelessWidget {
  const _ElencoInviti({required this.state, required this.cubit});

  final LeagueDetailReady state;
  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;
    final inviti = state.invitiVisibili;

    if (inviti.isEmpty) {
      if (state.invitiInCorso) return const SkeletonBox(height: 72);
      if (state.invitiErrore != null) {
        return _ErroreInviti(messaggio: state.invitiErrore!, cubit: cubit);
      }
      return Text(
        'Nessun codice attivo. Generane uno e mandalo a chi vuoi in lega.',
        style: tema.textTheme.bodySmall?.copyWith(
          color: schema.onSurfaceVariant,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final invito in inviti) ...[
          _RigaInvito(invito: invito, state: state, cubit: cubit),
          const SizedBox(height: AppSpacing.sm),
        ],
        // La finestra di lettura del server era piena: gli elencati non sono
        // tutti. Tacerlo farebbe leggere un elenco parziale come completo, che
        // è il modo esatto in cui un invito dimenticato resta aperto.
        if (state.invitiTroncati)
          Text(
            'Sono mostrati i codici più recenti: la lega ne ha altri.',
            style: tema.textTheme.bodySmall?.copyWith(
              color: schema.onSurfaceVariant,
            ),
          ),
        // L'elenco c'è già ed è vecchio: si dice, senza toglierlo di mezzo.
        // Gli inviti che si vedono restano revocabili, ed è la cosa che serve.
        if (state.invitiErrore != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: _ErroreInviti(messaggio: state.invitiErrore!, cubit: cubit),
          ),
      ],
    );
  }
}

/// Esito negativo della sola lettura degli inviti, con il suo «Riprova».
class _ErroreInviti extends StatelessWidget {
  const _ErroreInviti({required this.messaggio, required this.cubit});

  final String messaggio;
  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;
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
              style: tema.textTheme.bodySmall?.copyWith(
                color: schema.onErrorContainer,
              ),
            ),
          ),
          TextButton(
            onPressed: () => cubit.ricaricaInviti(),
            child: const Text('Riprova'),
          ),
        ],
      ),
    );
  }
}

/// Una riga dell'elenco: il codice, da quanto esiste, e cosa farne.
///
/// **Non c'è nessuna pastiglia «attivo».** Il server manda solo gli inviti
/// attivi — revocati, scaduti ed esauriti li filtra prima di rispondere —
/// quindi ogni riga che si vede è per costruzione valida e revocabile, e
/// un'etichetta uguale su tutte le righe non distinguerebbe niente.
class _RigaInvito extends StatelessWidget {
  const _RigaInvito({
    required this.invito,
    required this.state,
    required this.cubit,
  });

  final LeagueInviteSummary invito;
  final LeagueDetailReady state;
  final LeagueDetailCubit cubit;

  /// Il messaggio che parte nel foglio di condivisione.
  ///
  /// **Contiene il codice e, come unico indirizzo, gli store.** Nessun link
  /// che trasporti il token: chi lo riceve entra scrivendo il codice nell'app,
  /// e chi l'app non ce l'ha la scarica dal suo store. Nient'altro — e il
  /// fatto che ora il server mandi anche `url` e `deepLink` non cambia la
  /// scelta: quei campi restano fuori dal modello apposta.
  String _messaggioCondiviso() {
    final download = StoreLinks.righeDownload();
    return [
      kInvitoMessaggio,
      '',
      'Entra in "${state.league.name}" con questo codice:',
      invito.inviteId,
      if (download.isNotEmpty) ...['', 'Non hai l\'app?', ...download],
    ].join('\n');
  }

  /// Da quanto esiste e quanto è stato usato, se il server l'ha detto.
  ///
  /// Un invito appena generato non ha ancora nessuno di questi due dati: la
  /// callable di creazione risponde con il token e basta, e la data arriva
  /// solo con la rilettura dell'elenco. Finché non c'è, la riga non inventa
  /// «creato adesso» — semplicemente non porta la seconda riga.
  String? _sottotitolo() {
    final pezzi = <String>[];
    final creato = invito.createdAt;
    if (creato != null) pezzi.add('Creato ${formatTempoFaIt(creato)}');
    if (invito.useCount > 0) {
      pezzi.add(
        invito.useCount == 1
            ? 'usato 1 volta'
            : 'usato ${invito.useCount} volte',
      );
    }
    final autore = _autore();
    if (autore != null) pezzi.add('da $autore');
    return pezzi.isEmpty ? null : pezzi.join(' · ');
  }

  /// Chi ha creato l'invito, ma solo se NON è chi sta guardando.
  ///
  /// «da Marco» accanto al proprio codice sarebbe rumore; accanto a quello di
  /// un altro amministratore è esattamente l'informazione per cui l'elenco
  /// esiste — un invito che non ricordi di aver creato perché non l'hai creato
  /// tu.
  String? _autore() {
    final uid = invito.createdBy;
    if (uid == null || uid.isEmpty || uid == state.currentUid) return null;
    final nome = state.membri
        .where((m) => m.uid == uid)
        .map((m) => m.username)
        .firstOrNull;
    return nome != null && nome.isNotEmpty ? nome : null;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;
    final codice = invito.inviteId;
    final appenaGenerato = state.invitoAppenaGenerato == codice;
    final revocaInCorso = state.revocheInCorso.contains(codice);
    final sottotitolo = _sottotitolo();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        // Il codice appena generato si distingue: è quello che si sta per
        // mandare a qualcuno, e in un elenco di codici che si somigliano tutti
        // ritrovarlo a occhio non sarebbe possibile.
        color: appenaGenerato
            ? schema.primaryContainer
            : schema.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Il codice è VISIBILE, e resta la scelta giusta per la ragione per
          // cui lo era il link prima: ciò che si sta per mandare a qualcuno si
          // deve poter leggere prima di mandarlo. Non finisce nei log: solo
          // negli appunti, e su richiesta.
          SelectableText(
            codice,
            style: tema.textTheme.bodySmall?.copyWith(
              color: appenaGenerato
                  ? schema.onPrimaryContainer
                  : schema.onSurface,
              fontFamily: 'monospace',
            ),
          ),
          if (sottotitolo != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              sottotitolo,
              style: tema.textTheme.bodySmall?.copyWith(
                color: appenaGenerato
                    ? schema.onPrimaryContainer
                    : schema.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                // Il `Builder` non è decorativo: serve il `RenderBox` DEL
                // BOTTONE per ancorare il popover di condivisione su iPad e
                // macOS. Senza, il plugin rifiuta la chiamata e il foglio non
                // si apre — in silenzio, perché nessuno guardava quel Future.
                child: Builder(
                  builder: (context) => FilledButton.icon(
                    // Foglio di condivisione di SISTEMA: copre WhatsApp,
                    // Telegram, mail e tutto il resto senza integrare nessun
                    // SDK di terze parti e senza tracciare dove finisce.
                    onPressed: () async {
                      final box = context.findRenderObject() as RenderBox?;
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await SharePlus.instance.share(
                          ShareParams(
                            text: _messaggioCondiviso(),
                            subject: 'Invito alla lega ${state.league.name}',
                            sharePositionOrigin: box == null
                                ? null
                                : box.localToGlobal(Offset.zero) & box.size,
                          ),
                        );
                      } catch (_) {
                        // Il foglio può rifiutarsi di aprirsi. Prima l'errore
                        // spariva e il bottone sembrava rotto: ora almeno si
                        // sa che c'è il ripiego accanto.
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Condivisione non disponibile: copia il codice.',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.ios_share_rounded, size: 18),
                    label: const Text('Condividi'),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton.outlined(
                tooltip: 'Copia codice',
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(ClipboardData(text: codice));
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Codice copiato')),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton.outlined(
                tooltip: 'Revoca invito',
                // Il secondo tocco non deve partire: `revokeLeagueInvite` non
                // ha una chiave di idempotenza da cui il server riconosca il
                // duplicato, quindi la porta la chiude il client. È PER RIGA,
                // non per pagina: revocare un codice non deve bloccare la
                // revoca di un altro.
                onPressed: revocaInCorso
                    ? null
                    : () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'Revocare l\'invito?',
                          message:
                              'Il codice smetterà di funzionare per tutti. '
                              'Chi è già entrato resta in lega.',
                          confirmLabel: 'Revoca',
                          destructive: true,
                        );
                        if (ok) await cubit.revocaInvito(codice);
                      },
                icon: revocaInCorso
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.key_off_outlined, size: 18),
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
    // RIGA DI CLASSIFICA condivisa: stessa forma della classifica generale,
    // podio compreso. Era una riga a raggio `sm` con il fondo tinto di brand
    // per «sei tu» — un terzo modo di dire la stessa cosa che la classifica
    // generale diceva col 5% di accento e il design dice col navy.
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: RankRow(
        position: standing.rank,
        name: standing.teamName.isEmpty ? standing.username : standing.teamName,
        meta: standing.teamName.isEmpty ? null : 'Mister ${standing.username}',
        // Chi non ha ancora un punteggio pubblicato mostra «—», mai 0: zero
        // punti e nessun punto sono due cose diverse.
        score: standing.punti == null ? '—' : formattaPunti(standing.punti!),
        avatarUrl: standing.profileImageUrl ?? '',
        isMe: io,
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

    // Il nome e la foto sono scelti dalla persona, quindi sono la parte
    // segnalabile e mascherabile. Il ruolo no: è un fatto della lega.
    final bloccato = BlockedUsersScope.isBloccato(context, membro.uid);
    final nome = nomeMascherato(context, membro.uid, membro.username);
    final proprio = membro.uid == state.currentUid;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: PlayerAvatarCircle(
        avatarUrl: urlMascherato(
          context,
          membro.uid,
          membro.profileImageUrl ?? '',
        ),
        name: nome,
      ),
      title: Text(nome, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        bloccato
            ? 'Nascosto su questo dispositivo · ${membro.role.etichetta}'
            : (membro.teamName.isEmpty
                  ? membro.role.etichetta
                  : membro.teamName),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!rimuovibile && membro.role == LeagueRole.owner)
            const Icon(Icons.workspace_premium_rounded, color: AppColors.gold),
          if (rimuovibile)
            IconButton(
              tooltip: 'Rimuovi dalla lega',
              icon: const Icon(
                Icons.person_remove_outlined,
                color: AppColors.textSecondary,
              ),
              onPressed: () async {
                final ok = await showConfirmDialog(
                  context,
                  title: 'Rimuovere $nome?',
                  message:
                      'Uscirà dalla lega. Potrà rientrare solo con un nuovo '
                      'invito.',
                  confirmLabel: 'Rimuovi',
                  destructive: true,
                );
                if (ok) await cubit.rimuoviMembro(membro.uid);
              },
            ),
          // Segnalare sé stessi non ha senso e occuperebbe spazio per nulla.
          if (!proprio) _MenuMembro(membro: membro, nome: nome),
        ],
      ),
    );
  }
}

/// Segnala o nascondi un membro della lega.
///
/// Una lega privata è il posto dove si sta più a lungo davanti al nome scelto
/// da qualcun altro: se qualcosa è offensivo, deve esserci un gesto qui e non
/// solo in classifica.
class _MenuMembro extends StatelessWidget {
  const _MenuMembro({required this.membro, required this.nome});

  final LeagueMember membro;
  final String nome;

  @override
  Widget build(BuildContext context) {
    final store = BlockedUsersScope.maybeOf(context);
    final bloccato = store?.bloccato(membro.uid) ?? false;
    return PopupMenuButton<String>(
      tooltip: 'Altro',
      icon: Icon(
        Icons.more_vert_rounded,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      onSelected: (voce) async {
        switch (voce) {
          case 'segnala':
            await showReportSheet(
              context,
              target: ReportTarget(
                tipo: ReportTargetType.utente,
                id: membro.uid,
                nomeVisibile: nome,
              ),
            );
          case 'blocca':
            await store?.blocca(membro.uid);
          case 'sblocca':
            await store?.sblocca(membro.uid);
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

class _BottoneEsci extends StatelessWidget {
  const _BottoneEsci({required this.cubit});

  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () async {
        // Il router si prende PRIMA dei due await (conferma e uscita): dopo,
        // questo context può già non essere più montato.
        final router = GoRouter.of(context);
        final ok = await showConfirmDialog(
          context,
          title: 'Uscire dalla lega?',
          message:
              'Non vedrai più la sua classifica. Per rientrare ti servirà un '
              'nuovo invito.',
          confirmLabel: 'Esci',
          destructive: true,
        );
        if (!ok) return;
        // Si va via SOLO a uscita confermata dal server. Se fallisce si resta
        // qui, con il messaggio: portare l'utente alla lista dopo un'uscita
        // non riuscita gli racconterebbe una cosa falsa. Stessa destinazione e
        // stesso verbo dell'ingresso riuscito (InviteConfirmationPage): la
        // lista è la casa delle leghe, e ci si arriva anche senza cronologia
        // da cui tornare, per esempio da un link aperto da fuori.
        if (await cubit.esci()) router.go('/leghe');
      },
      icon: const Icon(Icons.logout_rounded, size: 18),
      label: const Text('Esci dalla lega'),
      style: TextButton.styleFrom(foregroundColor: AppColors.error),
    );
  }
}

/// Apre la finestra di rinomina e annuncia l'esito.
///
/// Il nome nuovo NON viene scritto nella pagina da qui: la pagina lo riceve
/// dallo stream della lega, come ogni altro cambiamento. Quello che torna
/// serve solo a dirlo a chi ha rinominato — ed è il nome NORMALIZZATO dal
/// server, che può non essere quello digitato (spazi ai bordi, spazi doppi).
Future<void> _apriRinomina(
  BuildContext context,
  LeagueDetailCubit cubit,
) async {
  // Il messenger si cattura PRIMA dell'await: dopo, il `BuildContext` non è
  // più garantito valido e usarlo è il difetto che questa regola esiste per
  // impedire.
  final messenger = ScaffoldMessenger.of(context);
  final stato = cubit.state;
  if (stato is! LeagueDetailReady) return;

  final nuovo = await showDialog<String>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: _DialogoRinomina(nomeAttuale: stato.league.name),
    ),
  );
  if (nuovo == null || nuovo.isEmpty) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('La lega ora si chiama «$nuovo»')));
}

/// Rinomina della lega.
///
/// Il comando compare solo a owner e admin, e solo se la lega non è
/// archiviata. Non è la difesa: `renameLeague` riverifica il ruolo a ogni
/// chiamata e rifiuta comunque una lega archiviata — qui si evita soltanto di
/// offrire un comando che può solo fallire.
class _DialogoRinomina extends StatefulWidget {
  const _DialogoRinomina({required this.nomeAttuale});

  final String nomeAttuale;

  @override
  State<_DialogoRinomina> createState() => _DialogoRinominaState();
}

class _DialogoRinominaState extends State<_DialogoRinomina> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.nomeAttuale,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _salva() async {
    // Catturati prima dell'await, per la stessa ragione di [_apriRinomina].
    final navigator = Navigator.of(context);
    final cubit = context.read<LeagueDetailCubit>();
    final nuovo = await cubit.rinomina(_controller.text);
    // `null` = rifiutata: l'errore è già nello stato e si legge sotto il
    // campo, dove c'è il testo da correggere. La finestra resta aperta.
    if (nuovo != null) navigator.pop(nuovo);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return BlocBuilder<LeagueDetailCubit, LeagueDetailState>(
      builder: (context, state) {
        final inCorso = state is LeagueDetailReady && state.rinominaInCorso;
        final errore = state is LeagueDetailReady ? state.rinominaErrore : null;
        return AlertDialog(
          title: const Text('Rinomina la lega'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _controller,
                autofocus: true,
                enabled: !inCorso,
                maxLength: LeagueRules.nomeMaxCaratteri,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Nome della lega',
                  errorText: errore,
                ),
                onSubmitted: inCorso ? null : (_) => _salva(),
              ),
              Text(
                'Il nome nuovo lo vedranno tutti i membri, anche nell\'elenco '
                'delle loro leghe.',
                style: tema.textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: inCorso ? null : () => Navigator.of(context).pop(),
              child: const Text('Annulla'),
            ),
            FilledButton(
              // Il doppio tocco si ferma qui e nel cubit: `renameLeague` non
              // porta `clientRequestId`, quindi il server non ha modo di
              // riconoscere il duplicato.
              onPressed: inCorso ? null : _salva,
              child: inCorso
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Salva'),
            ),
          ],
        );
      },
    );
  }
}
