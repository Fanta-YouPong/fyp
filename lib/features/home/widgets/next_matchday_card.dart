import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/widgets/finestra_builder.dart';
import '../../calendar/formazione_giornata_view.dart';

/// Card della prossima giornata con COUNTDOWN protagonista. La finestra di
/// schieramento (blocco a dataInizio−15min) è la stessa fonte di verità di
/// pagina Squadra e banner mercato. Tutta la card apre il calendario.
class NextMatchdayCard extends StatelessWidget {
  const NextMatchdayCard({
    super.key,
    this.finestra,
    this.now = DateTime.now,
    this.tickerStream,
    this.onViewLineup,
  });

  final FinestraSchieramento? finestra;
  final DateTime Function() now;
  final Stream<void>? tickerStream;
  final ValueChanged<FantagiornataModel>? onViewLineup;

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
      ),
    );
  }

  Widget _bounded(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: child,
    ),
  );

  Widget _emptyState(BuildContext context) {
    return _bounded(
      Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: InkWell(
          key: const ValueKey('next-matchday-calendar'),
          onTap: () => context.push('/calendar'),
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.event_busy_rounded,
                  color: AppColors.textDisabled,
                  size: 28,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Calendario in arrivo. Tocca per vedere le giornate.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textDisabled,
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
    this.tickerStream,
    this.onViewLineup,
  });

  final FinestraSchieramento finestra;
  final DateTime Function() now;
  final Stream<void>? tickerStream;
  final ValueChanged<FantagiornataModel>? onViewLineup;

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

  @override
  Widget build(BuildContext context) {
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
    final tema = _tema(urgenza);
    final isOpen = aperta;

    final sottotitolo = aperta
        ? (termine == null
              ? 'Scadenza da definire'
              : 'Chiusura formazioni: ${formatScadenzaIt(termine)}')
        : (f.messaggio.isEmpty ? kLineupWaitingCalcMessage : f.messaggio);

    return GestureDetector(
      onTap: () => context.push('/calendar'),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        // CARD DI COMANDO: superficie PIATTA navy, raggio 18, nessuna ombra.
        //
        // Prima era un gradiente diagonale che cambiava colore con l'urgenza,
        // sotto un'ombra tinta. Il design system non porta i cinque gradienti
        // di stato — «superficie piatta + tono» — e vuole una sola superficie
        // scura per schermata, il navy di brand, riservata a cio' che conta di
        // piu': qui la prossima giornata e la sua deadline.
        //
        // L'urgenza non e' sparita, ha cambiato portatore: la pastiglia di
        // stato, la sua icona e la parola che scrive. Il colore non e' mai
        // l'unico segnale.
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.inverseSurface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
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
                              '${giornata.numero}ª Giornata',
                              maxLines: 1,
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
                    const SizedBox(width: 8),
                    _statoPill(tema, compact: compact),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            // COUNTDOWN protagonista.
            if (urgenza == _Urgenza.attesaCalcolo)
              _statoBig(Icons.hourglass_top_rounded, 'Punteggi in calcolo')
            else if (urgenza == _Urgenza.bloccata)
              _statoBig(Icons.lock_rounded, 'Formazione bloccata')
            else if (urgenza == _Urgenza.nonAperta)
              // Stesso countdown, occhiello diverso: senza, quelle cifre
              // sembrerebbero il tempo per schierare invece che l'attesa.
              _countdown(restoApertura, occhiello: 'SI APRE TRA')
            else
              _countdown(resto),
            const SizedBox(height: 16),
            Text(
              sottotitolo,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.onBrandMuted),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                // Due soli stati possibili: o si schiera, o si guarda cio'
                // che e' stato schierato. Il terzo ramo ("vedi calendario")
                // serviva alla giornata programmata-ma-chiusa, condizione che
                // con la nuova regola non esiste piu'.
                key: isOpen
                    ? const ValueKey('next-matchday-open-team')
                    : const ValueKey('next-matchday-view-lineup'),
                onPressed: isOpen
                    ? () => context.go('/team')
                    : () => _viewLineup(context, giornata),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Theme.of(context).colorScheme.inverseSurface,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                // Sentence case: il verbo del bottone dice cosa succede, non
                // lo urla. Il maiuscoletto e' riservato allo slot `label`.
                child: Text(
                  isOpen ? 'Schiera formazione' : 'Vedi la tua formazione',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ),
          ],
        ),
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
        // ammette. Era al 24%, fuori dalla forbice 10-16%.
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
                    style: TextStyle(
                      color: AppColors.onBrandMuted,
                      fontWeight: FontWeight.w900,
                      fontSize: compact ? 22 : 30,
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
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        blocchi[i].$1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: compact ? 26 : 34,
                          fontWeight: FontWeight.w900,
                          height: 1,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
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
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 18 : 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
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
/// la differenza la fanno l'icona e la parola. Il design system non porta i
/// cinque gradienti di stato e vuole una sola superficie scura per schermata.
class _Tema {
  const _Tema(this.icona, this.etichetta);

  final IconData icona;
  final String etichetta;
}
