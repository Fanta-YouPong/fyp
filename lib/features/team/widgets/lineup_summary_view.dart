import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/vote_badge.dart';
import '../../../core/utils/date_format_it.dart';
import '../models/lineup_draft.dart';
import 'blocchi_formazione.dart';
import 'player_row.dart';
import 'stato_vuoto_scorrevole.dart';

/// Cosa succede a chi non invia la formazione (FYP-CONTRACT-LS-001 §4,
/// approvato il 2026-09-08). Il testo e' approvato dal titolare (#37,
/// 2026-09-13): se la regola cambia nel contratto, cambia qui.
const String kTestoFormazioneNonInviata =
    "Se non invii la formazione entro la scadenza, vale l'ultima formazione "
    "valida che hai salvato. Se non ne hai mai salvata una, la giornata vale "
    "44 punti d'ufficio.";

/// Voti dell'ultima giornata calcolata, con il suo numero: il voto mostrato
/// accanto a un atleta porta sempre l'etichetta della sua giornata («G1»).
typedef VotiGiornata = ({int numero, Map<String, double?> voti});

/// Vista di riepilogo della formazione.
///
/// La formazione è divisa nei due blocchi del regolamento — 1ª/2ª e 3ª/4ª —
/// con la quota di ciascuno scritta accanto al titolo, e sotto i titolari di
/// ogni blocco i SUOI cambi in ordine di subentro (impilati su telefono,
/// affiancati da 600 px in su).
///
/// **Righe a tutta larghezza, non card a tre colonne** (audit UI del
/// 15/10/2026, intervento 10): nella griglia i cognomi si spezzavano a metà
/// parola («MASTROBER/TI») e poi si troncavano, e sotto il nome c'era un
/// numero colorato senza etichetta — il voto della giornata 1 mentre la
/// testata parlava della 2, che sembrava una previsione. Ora il nome è intero
/// e il voto porta la sua giornata («G1»).
///
/// In alto la **fascia di stato** (sempre, anche a finestra chiusa) e, a
/// finestra aperta, «Modifica formazione». Non c'è più una barra fissa in
/// fondo: diceva «nessuna modifica da salvare» in una vista che non ne ha
/// mai, e col testo grande occupava mezzo schermo (intervento 8).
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

  /// Voti dell'ultima giornata calcolata. `null` = nessuna giornata ancora
  /// calcolata (o voti non ancora arrivati): le righe non mostrano voti.
  final VotiGiornata? votiUltimaGiornata;

  const LineupSummaryView({
    super.key,
    required this.draft,
    required this.finestra,
    this.onModifica,
    this.onInserisci,
    this.onPlayerTap,
    this.now = DateTime.now,
    this.tickerStream,
    this.votiUltimaGiornata,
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

  @override
  Widget build(BuildContext context) {
    // La fascia di stato c'è SEMPRE, anche a formazione vuota: era proprio il
    // caso in cui la pagina non spiegava nulla.
    //
    // La fascia scorre via con la formazione (fyp#138): fissa sopra un
    // `Expanded`, insieme alla barra d'azione, col testo grande lasciava alla
    // formazione altezza zero.
    return NestedScrollView(
      headerSliverBuilder: (context, _) => [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FasciaStato(
                finestra: widget.finestra,
                draft: _draft,
                now: widget.now,
              ),
              if (!_vuota && widget.onModifica != null) _modifica(context),
            ],
          ),
        ),
      ],
      body: _vuota ? _statoVuoto(context) : _corpo(context),
    );
  }

  /// «Modifica formazione», subito sotto la fascia di stato: la vista non ha
  /// modifiche da salvare, quindi non serve una barra d'azione fissa.
  Widget _modifica(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppLayout.pagePadding,
      AppSpacing.md,
      AppLayout.pagePadding,
      0,
    ),
    // Col testo grande a tutta larghezza: allineato a destra, l'etichetta
    // andava a capo in una colonna stretta.
    child: Align(
      alignment: Alignment.centerRight,
      widthFactor: MediaQuery.textScalerOf(context).scale(1) > 1.3 ? null : 1,
      child: OutlinedButton.icon(
        key: const Key('lineup-summary-modifica'),
        onPressed: widget.onModifica,
        style: MediaQuery.textScalerOf(context).scale(1) > 1.3
            ? OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(AppLayout.minTouchTarget),
              )
            : null,
        icon: const Icon(Icons.edit_rounded, size: 18),
        label: const Text('Modifica formazione'),
      ),
    ),
  );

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
        // Ogni blocco con i SUOI cambi: un titolare S.V. lo sostituisce solo
        // il primo panchinaro del suo blocco, e con la panchina in una catena
        // a parte non si capiva chi entra per chi.
        BlocchiFormazione(
          builder: (context, blocco) => SezioneBlocco(
            blocco: blocco,
            draft: _draft,
            titolari: _titolari(_draft.titolariDi(blocco)),
            cambi: _cambi(_draft.panchinaDi(blocco)),
          ),
        ),
        if (!_draft.isPanchinaCompleta) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Panchina: ${_draft.panchina.length} su ${FypRules.maxPanchina}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  /// I titolari del blocco, uno per riga, con il nome intero.
  Widget _titolari(List<PlayerModel> players) {
    if (players.isEmpty) {
      return Text(
        'Nessuno schierato in questo blocco.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final p in players) _riga(p)],
    );
  }

  /// I cambi del blocco come catena numerata: 1º entra per primo.
  Widget _cambi(List<PlayerModel> cambi) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < cambi.length; i++) _riga(cambi[i], ordine: i + 1),
    ],
  );

  Widget _riga(PlayerModel p, {int? ordine}) {
    final voti = widget.votiUltimaGiornata;
    return PlayerRow(
      player: p,
      orderIndex: ordine,
      onTap: widget.onPlayerTap == null ? null : () => widget.onPlayerTap!(p),
      actions: [
        if (voti != null && voti.voti.containsKey(p.id))
          VotoDiGiornata(numero: voti.numero, voto: voti.voti[p.id]),
      ],
    );
  }
}

/// Il voto di un atleta con l'etichetta della sua giornata: «G1» e la
/// pastiglia della scala ufficiale.
///
/// Senza l'etichetta, un numero colorato sotto il nome in una pagina che
/// parla della giornata successiva si leggeva come una previsione.
class VotoDiGiornata extends StatelessWidget {
  const VotoDiGiornata({super.key, required this.numero, required this.voto});

  final int numero;

  /// `null` = S.V.
  final double? voto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Semantics(
      label: 'Giornata $numero',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'G$numero',
            style: tema.textTheme.labelSmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          VoteBadge(value: voto, variant: VoteBadgeVariant.riga),
        ],
      ),
    );
  }
}

/// Fascia di stato della formazione: **la prima cosa che si legge**.
///
/// Dice se la formazione è valida, quanto manca al blocco, oppure — a finestra
/// chiusa — perché non si può modificare. Il colore non è l'unico segnale:
/// accanto c'è sempre l'icona e la frase.
///
/// **Col testo grande sta su una riga** («Valida · 2g 10h»), e un tocco apre
/// il resto: al 200% la fascia completa occupava da sola più di mezzo
/// schermo, e sotto restava visibile una sola fila di atleti (audit UI del
/// 15/10/2026, intervento 8). Fino al 130% resta com'era.
class _FasciaStato extends StatefulWidget {
  const _FasciaStato({
    required this.finestra,
    required this.draft,
    required this.now,
  });

  final FinestraSchieramento finestra;
  final LineupDraft draft;
  final DateTime Function() now;

  @override
  State<_FasciaStato> createState() => _FasciaStatoState();
}

class _FasciaStatoState extends State<_FasciaStato> {
  /// Col testo grande: dettagli aperti dall'utente.
  bool _dettagli = false;

  @override
  Widget build(BuildContext context) {
    final finestra = widget.finestra;
    final draft = widget.draft;
    final now = widget.now;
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

    // La forma breve, per la riga sola del testo grande.
    final breve = !finestra.aperta
        ? (attesa
              ? 'Punteggi in calcolo'
              : nonAperta
              ? 'Non ancora aperte'
              : 'Bloccata')
        : valida
        ? 'Valida'
        : 'Da completare';

    final testoGrande = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final conto = resto == null
        ? null
        // Cifra grande: oltre 1,5x non si legge meglio, stringe solo la
        // colonna delle frasi.
        : MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Text(
              formatRestoCompatto(resto),
              key: const Key('fascia-stato-conto'),
              style: AppNumeric.rank.copyWith(color: inchiostro),
            ),
          );
    Widget fascia(Widget contenuto) => DecoratedBox(
      key: const Key('fascia-stato'),
      decoration: BoxDecoration(
        color: fondo,
        border: Border(bottom: BorderSide(color: bordo)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.pagePadding,
          vertical: 11,
        ),
        child: contenuto,
      ),
    );
    final apriChiudi = Icon(
      _dettagli ? Icons.expand_less_rounded : Icons.expand_more_rounded,
      color: inchiostro,
    );

    if (testoGrande && !_dettagli) {
      return Semantics(
        button: true,
        expanded: false,
        hint: 'Tocca per i dettagli',
        child: InkWell(
          onTap: () => setState(() => _dettagli = true),
          child: fascia(
            Row(
              children: [
                Icon(icona, size: 21, color: inchiostro),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    breve,
                    key: const Key('fascia-stato-breve'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: testo.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: inchiostro,
                    ),
                  ),
                ),
                if (conto != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  conto,
                ],
                apriChiudi,
              ],
            ),
          ),
        ),
      );
    }

    final completa = fascia(
      Row(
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
          if (conto != null) ...[const SizedBox(width: AppSpacing.sm), conto],
          if (testoGrande) apriChiudi,
        ],
      ),
    );
    if (!testoGrande) return completa;
    return Semantics(
      button: true,
      expanded: true,
      child: InkWell(
        onTap: () => setState(() => _dettagli = false),
        child: completa,
      ),
    );
  }
}
