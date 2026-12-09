import 'package:flutter/material.dart';

import '../../../core/models/giornata_score_model.dart';
import '../../../core/models/pronostici_models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/score_format.dart';
import '../../../core/widgets/app_filter_chip.dart';
import '../pagelle_logic.dart';

/// DETTAGLIO DEL PUNTEGGIO DI UNA FANTAGIORNATA TORNEO (TP-001 §3).
///
/// Due casi, e sono diversi per costruzione:
///
/// - scheda valida ⇒ `60 + punti dei pronostici`, con la base scritta come
///   addendo e non nascosta dentro il totale. Un giocatore che vede «66» e
///   sa di aver preso due domande da 3 deve poter ritrovare i suoi conti;
/// - nessuna scheda valida entro la deadline ⇒ **44 d'ufficio**, che
///   sostituisce integralmente la giornata e NON riceve la base 60. Non è
///   «60 meno qualcosa»: è un altro punteggio, e va detto così.
///
/// I numeri arrivano tutti dal campo `pronostici` dello score, che scrive il
/// motore di calcolo in gestfyp. Qui non si somma niente: il totale mostrato
/// è `punteggioFinale`, cioè quello che vale in classifica.
class PronosticiScoreView extends StatefulWidget {
  const PronosticiScoreView({
    super.key,
    required this.score,
    this.header,
    this.mostraDettaglio = true,
    this.testiDomande,
  });

  final GiornataScoreModel score;
  final Widget? header;
  final bool mostraDettaglio;
  final Future<Map<String, String>>? testiDomande;

  @override
  State<PronosticiScoreView> createState() => _PronosticiScoreViewState();
}

class _PronosticiScoreViewState extends State<PronosticiScoreView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal;
  bool _revealAvviato = false;
  String _filtro = 'Tutte';

  GiornataScoreModel get score => widget.score;

  List<DettaglioPronostico> get _dettaglio =>
      widget.mostraDettaglio && !score.ufficio && score.pronostici?.base != null
      ? score.pronostici!.dettaglio
      : const [];

  @override
  void initState() {
    super.initState();
    _reveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
      value: 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _reveal.value = 1;
    }
  }

  void _avviaReveal(List<DettaglioPronostico> dettaglio) {
    if (_revealAvviato || dettaglio.isEmpty) return;
    _revealAvviato = true;
    final memoria = PageStorage.maybeOf(context);
    final identificatore = (widget.key, 'pronostici-reveal');
    final giaVisto =
        memoria?.readState(context, identifier: identificatore) == true;
    memoria?.writeState(context, true, identifier: identificatore);
    if (!giaVisto && !MediaQuery.disableAnimationsOf(context)) {
      _reveal.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final p = score.pronostici;
    final base = p?.base;
    final ufficio = score.ufficio;
    final dettaglio = _dettaglio;
    _avviaReveal(dettaglio);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.xl,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      children: [
        if (widget.header != null) ...[
          widget.header!,
          const SizedBox(height: AppSpacing.lg),
        ],
        if (dettaglio.isNotEmpty)
          _riepilogoRisposte(dettaglio)
        else ...[
          Icon(
            ufficio
                ? Icons.assignment_late_rounded
                : Icons.assignment_turned_in_rounded,
            size: 56,
            color: colori.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            ufficio ? _titoloUfficio() : 'Fantagiornata Torneo',
            textAlign: TextAlign.center,
            style: testo.titleMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Text(
              formattaPunti(score.punteggioFinale),
              style: AppNumeric.score,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: Text(
              'PUNTI DELLA GIORNATA',
              style: AppTypography.technical.copyWith(
                color: colori.onSurfaceVariant,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        if (ufficio)
          _Riquadro(
            titolo: '${PronosticiRules.ufficio} punti d\'ufficio',
            messaggio: _messaggioUfficio(),
          )
        else if (base == null)
          Text(
            'Dettaglio storico dei pronostici non disponibile.',
            textAlign: TextAlign.center,
            style: testo.bodyMedium,
          )
        else ...[
          _Riga(
            key: const ValueKey('pronostici-riga-base'),
            etichetta: 'Base della scheda',
            valore: formattaPunti(base),
          ),
          _Riga(
            key: const ValueKey('pronostici-riga-punti'),
            etichetta: dettaglio.isEmpty
                ? 'Pronostici indovinati'
                : 'Punti dei pronostici',
            valore: '+${formattaPunti(p!.puntiPronostici)}',
            nota: _nota(p),
          ),
          const Divider(height: AppSpacing.xl),
          _Riga(
            key: const ValueKey('pronostici-riga-totale'),
            etichetta: 'Totale giornata',
            valore: formattaPunti(score.punteggioFinale),
            forte: true,
          ),
          const SizedBox(height: AppSpacing.lg),
          if (dettaglio.isNotEmpty)
            ..._listaRisposte(dettaglio)
          else if (!widget.mostraDettaglio)
            Text(
              'Le soluzioni saranno visibili dopo la pubblicazione.',
              style: testo.bodySmall?.copyWith(color: colori.onSurfaceVariant),
            )
          else
            Text(
              'Una scheda valida parte da ${PronosticiRules.base} punti e '
              'arriva al massimo a ${PronosticiRules.massimo}.',
              style: testo.bodySmall?.copyWith(color: colori.onSurfaceVariant),
            ),
        ],
      ],
    );
  }

  Widget _riepilogoRisposte(List<DettaglioPronostico> dettaglio) {
    final testo = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: const LinearGradient(colors: AppColors.gradientInfo),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Fantagiornata Torneo',
            style: testo.titleMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${formattaPunti(score.punteggioFinale)} punti',
            style: AppNumeric.score.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.md),
          ExcludeSemantics(
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final (indice, riga) in dettaglio.indexed)
                  FadeTransition(
                    opacity: _reveal.drive(
                      CurveTween(
                        curve: Interval(
                          0.6 * indice / dettaglio.length,
                          0.4 + 0.6 * indice / dettaglio.length,
                          curve: Curves.easeOut,
                        ),
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(
                        riga.esito.icona,
                        size: 16,
                        color: riga.esito.colore,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _listaRisposte(List<DettaglioPronostico> dettaglio) => [
    Text('Pronostici', style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: AppSpacing.sm),
    Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        for (final filtro in ['Tutte', 'Corrette', 'Errate'])
          AppFilterChip(
            label: filtro,
            selected: _filtro == filtro,
            onTap: () => setState(() => _filtro = filtro),
            wrapLabel: true,
          ),
      ],
    ),
    const SizedBox(height: AppSpacing.sm),
    FutureBuilder<Map<String, String>>(
      future: widget.testiDomande,
      builder: (context, snapshot) {
        final righe = dettaglio.indexed.where(
          (voce) => switch (_filtro) {
            'Corrette' => voce.$2.esito == EsitoPronostico.corretta,
            'Errate' =>
              voce.$2.esito == EsitoPronostico.errata ||
                  voce.$2.esito == EsitoPronostico.nonRisposta,
            _ => true,
          },
        );
        if (righe.isEmpty) {
          return Text(
            _filtro == 'Corrette'
                ? 'Nessuna risposta corretta.'
                : 'Nessun pronostico errato o senza risposta.',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (indice, riga) in righe)
              _Risposta(
                key: PageStorageKey((widget.key, indice, riga.questionId)),
                titolo:
                    snapshot.data?[riga.questionId] ?? 'Domanda ${indice + 1}',
                riga: riga,
              ),
          ],
        );
      },
    ),
  ];

  /// Il 44 di una giornata torneo non è sempre «scheda mancante»: chi
  /// completa la rosa dopo la deadline lo riceve con `iscrizioneTardiva`
  /// (gestfyp calcolo.js, esitoTardivo). Il titolo dice il motivo vero, come
  /// la Home; senza motivo resta neutro (#105).
  String _titoloUfficio() =>
      motivoUfficioDa(score.ufficioMotivo) == MotivoUfficio.schedaMancante
      ? 'Scheda non compilata'
      : titoloUfficio(score.ufficioMotivo);

  String _messaggioUfficio() {
    final conseguenza =
        'vale il punteggio d\'ufficio, che sostituisce interamente il calcolo '
        'e non parte dalla base di ${PronosticiRules.base} punti.';
    if (motivoUfficioDa(score.ufficioMotivo) == MotivoUfficio.schedaMancante) {
      return 'Nessuna scheda di pronostici salvata entro la scadenza: la '
          'giornata $conseguenza';
    }
    final causa = causaUfficio(score.ufficioMotivo);
    return causa == null
        ? 'La giornata $conseguenza'
        : '$causa: la giornata $conseguenza';
  }

  /// Il conto delle domande, con l'accordo di numero. Le annullate si dicono
  /// solo quando ce ne sono: TP-001 §5 è un'eccezione, non la normalità.
  String _nota(PronosticiScore p) {
    final parti = <String>[
      '${p.corrette} ${p.corrette == 1 ? 'corretta' : 'corrette'}',
      '${p.errate} ${p.errate == 1 ? 'sbagliata' : 'sbagliate'}',
      if (p.annullate > 0)
        '${p.annullate} ${p.annullate == 1 ? 'annullata' : 'annullate'}',
    ];
    return parti.join(' · ');
  }
}

extension on EsitoPronostico {
  String get etichetta => switch (this) {
    EsitoPronostico.corretta => 'Corretta',
    EsitoPronostico.errata => 'Errata',
    EsitoPronostico.annullata => 'Annullata',
    EsitoPronostico.nonRisposta => 'Non risposta',
  };

  IconData get icona => switch (this) {
    EsitoPronostico.corretta => Icons.check_rounded,
    EsitoPronostico.errata => Icons.close_rounded,
    EsitoPronostico.annullata => Icons.remove_rounded,
    EsitoPronostico.nonRisposta => Icons.help_outline_rounded,
  };

  Color get colore => switch (this) {
    EsitoPronostico.corretta => AppColors.successInk,
    EsitoPronostico.errata => AppColors.errorInk,
    _ => AppColors.textSecondary,
  };
}

class _Risposta extends StatelessWidget {
  const _Risposta({super.key, required this.titolo, required this.riga});

  final String titolo;
  final DettaglioPronostico riga;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final punteggio = riga.puntiAssegnati;
    final punti = '${punteggio > 0 ? '+' : ''}${formattaPunti(punteggio)}';
    final esito = riga.esito;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: tema.colorScheme.surfaceContainerLow,
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          key: key,
          expansionAnimationStyle: MediaQuery.disableAnimationsOf(context)
              ? AnimationStyle.noAnimation
              : null,
          title: Text(titolo, style: tema.textTheme.titleSmall),
          subtitle: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                esito.etichetta,
                style: tema.textTheme.labelMedium?.copyWith(
                  color: esito.colore,
                ),
              ),
              Text('$punti ${punteggio.abs() == 1 ? 'punto' : 'punti'}'),
            ],
          ),
          leading: ExcludeSemantics(
            child: Icon(esito.icona, color: esito.colore),
          ),
          shape: const Border(),
          collapsedShape: const Border(),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TestoRisposta(
              'La tua risposta',
              riga.risposta ?? 'Nessuna risposta',
            ),
            if (esito != EsitoPronostico.annullata)
              _TestoRisposta(
                'Soluzione',
                riga.soluzioni.isEmpty
                    ? 'Non disponibile'
                    : riga.soluzioni.join(' · '),
              ),
          ],
        ),
      ),
    );
  }
}

class _TestoRisposta extends StatelessWidget {
  const _TestoRisposta(this.etichetta, this.valore);

  final String etichetta;
  final String valore;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etichetta, style: Theme.of(context).textTheme.labelMedium),
        Text(valore),
      ],
    ),
  );
}

class _Riga extends StatelessWidget {
  const _Riga({
    super.key,
    required this.etichetta,
    required this.valore,
    this.nota,
    this.forte = false,
  });

  final String etichetta;
  final String valore;
  final String? nota;
  final bool forte;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final stile = forte ? testo.titleMedium : testo.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(etichetta, style: stile),
                if (nota != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    nota!,
                    style: testo.bodySmall?.copyWith(
                      color: colori.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(valore, style: stile),
        ],
      ),
    );
  }
}

class _Riquadro extends StatelessWidget {
  const _Riquadro({required this.titolo, required this.messaggio});

  final String titolo;
  final String messaggio;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colori.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colori.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(titolo, style: testo.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            messaggio,
            style: testo.bodySmall?.copyWith(color: colori.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
