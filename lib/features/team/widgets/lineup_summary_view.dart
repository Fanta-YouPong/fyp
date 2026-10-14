import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/dashed_border.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/utils/date_format_it.dart';
import '../models/lineup_draft.dart';
import 'lineup_card.dart';
import 'stato_vuoto_scorrevole.dart';

/// Cosa succede a chi non invia la formazione (FYP-CONTRACT-LS-001 §4,
/// approvato il 2026-09-08). Il testo e' approvato dal titolare (#37,
/// 2026-09-13): se la regola cambia nel contratto, cambia qui.
const String kTestoFormazioneNonInviata =
    "Se non invii la formazione entro la scadenza, vale l'ultima formazione "
    "valida che hai salvato. Se non ne hai mai salvata una, la giornata vale "
    "44 punti d'ufficio.";

/// Vista di riepilogo della formazione.
///
/// **La formazione si guarda come una formazione, non come una lista.** Erano
/// sedici righe a piena larghezza, una sotto l'altra, con undici titolari
/// indistinti: per sapere se il blocco alto era completo bisognava contare. Ora
/// è una griglia divisa nei due blocchi del regolamento — 1ª/2ª e 3ª/4ª — con
/// la quota di ciascuno scritta accanto al titolo, e la panchina come catena
/// ordinata di subentro.
///
/// Tre fasce, come vuole il design system: la **fascia di stato** in alto
/// (sempre, anche a finestra chiusa), il corpo scorrevole, la **barra
/// d'azione** in fondo che porta lo stato insieme al comando.
///
/// **A finestra chiusa la pagina ora parla.** Prima non mostrava nulla: né il
/// motivo del blocco né il termine. `LineupLockBadge` esisteva per quello e non
/// era montato da nessuna parte.
class LineupSummaryView extends StatefulWidget {
  final LineupDraft draft;
  final FinestraSchieramento finestra;

  /// Callback del bottone di modifica; null quando la finestra è chiusa.
  final VoidCallback? onModifica;
  final VoidCallback? onInserisci;
  final ValueChanged<PlayerModel>? onPlayerTap;

  /// Orologio iniettabile: la fascia di stato conta alla rovescia.
  final DateTime Function() now;

  /// Sorgente dei tick, iniettabile nei test al posto del timer al secondo.
  final Stream<void>? tickerStream;

  const LineupSummaryView({
    super.key,
    required this.draft,
    required this.finestra,
    this.onModifica,
    this.onInserisci,
    this.onPlayerTap,
    this.now = DateTime.now,
    this.tickerStream,
  });

  @override
  State<LineupSummaryView> createState() => _LineupSummaryViewState();
}

class _LineupSummaryViewState extends State<LineupSummaryView> {
  Timer? _ticker;
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(LineupSummaryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tickerStream, widget.tickerStream)) _subscribe();
  }

  void _subscribe() {
    _ticker?.cancel();
    _ticker = null;
    _sub?.cancel();
    _sub = null;
    final stream = widget.tickerStream;
    if (stream == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _sub = stream.listen((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  LineupDraft get _draft => widget.draft;

  bool get _vuota => _draft.titolari.isEmpty && _draft.panchina.isEmpty;

  List<PlayerModel> get _bloccoAlto =>
      _draft.titolari.where((p) => p.categoria <= 2).toList();

  List<PlayerModel> get _bloccoBasso =>
      _draft.titolari.where((p) => p.categoria >= 3).toList();

  @override
  Widget build(BuildContext context) {
    // La fascia di stato c'è SEMPRE, anche a formazione vuota: era proprio il
    // caso in cui la pagina non spiegava nulla.
    //
    // La fascia scorre via con la formazione (fyp#138): fissa sopra un
    // `Expanded`, insieme alla barra d'azione, col testo grande lasciava alla
    // formazione altezza zero.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverToBoxAdapter(
                child: _FasciaStato(
                  finestra: widget.finestra,
                  draft: _draft,
                  now: widget.now,
                ),
              ),
            ],
            body: _vuota ? _statoVuoto(context) : _corpo(context),
          ),
        ),
        if (!_vuota && widget.onModifica != null) _barraAzione(context),
      ],
    );
  }

  /// Scorrevole e `primary`: al 200% non entra nell'altezza che resta sotto
  /// la fascia.
  Widget _statoVuoto(BuildContext context) => StatoVuotoScorrevole(
    primary: true,
    child: EmptyState(
      icon: Icons.groups_rounded,
      title: 'Non hai ancora schierato nessuno.',
      message: widget.onInserisci == null
          ? 'La finestra di schieramento è chiusa: potrai comporre la '
                'formazione quando riaprirà.'
          : 'Servono ${FypRules.totalTitolari} titolari '
                '(${FypRules.titolariCat12} di 1ª/2ª e ${FypRules.titolariCat34} '
                'di 3ª/4ª) e ${FypRules.maxPanchina} in panchina.',
      action: widget.onInserisci == null
          ? null
          : FilledButton(
              onPressed: widget.onInserisci,
              child: const Text('Inserisci la formazione'),
            ),
    ),
  );

  Widget _corpo(BuildContext context) {
    return ListView(
      // Controller interno del `NestedScrollView`.
      primary: true,
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.lg,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      children: [
        SectionHeader(
          title: 'Blocco alto',
          meta: '1ª e 2ª',
          count: '${_bloccoAlto.length} / ${FypRules.titolariCat12}',
          complete: _bloccoAlto.length == FypRules.titolariCat12,
        ),
        _griglia(_bloccoAlto),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(
          title: 'Blocco basso',
          meta: '3ª e 4ª',
          count: '${_bloccoBasso.length} / ${FypRules.titolariCat34}',
          complete: _bloccoBasso.length == FypRules.titolariCat34,
        ),
        _griglia(_bloccoBasso),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(
          title: 'Panchina',
          meta: 'in ordine di subentro',
          count: '${_draft.panchina.length} / ${FypRules.maxPanchina}',
          complete: _draft.isPanchinaCompleta,
        ),
        _catenaPanchina(context),
      ],
    );
  }

  /// Griglia a tre colonne: si vede *quanti sono* senza contare le righe.
  Widget _griglia(List<PlayerModel> players) {
    if (players.isEmpty) {
      return Text(
        'Nessuno schierato in questo blocco.',
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.sm;
        final larghezza = (constraints.maxWidth - gap * 2) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final p in players)
              SizedBox(
                width: larghezza,
                child: LineupCard(
                  player: p,
                  onTap: widget.onPlayerTap == null
                      ? null
                      : () => widget.onPlayerTap!(p),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Prima parola del nome: gli atleti sono anagrafati «COGNOME Nome».
  static String _cognome(String nome) {
    final parti = nome.trim().split(RegExp(r'\s+'));
    return parti.isEmpty ? nome : parti.first;
  }

  /// La panchina è una CATENA, non un elenco: il chevron fra una casella e
  /// l'altra dice che l'ordine è l'ordine di subentro, e non una lista in cui
  /// la posizione non conta.
  Widget _catenaPanchina(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final caselle = <Widget>[];
    for (var i = 0; i < FypRules.maxPanchina; i++) {
      if (i > 0) {
        caselle.add(
          const Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: AppColors.textDisabled,
          ),
        );
      }
      final p = i < _draft.panchina.length ? _draft.panchina[i] : null;
      final contenuto = Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.sm,
          horizontal: AppSpacing.xs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${i + 1}',
              style: AppNumeric.rank.copyWith(
                color: p == null
                    ? AppColors.textDisabled
                    : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              // SOLO IL COGNOME. Cinque caselle in fila su un telefono danno
              // una settantina di pixel l'una: «RAGNI LORENZO» diventava
              // «RAGNI …», cioe' il cognome piu' tre puntini inutili. Gli
              // atleti sono anagrafati con il cognome per primo, quindi la
              // prima parola e' esattamente cio' che serve a riconoscerli.
              p == null ? 'libero' : _cognome(p.nome),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: testo.bodySmall?.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      );
      caselle.add(
        Expanded(
          child: p == null
              // Slot vuoto: contorno tratteggiato. È l'unico significato che il
              // design system dà al tratteggio — «qui manca qualcuno», non
              // «qui non ci va nessuno».
              ? DashedBorder(child: contenuto)
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: contenuto,
                ),
        ),
      );
    }
    // `IntrinsicHeight` e non il solo `stretch`: dentro una lista l'altezza e'
    // illimitata, e `stretch` la trasformerebbe in un vincolo infinito. Le
    // caselle sono cinque, il costo del doppio layout e' trascurabile e in
    // cambio la catena resta allineata anche quando un nome va a capo.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: caselle,
      ),
    );
  }

  /// Barra d'azione in fondo: **porta sempre lo stato**, non solo il comando.
  Widget _barraAzione(BuildContext context) {
    final validazione = _draft.validazione;
    final riepilogo = validazione.riepilogo(_draft.conteggi);
    final testo = Theme.of(context).textTheme;
    final stato = Text(
      riepilogo ?? 'Formazione valida · nessuna modifica da salvare',
      style: testo.bodySmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: riepilogo == null ? AppColors.successInk : AppColors.warningInk,
      ),
    );
    final modifica = OutlinedButton(
      onPressed: widget.onModifica,
      child: const Text('Modifica'),
    );
    // Sopra il 130% stato e bottone non stanno su una riga: il bottone va
    // sotto, invece di stringere la frase in una colonna di poche lettere
    // che alzava la barra fino a coprire la formazione.
    final testoGrande = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppLayout.pagePadding,
            vertical: AppSpacing.md,
          ),
          child: testoGrande
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    stato,
                    const SizedBox(height: AppSpacing.sm),
                    Align(alignment: Alignment.centerRight, child: modifica),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: stato),
                    const SizedBox(width: AppSpacing.md),
                    modifica,
                  ],
                ),
        ),
      ),
    );
  }
}

/// Fascia di stato della formazione: **la prima cosa che si legge**.
///
/// Dice se la formazione è valida, quanto manca al blocco, oppure — a finestra
/// chiusa — perché non si può modificare. Il colore non è l'unico segnale:
/// accanto c'è sempre l'icona e la frase.
class _FasciaStato extends StatelessWidget {
  const _FasciaStato({
    required this.finestra,
    required this.draft,
    required this.now,
  });

  final FinestraSchieramento finestra;
  final LineupDraft draft;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final valida = draft.validazione.isValida;
    final termine = finestra.termine;
    final giornata = finestra.giornataTarget;

    // A FINESTRA CHIUSA I MOTIVI SONO TRE, E NON SONO LA STESSA COSA.
    //
    // «Punteggi in calcolo» è una lavorazione in corso, «non ancora aperte» è
    // un appuntamento, «bloccata» è una decisione. Chiamare *bloccata* una
    // giornata che semplicemente non è ancora aperta fa sospettare un guasto
    // proprio mentre tutto funziona. Il testo arriva sempre da
    // `FinestraSchieramento.messaggio`, che è la fonte unica.
    //
    // Questa distinzione viveva in `LineupLockBadge`, un widget che **non era
    // montato da nessuna parte**: la pagina Squadra, a finestra chiusa, non
    // diceva nulla. Ora vive qui, dove si vede.
    final attesa = finestra.motivo == MotivoFinestraSchieramento.attesaCalcolo;
    final nonAperta =
        finestra.motivo == MotivoFinestraSchieramento.nonAncoraAperta;

    final (
      Color fondo,
      Color bordo,
      Color inchiostro,
      IconData icona,
      String frase,
    ) = !finestra.aperta
        ? (
            nonAperta ? AppColors.infoSoft : AppColors.warningSoft,
            nonAperta ? AppColors.infoBorder : AppColors.warning,
            nonAperta ? AppColors.infoInk : AppColors.warningInk,
            attesa
                ? Icons.hourglass_top_rounded
                : nonAperta
                ? Icons.schedule_rounded
                : Icons.lock_rounded,
            attesa
                ? 'Punteggi in calcolo'
                : nonAperta
                ? 'Formazioni non ancora aperte'
                : 'Formazione bloccata',
          )
        : valida
        ? (
            AppColors.successSoft,
            AppColors.ownedBorder,
            AppColors.successInk,
            Icons.check_circle_rounded,
            'Formazione valida · si blocca tra',
          )
        : (
            AppColors.warningSoft,
            AppColors.warning,
            AppColors.warningInk,
            Icons.pending_rounded,
            'Formazione da completare · si blocca tra',
          );

    final resto = (finestra.aperta && termine != null)
        ? termine.difference(now())
        : null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: fondo,
        border: Border(bottom: BorderSide(color: bordo)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.pagePadding,
          vertical: 11,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icona, size: 21, color: inchiostro),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    frase,
                    style: testo.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: inchiostro,
                    ),
                  ),
                  // Quale giornata e quando si chiude, con la DATA: il conto
                  // a destra dice quanto manca, questa riga dice a cosa. Poi,
                  // più piccolo, che cosa si gioca.
                  if (giornata != null && termine != null)
                    Text(
                      '${etichettaScadenza(giornata.tipo)}: '
                      '${formatDataOraIt(termine)}',
                      style: testo.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: inchiostro,
                      ),
                    ),
                  if (giornata != null)
                    Text(
                      [
                        '${giornata.numero}ª giornata',
                        ?giornata.titoloEvento,
                      ].join(' · '),
                      style: testo.bodySmall?.copyWith(color: inchiostro),
                    ),
                  // La nota su una riga sua: in coda all'evento lo spezzava.
                  if (giornata?.notaEvento case final nota?)
                    Text(
                      nota,
                      style: testo.bodySmall?.copyWith(
                        color: inchiostro,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  // A finestra chiusa la fascia porta anche il MOTIVO per
                  // esteso: dire soltanto «bloccata» lascia l'utente senza
                  // sapere se è colpa sua, di un orario o di un guasto.
                  if (!finestra.aperta && finestra.messaggio.isNotEmpty)
                    Text(
                      finestra.messaggio,
                      style: testo.bodySmall?.copyWith(color: inchiostro),
                    ),
                  // A scadenza aperta e formazione da completare si dice cosa
                  // succede se non la si invia: e' il momento in cui la regola
                  // serve, e l'app non lo diceva da nessuna parte (#37).
                  if (finestra.aperta && !valida)
                    Text(
                      kTestoFormazioneNonInviata,
                      style: testo.bodySmall?.copyWith(color: inchiostro),
                    ),
                ],
              ),
            ),
            if (resto != null) ...[
              const SizedBox(width: AppSpacing.sm),
              // Cifra grande: oltre 1,5x non si legge meglio, stringe solo
              // la colonna delle frasi.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.5,
                child: Text(
                  formatRestoCompatto(resto),
                  style: AppNumeric.rank.copyWith(color: inchiostro),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
