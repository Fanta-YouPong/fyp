import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/widgets/command_surface.dart';
import '../../../core/widgets/finestra_builder.dart';
import '../../../core/widgets/status_banner.dart';
import '../../calendar/formazione_giornata_view.dart';

/// Come la prossima giornata occupa la schermata.
///
/// Non è una taglia: sono **due posti diversi nella gerarchia**. La Home ha
/// una sola superficie navy, e chi la occupa dipende da cosa conta di più in
/// quel momento. Quando c'è un verdetto appena calcolato il comando è quello, e
/// la giornata che arriva scende ad avviso contestuale; quando non c'è ancora
/// alcun risultato, la prossima giornata **è** il comando.
enum NextMatchdayPresentation {
  /// Superficie navy: countdown protagonista e bottone d'azione.
  command,

  /// Avviso contestuale nel flusso, sotto la superficie di comando.
  banner,

  /// Riga compatta per il riepilogo stabile della Home.
  compact,
}

/// Card della prossima giornata con COUNTDOWN protagonista. La finestra di
/// schieramento (blocco a dataInizio−15min) è la stessa fonte di verità di
/// pagina Squadra e banner mercato.
class NextMatchdayCard extends StatelessWidget {
  const NextMatchdayCard({
    super.key,
    this.finestra,
    this.now = DateTime.now,
    this.tickerStream,
    this.onViewLineup,
    this.presentation = NextMatchdayPresentation.command,
    this.rosaCompleta = true,
    this.formazioneCompleta,
  });

  final FinestraSchieramento? finestra;
  final DateTime Function() now;
  final Stream<void>? tickerStream;
  final ValueChanged<FantagiornataModel>? onViewLineup;
  final NextMatchdayPresentation presentation;

  /// Se la rosa e' confermata.
  ///
  /// **Senza rosa non si schiera**: la pagina Squadra mostra
  /// `_RosterIncompletoView` al posto del campo e la callable `saveLineup`
  /// rifiuta comunque. Questa superficie non lo sapeva, quindi invitava a
  /// «Schiera formazione» anche a rosa incompleta — un secondo invito
  /// primario, in concorrenza con il promemoria della Home, che portava su
  /// `/team` perche' una schermata dicesse di tornare al Mercato.
  ///
  /// Quando e' `false` restano il conto alla rovescia e lo stato — che sono
  /// informazione, e servono — e sparisce l'azione: quella e' una sola, e sta
  /// nel promemoria.
  ///
  /// Predefinito `true` perche' chi monta questa card senza saperlo (test,
  /// calendario) non cambi comportamento.
  final bool rosaCompleta;

  /// Stato della formazione salvata per la giornata aperta: `true` pronta,
  /// `false` incompleta, `null` non ancora saputo (e allora non si dice
  /// nulla). Audit UI del 15/10/2026, intervento 9: lo stato si vedeva solo
  /// entrando in Squadra.
  final bool? formazioneCompleta;

  @override
  Widget build(BuildContext context) {
    final injectedWindow = finestra;
    if (injectedWindow != null) {
      return _buildForWindow(context, injectedWindow);
    }
    return FinestraBuilder(builder: _buildForWindow);
  }

  Widget _buildForWindow(BuildContext context, FinestraSchieramento window) {
    if (window.giornataTarget == null) return _emptyState(context);
    return _bounded(
      _MatchdayCard(
        finestra: window,
        now: now,
        tickerStream: tickerStream,
        onViewLineup: onViewLineup,
        presentation: presentation,
        rosaCompleta: rosaCompleta,
        formazioneCompleta: formazioneCompleta,
      ),
    );
  }

  Widget _bounded(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: AppLayout.contentMaxWidthMedium,
      ),
      child: child,
    ),
  );

  Widget _emptyState(BuildContext context) {
    return _bounded(
      Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          key: const ValueKey('next-matchday-calendar'),
          onTap: () => context.push('/calendar'),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.event_busy_rounded,
                  color: AppColors.textDisabled,
                  size: 24,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Calendario in arrivo. Tocca per vedere le giornate.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textDisabled,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Livello di urgenza della scadenza (colore + etichetta + icona, così lo
/// stato non è comunicato dal solo colore — requisito di accessibilità).
enum _Urgenza { lontano, vicino, urgente, nonAperta, attesaCalcolo, bloccata }

class _MatchdayCard extends StatefulWidget {
  const _MatchdayCard({
    required this.finestra,
    required this.now,
    required this.presentation,
    required this.rosaCompleta,
    this.formazioneCompleta,
    this.tickerStream,
    this.onViewLineup,
  });

  final bool? formazioneCompleta;
  final FinestraSchieramento finestra;
  final DateTime Function() now;
  final Stream<void>? tickerStream;
  final ValueChanged<FantagiornataModel>? onViewLineup;
  final NextMatchdayPresentation presentation;
  final bool rosaCompleta;

  @override
  State<_MatchdayCard> createState() => _MatchdayCardState();
}

class _MatchdayCardState extends State<_MatchdayCard> {
  Timer? _ticker;
  StreamSubscription<void>? _tickerSub;

  @override
  void initState() {
    super.initState();
    _subscribeTicker();
  }

  @override
  void didUpdateWidget(covariant _MatchdayCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tickerStream, widget.tickerStream)) {
      _subscribeTicker();
    }
  }

  void _subscribeTicker() {
    _ticker?.cancel();
    _ticker = null;
    _tickerSub?.cancel();
    _tickerSub = null;

    // Tick al secondo: aggiorna countdown e soglie di colore in tempo reale.
    final tickerStream = widget.tickerStream;
    if (tickerStream == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _tickerSub = tickerStream.listen((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _tickerSub?.cancel();
    super.dispose();
  }

  /// Stato corrente della giornata, ricalcolato a ogni tick.
  ///
  /// Vive in un metodo e non in `build` perché le due presentazioni ne hanno
  /// bisogno esattamente uguale: duplicarlo significherebbe poterle far
  /// divergere in silenzio, e questa è la logica di finestra, non grafica.
  ({
    FantagiornataModel giornata,
    _Urgenza urgenza,
    bool aperta,
    bool pronostici,
    Duration resto,
    String sottotitolo,
  })
  _stato() {
    final f = widget.finestra;
    final giornata = f.giornataTarget!;
    final termine = f.termine;
    final currentTime = widget.now();
    // La finestra arriva gia' calcolata, ma il countdown vive qui e la pagina
    // puo' restare aperta oltre la scadenza: la deadline va rivalutata a ogni
    // tick, altrimenti la card continuerebbe a invitare a schierare.
    final deadlinePassed = termine != null && !currentTime.isBefore(termine);
    final aperta = f.aperta && !deadlinePassed;
    // Lo STATO della giornata non entra piu' nel calcolo: una `programmata`
    // con deadline futura e' schierabile come una `aperta`.
    final resto = (aperta && termine != null)
        ? termine.difference(currentTime)
        : Duration.zero;
    // Se la scadenza e' passata mentre la card era a schermo, la finestra
    // ricevuta dice ancora "disponibile": il messaggio giusto e' quello
    // dell'attesa del calcolo.
    final scaduta =
        f.motivo == MotivoFinestraSchieramento.attesaCalcolo || deadlinePassed;
    // Apertura non ancora arrivata: la card non deve invitare a schierare, ma
    // nemmeno dire "bloccata" — l'attesa ha una fine nota e si può contare.
    final apertura = f.apertura;
    final nonAperta =
        f.motivo == MotivoFinestraSchieramento.nonAncoraAperta &&
        !scaduta &&
        apertura != null &&
        currentTime.isBefore(apertura);
    final restoApertura = nonAperta
        ? apertura.difference(currentTime)
        : Duration.zero;
    final urgenza = aperta
        ? _urgenza(resto)
        : nonAperta
        ? _Urgenza.nonAperta
        : scaduta
        ? _Urgenza.attesaCalcolo
        : _Urgenza.bloccata;

    // TP-001 §1: nelle Fantagiornate Torneo non si schiera, si compila la
    // scheda di dieci pronostici. Cambia la parola, non la finestra: la
    // deadline resta quella del calendario (CF-001 §2).
    final pronostici = f.aPronostici;
    final sottotitolo = aperta
        ? (termine == null
              ? 'Scadenza da definire'
              : '${pronostici ? 'Chiusura pronostici' : 'Chiusura formazioni'}'
                    ': ${formatScadenzaIt(termine)}')
        : (f.messaggio.isEmpty
              ? (pronostici
                    ? kPronosticiWaitingCalcMessage
                    : kLineupWaitingCalcMessage)
              : f.messaggio);

    return (
      giornata: giornata,
      urgenza: urgenza,
      aperta: aperta,
      pronostici: pronostici,
      resto: nonAperta ? restoApertura : resto,
      sottotitolo: sottotitolo,
    );
  }

  @override
  Widget build(BuildContext context) {
    return switch (widget.presentation) {
      NextMatchdayPresentation.command => _buildCommand(context),
      NextMatchdayPresentation.banner => _buildBanner(context),
      NextMatchdayPresentation.compact => _buildCompact(context),
    };
  }

  Widget _buildCompact(BuildContext context) {
    final s = _stato();
    final tema = _tema(s.urgenza);
    final statoFormazione = (s.aperta && !s.pronostici && widget.rosaCompleta)
        ? widget.formazioneCompleta
        : null;
    final termine = widget.finestra.termine;
    final sottotitoloCompatto = s.aperta
        ? [
            s.pronostici
                ? 'Pronostici'
                : statoFormazione == true
                ? 'Pronta'
                : statoFormazione == false
                ? 'Da completare'
                : 'Formazione',
            if (termine != null) 'Entro ${formatScadenzaBreveIt(termine)}',
          ].join(' · ')
        : switch (s.urgenza) {
            _Urgenza.attesaCalcolo => 'Punteggi in calcolo',
            _Urgenza.nonAperta =>
              widget.finestra.apertura == null
                  ? 'Non ancora aperta'
                  : 'Si apre ${formatScadenzaBreveIt(widget.finestra.apertura!)}',
            _Urgenza.bloccata =>
              s.pronostici ? 'Pronostici bloccati' : 'Formazione bloccata',
            _ => s.sottotitolo,
          };
    final onTap = s.pronostici
        ? () => context.push(kPronosticiPath)
        : (s.aperta && widget.rosaCompleta)
        ? () => context.go('/team')
        : s.aperta
        ? null
        : () => _viewLineup(context, s.giornata);
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('next-matchday-compact'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(tema.icona, color: AppColors.brandBlue, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _titoloBanner(
                        s.giornata,
                        s.urgenza,
                        s.resto,
                        s.pronostici,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      sottotitoloCompatto,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: AppSpacing.xs),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textTertiary,
                  size: 20,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // --- Presentazione BANNER -------------------------------------------------

  Widget _buildBanner(BuildContext context) {
    final s = _stato();
    final tema = _tema(s.urgenza);
    final kind = switch (s.urgenza) {
      _Urgenza.urgente => StatusKind.error,
      _Urgenza.vicino => StatusKind.warning,
      _Urgenza.bloccata => StatusKind.warning,
      _ => StatusKind.info,
    };
    return StatusBanner(
      key: s.aperta
          ? const ValueKey('next-matchday-banner-open')
          : const ValueKey('next-matchday-banner-closed'),
      kind: kind,
      icon: tema.icona,
      title: _titoloBanner(s.giornata, s.urgenza, s.resto, s.pronostici),
      message: s.sottotitolo,
      // Il chevron non porta al calendario ma dove portava il bottone della
      // superficie di comando: l'azione non si perde cambiando posto in
      // gerarchia, cambia solo peso.
      //
      // La scheda dei pronostici non dipende dalla rosa (`savePronostici` non
      // la chiede): resta raggiungibile anche a rosa incompleta. La formazione
      // invece si offre solo con la rosa confermata.
      onTap: s.pronostici
          ? () => context.push(kPronosticiPath)
          : (s.aperta && widget.rosaCompleta)
          ? () => context.go('/team')
          : s.aperta
          ? null
          : () => _viewLineup(context, s.giornata),
    );
  }

  /// «Giornata 7 tra 5 giorni» quando c'è tempo, il conto preciso quando non
  /// ce n'è più. L'accordo di numero vale anche a 1.
  String _titoloBanner(
    FantagiornataModel giornata,
    _Urgenza urgenza,
    Duration resto,
    bool pronostici,
  ) {
    final g = 'Giornata ${giornata.numero}';
    switch (urgenza) {
      case _Urgenza.attesaCalcolo:
        return '$g · punteggi in calcolo';
      case _Urgenza.bloccata:
        return pronostici
            ? '$g · pronostici bloccati'
            : '$g · formazione bloccata';
      case _Urgenza.nonAperta:
        return '$g · si apre tra ${_quanto(resto)}';
      case _Urgenza.lontano:
      case _Urgenza.vicino:
      case _Urgenza.urgente:
        final giorni = resto.inDays;
        if (giorni >= 1) return '$g tra ${_quanto(resto)}';
        return '$g · si chiude tra ${_quanto(resto)}';
    }
  }

  /// Durata in prosa, alla grana che serve: giorni finché ce ne sono, poi ore,
  /// poi minuti. Sotto il minuto non si scrive «0 minuti».
  static String _quanto(Duration d) {
    if (d.isNegative) d = Duration.zero;
    if (d.inDays >= 1) {
      final g = d.inDays;
      return g == 1 ? '1 giorno' : '$g giorni';
    }
    if (d.inHours >= 1) {
      final h = d.inHours;
      return h == 1 ? '1 ora' : '$h ore';
    }
    final m = d.inMinutes;
    if (m < 1) return 'meno di un minuto';
    return m == 1 ? '1 minuto' : '$m minuti';
  }

  // --- Presentazione COMANDO ------------------------------------------------

  Widget _buildCommand(BuildContext context) {
    final s = _stato();
    final tema = _tema(s.urgenza);
    final isOpen = s.aperta;
    final termine = widget.finestra.termine;
    final colori = Theme.of(context).colorScheme;
    // Stato della formazione: solo a giornata aperta, con la rosa, e se lo si
    // sa. Nelle giornate a pronostici la formazione non conta niente.
    final pronta = (isOpen && !s.pronostici && widget.rosaCompleta)
        ? widget.formazioneCompleta
        : null;
    // «Si blocca sab 17/10 alle 12:00»: la data, oltre al conto alla rovescia,
    // e il motivo per tornare (audit UI, intervento 9).
    final sottotitolo = (isOpen && !s.pronostici && termine != null)
        ? 'Si blocca ${formatScadenzaBreveIt(termine)}. '
              'Fino ad allora puoi cambiarla.'
        : s.sottotitolo;

    return CommandSurface(
      onTap: () => context.push('/calendar'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 360;
              return Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            [
                              'Giornata ${s.giornata.numero}',
                              ?s.giornata.titoloEvento,
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.calendar_month_rounded,
                          color: AppColors.onBrandMuted,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  // La pastiglia di stato è un marcatore, non testo da
                  // leggere: al 200% e a 390 px debordava dalla testata di 9
                  // pt. Oltre 1,3x non cresce più, e il titolo resta.
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.3,
                    child: _statoPill(tema, compact: compact),
                  ),
                ],
              );
            },
          ),
          if (pronta != null) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              key: const ValueKey('next-matchday-stato-formazione'),
              children: [
                Icon(
                  pronta ? Icons.check_circle_rounded : Icons.pending_rounded,
                  color: pronta
                      ? colori.onInverseSurface
                      : colori.inversePrimary,
                  size: 22,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    pronta ? 'Formazione pronta' : 'Formazione incompleta',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: colori.onInverseSurface,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          // COUNTDOWN protagonista.
          if (s.urgenza == _Urgenza.attesaCalcolo)
            _statoBig(Icons.hourglass_top_rounded, 'Punteggi in calcolo')
          else if (s.urgenza == _Urgenza.bloccata)
            _statoBig(
              Icons.lock_rounded,
              s.pronostici ? 'Pronostici bloccati' : 'Formazione bloccata',
            )
          else if (s.urgenza == _Urgenza.nonAperta)
            // Stesso countdown, occhiello diverso: senza, quelle cifre
            // sembrerebbero il tempo per schierare invece che l'attesa.
            _countdown(s.resto, occhiello: 'SI APRE TRA')
          else
            _countdown(s.resto),
          const SizedBox(height: AppSpacing.lg),
          Text(
            sottotitolo,
            key: const ValueKey('next-matchday-sottotitolo'),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.onBrandMuted),
          ),
          // Nessun pulsante di formazione a rosa incompleta: l'unica azione del
          // momento e' completare la rosa, e vive nel promemoria sopra. Qui
          // resterebbe un secondo invito primario che porta a una schermata
          // che rimanda indietro. La scheda dei pronostici invece non chiede
          // la rosa (`savePronostici` non la verifica), quindi il suo pulsante
          // resta.
          if (s.pronostici || widget.rosaCompleta || !isOpen) ...[
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                // Due soli stati possibili: o si compila, o si guarda cio'
                // che e' stato compilato. Nelle Fantagiornate Torneo la
                // formazione non e' una delle due: non si schiera affatto
                // (TP-001 §1), e il bottone porta alla scheda in entrambi i
                // casi — aperta o gia' bloccata.
                key: s.pronostici
                    ? const ValueKey('next-matchday-open-pronostici')
                    : isOpen
                    ? const ValueKey('next-matchday-open-team')
                    : const ValueKey('next-matchday-view-lineup'),
                onPressed: s.pronostici
                    ? () => context.push(kPronosticiPath)
                    : isOpen
                    ? () => context.go('/team')
                    : () => _viewLineup(context, s.giornata),
                style: ElevatedButton.styleFrom(
                  // Variante `onBrand`: bianco su navy.
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.brandDark,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 21),
                // Sentence case: il verbo del bottone dice cosa succede.
                label: Text(
                  s.pronostici
                      ? (isOpen
                            ? 'Compila i pronostici'
                            : 'Vedi i tuoi pronostici')
                      : isOpen
                      ? (pronta == true
                            ? 'Rivedi la formazione'
                            : 'Schiera formazione')
                      : 'Vedi la tua formazione',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statoPill(_Tema tema, {required bool compact}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        // Bianco al 14% sopra il navy: l'unica trasparenza che il sistema
        // ammette.
        color: AppColors.onBrandVeil,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(tema.icona, color: Colors.white, size: 18),
          SizedBox(width: compact ? 3 : 4),
          Text(
            tema.etichetta,
            // Marcatore di stato: e' lo slot dell'etichetta tecnica, non un
            // testo rimpicciolito a mano.
            style: AppTypography.technical.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _countdown(Duration resto, {String? occhiello}) {
    if (resto.isNegative) resto = Duration.zero;
    final giorni = resto.inDays;
    // I secondi compaiono solo sotto le 24 ore. Sopra non aggiungono nulla —
    // nessuno regola una formazione sul secondo con due giorni davanti — e
    // costano una cifra che cambia di continuo, che l'occhio insegue e che
    // fa sembrare urgente ciò che non lo è.
    final mostraSecondi = resto < const Duration(hours: 24);
    final blocchi = <(String, String)>[
      if (giorni > 0) ('$giorni', giorni == 1 ? 'GIORNO' : 'GIORNI'),
      ('${resto.inHours % 24}'.padLeft(2, '0'), 'ORE'),
      ('${resto.inMinutes % 60}'.padLeft(2, '0'), 'MIN'),
      if (mostraSecondi) ('${resto.inSeconds % 60}'.padLeft(2, '0'), 'SEC'),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        final blocchiRow = Row(
          children: [
            for (var i = 0; i < blocchi.length; i++) ...[
              if (i > 0)
                SizedBox(
                  width: compact ? 10 : 18,
                  child: Text(
                    ':',
                    textAlign: TextAlign.center,
                    style: AppNumeric.score.copyWith(
                      color: AppColors.onBrandMuted,
                      fontSize: compact ? 22 : 28,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 4 : 10,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.onBrandVeil,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        blocchi[i].$1,
                        textAlign: TextAlign.center,
                        // Le cifre sono NUMERI: Archivo tabulare, non il peso
                        // 900 del font d'interfaccia (che per giunta non
                        // esiste fra i pesi bundlati e ripiegava sul sistema).
                        style: AppNumeric.score.copyWith(
                          color: Colors.white,
                          fontSize: compact ? 26 : 34,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      blocchi[i].$2,
                      style: AppTypography.technical.copyWith(
                        color: AppColors.onBrandMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
        if (occhiello == null) return blocchiRow;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              occhiello,
              style: AppTypography.technical.copyWith(
                color: AppColors.onBrandMuted,
              ),
            ),
            const SizedBox(height: 6),
            blocchiRow,
          ],
        );
      },
    );
  }

  Widget _statoBig(IconData icon, String label) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: compact ? 26 : 30),
            SizedBox(width: compact ? 8 : 10),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                  fontSize: compact ? 18 : 22,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _vediFormazione(BuildContext context, FantagiornataModel giornata) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FormazioneGiornataView(uid: uid, giornata: giornata),
      ),
    );
  }

  void _viewLineup(BuildContext context, FantagiornataModel giornata) {
    final onViewLineup = widget.onViewLineup;
    if (onViewLineup != null) {
      onViewLineup(giornata);
      return;
    }
    _vediFormazione(context, giornata);
  }

  _Urgenza _urgenza(Duration resto) {
    if (resto <= Duration.zero) return _Urgenza.bloccata;
    if (resto < const Duration(minutes: 30)) return _Urgenza.urgente;
    if (resto < const Duration(hours: 6)) return _Urgenza.vicino;
    return _Urgenza.lontano;
  }

  _Tema _tema(_Urgenza u) => switch (u) {
    _Urgenza.lontano => const _Tema(
      Icons.event_available_rounded,
      'IN PROGRAMMA',
    ),
    _Urgenza.vicino => const _Tema(Icons.timer_rounded, 'IN CHIUSURA'),
    _Urgenza.urgente => const _Tema(
      Icons.local_fire_department_rounded,
      'ULTIMI MINUTI',
    ),
    _Urgenza.nonAperta => const _Tema(Icons.schedule_rounded, 'IN PROGRAMMA'),
    _Urgenza.attesaCalcolo => const _Tema(Icons.event_rounded, 'DA APRIRE'),
    _Urgenza.bloccata => const _Tema(Icons.lock_rounded, 'BLOCCATA'),
  };
}

/// Stato della prossima giornata, come lo mostra la card di comando.
///
/// NON porta piu' una coppia di colori: la superficie e' navy in ogni stato, e
/// la differenza la fanno l'icona e la parola.
class _Tema {
  const _Tema(this.icona, this.etichetta);

  final IconData icona;
  final String etichetta;
}
