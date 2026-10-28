import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/local_block_action.dart';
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
import 'widgets/h2h_board.dart';
import 'widgets/league_logo_editor.dart';
import 'widgets/league_visuals.dart';
import '../../core/widgets/avviso_chiudibile.dart';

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
        // SCONTRI DIRETTI. Tre superfici, in quest'ordine: il proprio
        // incontro (la domanda per cui si apre la pagina), la classifica (la
        // seconda), il calendario di tutti (la terza, ed e' la piu' lunga —
        // sta in fondo).
        if (state.headToHeadAvviata) ..._sezioniH2H(context, state),
        SectionHeader(
          title: 'Membri',
          count: '${state.membri.length}/${LeagueRules.maxMembri}',
          complete: state.league.piena,
        ),
        ...state.membri.map(
          (m) => _RigaMembro(membro: m, state: state, cubit: cubit),
        ),
        const SizedBox(height: AppSpacing.xl),
        // Il proprietario non esce: cede la lega, oppure la scioglie. Sono le
        // sue due vie d'uscita, e stanno insieme in fondo alla pagina come
        // «Esci dalla lega» sta per tutti gli altri.
        if (state.sonoProprietario)
          _GestioneLega(state: state, cubit: cubit)
        else
          _BottoneEsci(cubit: cubit),
      ],
    );
  }

  /// Le tre superfici degli scontri diretti, o il loro guasto.
  List<Widget> _sezioniH2H(BuildContext context, LeagueDetailReady state) {
    if (state.h2hErrore != null) {
      return [
        const SectionHeader(title: 'Scontri diretti'),
        ErrorState(message: state.h2hErrore!),
        const SizedBox(height: AppSpacing.lg),
      ];
    }
    if (state.h2hInCorso && state.calendario == null) {
      return const [
        SectionHeader(title: 'Scontri diretti'),
        SkeletonBox(height: 140),
        SizedBox(height: AppSpacing.lg),
      ];
    }
    final classifica = state.classificaH2H;
    return [
      H2HScontroCard(
        currentUid: state.currentUid,
        nome: state.nomePerUid,
        ultimaGiornata: state.ultimaGiornata,
        prossimo: state.prossimoTurno,
        turniPerCiclo: state.calendario?.turniPerCiclo ?? 0,
      ),
      const SizedBox(height: AppSpacing.lg),
      const SectionHeader(title: 'Classifica scontri diretti'),
      if (classifica == null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Text(
            'La classifica compare dopo la prima giornata calcolata.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        )
      else
        H2HClassificaTabella(
          classifica: classifica,
          currentUid: state.currentUid,
          nome: state.nomePerUid,
          avatar: state.avatarPerUid,
        ),
      const SizedBox(height: AppSpacing.lg),
      SectionHeader(
        title: 'Calendario',
        count: state.giornate.isEmpty ? null : '${state.giornate.length}',
      ),
      H2HCalendarioLista(
        giornate: state.giornate,
        currentUid: state.currentUid,
        nome: state.nomePerUid,
        prossimo: state.prossimoTurno,
        turniPerCiclo: state.calendario?.turniPerCiclo ?? 0,
      ),
      const SizedBox(height: AppSpacing.lg),
    ];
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
///
/// **Non c'è un pulsante «Avvia», e non è una dimenticanza.** La lega entra
/// nella fase competitiva alla prima fantagiornata pubblicata mentre è
/// ammissibile: il calendario si congela lì, insieme ai primi risultati veri,
/// senza una transizione manuale che qualcuno potrebbe dimenticare di premere
/// — o premere due volte.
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

    // Avviso chiudibile come gli altri: si riapre se cambiano i membri.
    return AvvisoChiudibile(
      contenuto: '$membri|${state.requisitiHeadToHeadOk}',
      builder: (context, chiudi) => Container(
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
                Expanded(
                  child: Text(
                    'La competizione non è ancora iniziata',
                    style: Theme.of(
                      context,
                    ).textTheme.titleSmall?.copyWith(color: AppColors.warning),
                  ),
                ),
                ChiudiAvvisoButton(color: AppColors.warning, onPressed: chiudi),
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
                      color: r.$1
                          ? AppColors.successInk
                          : AppColors.textDisabled,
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
                'I requisiti sono soddisfatti: il calendario si genera da solo '
                'alla prossima giornata calcolata. Non c\'è nulla da avviare.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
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
        // TRE motivi, non due. Prima erano «piena» e «archiviata», e una lega
        // avviata cadeva sulla seconda: leggeva «archiviata» una lega
        // perfettamente viva, che sta giocando. Il motivo vero è il terzo, ed
        // è quello che spiega perché non servirà nemmeno riprovare domani.
        child: Text(
          state.league.piena
              ? 'La lega è al completo: ${LeagueRules.maxMembri} membri su '
                    '${LeagueRules.maxMembri}. Per invitare qualcuno deve prima '
                    'uscire qualcun altro.'
              : state.league.competizioneAvviata
              ? 'La competizione di questa lega è già iniziata: il calendario '
                    'è congelato sui membri di quel momento e non si entra '
                    'più. Un codice generato adesso non farebbe entrare '
                    'nessuno.'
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
    // Il fondatore non si rimuove (`OWNER_CANNOT_BE_REMOVED`) e non esce
    // (`OWNER_CANNOT_LEAVE`): prima cede la lega o la scioglie, e i due
    // comandi stanno nella sezione «Gestione della lega». Nemmeno se stessi,
    // per cui esiste "Esci dalla lega" più in basso.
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
            if (store != null) {
              setLocalBlockWithUndo(context, store, membro.uid, blocked: true);
            }
          case 'sblocca':
            if (store != null) {
              setLocalBlockWithUndo(context, store, membro.uid, blocked: false);
            }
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

/// **Gestione della lega**, riservata al proprietario.
///
/// Le due azioni che solo lui puo' fare, e che nessun altro comando della
/// pagina sostituisce: cedere la lega, e scioglierla. Stanno insieme, in
/// fondo, dove per tutti gli altri c'e' «Esci dalla lega» — perche' per il
/// proprietario sono esattamente quello: le sue vie d'uscita.
///
/// Il proprietario non esce e non si rimuove (`OWNER_CANNOT_LEAVE`,
/// `OWNER_CANNOT_BE_REMOVED`), e finche' queste due azioni non esistevano non
/// aveva nessuna via: doveva chiedere a un amministratore di piattaforma di
/// archiviargli la lega, il che sospende senza liberare il posto nel limite
/// delle cinque.
class _GestioneLega extends StatelessWidget {
  const _GestioneLega({required this.state, required this.cubit});

  final LeagueDetailReady state;
  final LeagueDetailCubit cubit;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Gestione della lega'),
        Text(
          'Sei il fondatore: non puoi uscire dalla lega che hai creato. Puoi '
          'passarla a un altro membro, oppure scioglierla.',
          style: tema.textTheme.bodySmall?.copyWith(
            color: schema.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (state.puoTrasferire)
          _AzioneGestione(
            icona: Icons.swap_horiz_rounded,
            etichetta: 'Trasferisci proprietà',
            descrizione:
                'La lega passa a un altro membro. Tu resti dentro, come '
                'membro.',
            inCorso: state.trasferimentoInCorso,
            onPremuto: () => _apriTrasferimento(context, cubit),
          )
        else if (state.league.status != LeagueStatus.archived)
          // Il comando NON compare quando non c'e' nessuno a cui cedere: un
          // bottone che apre un elenco vuoto e' peggio della sua assenza.
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              'Per passare la lega a qualcun altro serve almeno un altro '
              'membro.',
              style: tema.textTheme.bodySmall?.copyWith(
                color: schema.onSurfaceVariant,
              ),
            ),
          ),
        if (state.puoSciogliere)
          _AzioneGestione(
            icona: Icons.delete_forever_outlined,
            etichetta: 'Sciogli lega',
            descrizione: 'La lega si chiude per tutti. È definitivo.',
            distruttiva: true,
            inCorso: state.scioglimentoInCorso,
            onPremuto: () => _apriScioglimento(context, cubit),
          ),
      ],
    );
  }
}

/// Un comando della sezione di gestione: icona, etichetta, una riga di
/// conseguenza, e l'attesa quando la callable e' in volo.
///
/// Il bersaglio tattile e' [AppLayout.minTouchTarget] anche quando il testo
/// sta in meno: sono le due azioni piu' pesanti della schermata, e sbagliare
/// tocco qui costa piu' che altrove.
class _AzioneGestione extends StatelessWidget {
  const _AzioneGestione({
    required this.icona,
    required this.etichetta,
    required this.descrizione,
    required this.onPremuto,
    this.distruttiva = false,
    this.inCorso = false,
  });

  final IconData icona;
  final String etichetta;
  final String descrizione;
  final VoidCallback onPremuto;
  final bool distruttiva;
  final bool inCorso;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;
    final tinta = distruttiva ? schema.error : schema.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: OutlinedButton(
        onPressed: inCorso ? null : onPremuto,
        style: OutlinedButton.styleFrom(
          foregroundColor: tinta,
          side: BorderSide(color: tinta.withValues(alpha: 0.5)),
          alignment: Alignment.centerLeft,
          minimumSize: const Size.fromHeight(AppLayout.minTouchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
        ),
        child: Row(
          children: [
            if (inCorso)
              const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(icona, size: 20),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    etichetta,
                    style: tema.textTheme.titleSmall?.copyWith(color: tinta),
                  ),
                  Text(
                    descrizione,
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: schema.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Apre la scelta del nuovo proprietario e annuncia l'esito.
///
/// **Non naviga via a trasferimento riuscito**, ed e' voluto: chi cede la lega
/// resta dentro come membro, e la pagina che sta guardando e' ancora sua da
/// guardare. Cambia solo cosa puo' farci — e lo cambia lo stream dei membri,
/// che porta il ruolo nuovo senza che nessuno lo scriva a mano.
Future<void> _apriTrasferimento(
  BuildContext context,
  LeagueDetailCubit cubit,
) async {
  // Catturato PRIMA dell'await: dopo, questo context puo' gia' non essere piu'
  // montato.
  final messenger = ScaffoldMessenger.of(context);
  final nuovo = await showDialog<LeagueMember>(
    context: context,
    builder: (_) =>
        BlocProvider.value(value: cubit, child: const _DialogoTrasferimento()),
  );
  if (nuovo == null) return;
  final nome = nuovo.username.isEmpty ? 'il nuovo fondatore' : nuovo.username;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text('La lega è ora di $nome. Tu resti nella lega.')),
    );
}

/// Scelta del nuovo proprietario.
///
/// Un elenco dei membri con selezione singola e una conferma esplicita che
/// **nomina la persona**: «Trasferisci» da solo non dice a chi, ed e' l'unica
/// cosa che chi preme deve poter rileggere prima di premere.
///
/// Chi guarda non compare fra i candidati: cedere la lega a se stessi e'
/// `TRANSFER_TO_SELF` lato server, e offrirlo qui vorrebbe dire proporre un
/// gesto che ha come unico esito un errore.
class _DialogoTrasferimento extends StatefulWidget {
  const _DialogoTrasferimento();

  @override
  State<_DialogoTrasferimento> createState() => _DialogoTrasferimentoState();
}

class _DialogoTrasferimentoState extends State<_DialogoTrasferimento> {
  String? _scelto;

  Future<void> _conferma(LeagueMember membro) async {
    // Catturati prima degli await, per la regola di sempre.
    final navigator = Navigator.of(context);
    final cubit = context.read<LeagueDetailCubit>();
    final nome = membro.username.isEmpty ? membro.uid : membro.username;

    final ok = await showConfirmDialog(
      context,
      title: 'Passare la lega a $nome?',
      message:
          '$nome diventerà il fondatore e potrà invitare, rimuovere membri, '
          'rinominare e sciogliere la lega.\n\n'
          'Tu resterai nella lega come membro, ma senza questi comandi. '
          'Per riavere la lega dovrà essere $nome a ripassartela.',
      confirmLabel: 'Trasferisci',
      destructive: true,
    );
    if (!ok) return;
    if (await cubit.trasferisciProprieta(membro.uid)) {
      navigator.pop(membro);
    }
    // Rifiutato: l'errore e' gia' nello stato e si legge dentro questa
    // finestra, che resta aperta con la scelta fatta.
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return BlocBuilder<LeagueDetailCubit, LeagueDetailState>(
      builder: (context, state) {
        if (state is! LeagueDetailReady) return const SizedBox.shrink();
        final candidati = state.candidatiTrasferimento;
        final inCorso = state.trasferimentoInCorso;
        final scelto = candidati.where((m) => m.uid == _scelto).firstOrNull;

        return AlertDialog(
          title: const Text('Trasferisci proprietà'),
          content: SizedBox(
            width: AppLayout.formMaxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Scegli chi diventerà il fondatore della lega.',
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final m in candidati)
                        RadioListTile<String>(
                          value: m.uid,
                          // ignore: deprecated_member_use
                          groupValue: _scelto,
                          // ignore: deprecated_member_use
                          onChanged: inCorso
                              ? null
                              : (v) => setState(() => _scelto = v),
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            m.username.isEmpty ? m.uid : m.username,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: m.teamName.isEmpty
                              ? null
                              : Text(
                                  m.teamName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                        ),
                    ],
                  ),
                ),
                if (state.trasferimentoErrore != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    state.trasferimentoErrore!,
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: inCorso ? null : () => Navigator.of(context).pop(),
              child: const Text('Annulla'),
            ),
            FilledButton(
              // Il secondo tocco non deve partire: due dialoghi che partono
              // insieme manderebbero due destinatari diversi, e l'idempotenza
              // lato server non li distingue — sono due operazioni.
              onPressed: scelto == null || inCorso
                  ? null
                  : () => _conferma(scelto),
              child: inCorso
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Continua'),
            ),
          ],
        );
      },
    );
  }
}

/// Chiede lo scioglimento e, a conferma del server, se ne va.
///
/// Il router si prende PRIMA dei due await: dopo, questo context puo' gia' non
/// essere montato. Si va via SOLO a scioglimento confermato — se fallisce si
/// resta qui, con il messaggio, perche' portare l'utente alla lista dopo uno
/// scioglimento non riuscito gli racconterebbe una cosa falsa.
Future<void> _apriScioglimento(
  BuildContext context,
  LeagueDetailCubit cubit,
) async {
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) =>
        BlocProvider.value(value: cubit, child: const _DialogoScioglimento()),
  );
  if (ok != true) return;
  if (await cubit.sciogli()) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('La lega è stata sciolta')));
    // Stessa destinazione e stesso verbo dell'uscita riuscita: la lista e' la
    // casa delle leghe, e ci si arriva anche senza cronologia da cui tornare.
    router.go('/leghe');
  }
}

/// Conferma dello scioglimento: le conseguenze, una per riga, prima del
/// bottone.
///
/// Non e' un `showConfirmDialog` con una frase piu' lunga. Lo scioglimento fa
/// **cinque** cose diverse e una sola di esse — «la lega sparisce» — e'
/// intuibile: che gli inviti smettano di funzionare, che il posto fra le
/// cinque leghe torni libero, che lo storico resti e che non si torni indietro
/// sono quattro fatti che nessuno indovina, e che si scoprirebbero dopo.
class _DialogoScioglimento extends StatelessWidget {
  const _DialogoScioglimento();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;
    final stato = context.watch<LeagueDetailCubit>().state;
    final nome = stato is LeagueDetailReady ? stato.league.name : 'la lega';
    final membri = stato is LeagueDetailReady ? stato.league.memberCount : 0;

    const conseguenze = <(IconData, String)>[
      (
        Icons.visibility_off_outlined,
        'La lega sparisce da «Le mie leghe» di tutti i membri.',
      ),
      (
        Icons.key_off_outlined,
        'Tutti i codici d\'invito attivi vengono revocati.',
      ),
      (
        Icons.login_rounded,
        'Nessuno può più entrare, e chi c\'è dentro non la ritrova.',
      ),
      (
        Icons.check_circle_outline_rounded,
        'Il posto torna libero: potrai crearne un\'altra al suo posto.',
      ),
      (
        Icons.history_rounded,
        'Lo storico resta conservato, ma non è più consultabile dall\'app.',
      ),
    ];

    return AlertDialog(
      title: const Text('Sciogliere la lega?'),
      content: SizedBox(
        width: AppLayout.formMaxWidth,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                membri > 1
                    ? 'Stai per chiudere «$nome» per tutti i suoi $membri '
                          'membri.'
                    : 'Stai per chiudere «$nome».',
                style: tema.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              for (final c in conseguenze)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(c.$1, size: 18, color: schema.onSurfaceVariant),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(c.$2, style: tema.textTheme.bodySmall),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: schema.errorContainer,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: schema.onErrorContainer,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Non si torna indietro: una lega sciolta non si '
                        'ripristina.',
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: schema.onErrorContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: schema.error,
            foregroundColor: schema.onError,
          ),
          child: const Text('Sciogli la lega'),
        ),
      ],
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
