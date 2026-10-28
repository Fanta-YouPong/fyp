import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../core/services/fascia_config.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/fascia_colors.dart';
import '../../../core/widgets/fascia_badge.dart';

/// «TROVA LA FASCIA» — la spiegazione interattiva delle fasce del listone,
/// in testa al regolamento.
///
/// Si sceglie uomini o donne, si muove il rank, e la scheda dice in quale
/// fascia si cade e come si legge l'etichetta. La barra mostra tutto il
/// listone in scala: un segmento per fascia, nella tinta della sua categoria
/// ([fasciaColor]), e si tocca per saltarci.
///
/// I numeri vengono SOLO da [fasceUfficiali]: è la stessa tabella con cui il
/// gioco assegna la fascia a ogni atleta. È la versione nativa del componente
/// che il sito mostra nel regolamento (`/regolamento#fasce`).
class FasceExplorer extends StatefulWidget {
  const FasceExplorer({super.key, this.tabelle = fasceUfficiali});

  /// Iniettabile per i test; in produzione le tabelle ufficiali.
  final FasciaConfig tabelle;

  @override
  State<FasceExplorer> createState() => _FasceExplorerState();
}

/// Un segmento della barra: la fascia e il suo tratto in percentuale.
class _Segmento {
  const _Segmento(this.fascia, this.x, this.w);
  final FasciaDef fascia;
  final double x;
  final double w;
}

/// Larghezza minima di un segmento, in frazione della barra. La 1.1 maschile
/// copre 6 rank su 1000: in scala vera sarebbe un filo impossibile da
/// toccare. Le fasce piccole si allargano a questo minimo, le altre si
/// stringono in proporzione.
const double _minW = 0.075;

const List<String> _ordinali = [
  'prima',
  'seconda',
  'terza',
  'quarta',
  'quinta',
  'sesta',
];

/// Distribuisce la barra: ogni fascia in proporzione al suo numero di rank,
/// ma mai sotto [_minW]. Si ripete finché nessuna fascia scende sotto il
/// minimo: allargare le piccole stringe le altre, e una fascia media (la 3.1
/// maschile) può finire a sua volta sotto la soglia.
List<_Segmento> _scala(List<FasciaDef> fasce) {
  final grezze = [
    for (final f in fasce) (f.rankMax - f.rankMin + 1).toDouble(),
  ];
  final minime = <int>{};
  var larghezze = <double>[];
  for (var giro = 0; giro < fasce.length; giro++) {
    final libere = [
      for (var i = 0; i < fasce.length; i++)
        if (!minime.contains(i)) grezze[i],
    ].fold<double>(0, (a, b) => a + b);
    final resto = 1 - minime.length * _minW;
    larghezze = [
      for (var i = 0; i < fasce.length; i++)
        minime.contains(i) ? _minW : grezze[i] / libere * resto,
    ];
    final nuove = {
      for (var i = 0; i < fasce.length; i++)
        if (!minime.contains(i) && larghezze[i] < _minW) i,
    };
    if (nuove.isEmpty) break;
    minime.addAll(nuove);
  }
  var x = 0.0;
  return [
    for (var i = 0; i < fasce.length; i++)
      () {
        final seg = _Segmento(fasce[i], x, larghezze[i]);
        x += larghezze[i];
        return seg;
      }(),
  ];
}

class _FasceExplorerState extends State<FasceExplorer> {
  String _sesso = 'M';
  int _rank = 57;

  List<FasciaDef> get _tabella => widget.tabelle.tabellaFor(_sesso);
  int get _max => widget.tabelle.maxRankFor(_sesso);

  void _cambiaSesso(String s) => setState(() {
    _sesso = s;
    _rank = _rank.clamp(1, _max);
  });

  void _vaiA(int r) => setState(() => _rank = r.clamp(1, _max));

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final testo = tema.textTheme;
    final colori = tema.colorScheme;

    final segmenti = _scala(_tabella);
    final corrente = segmenti.firstWhere(
      (s) => s.fascia.contains(_rank),
      orElse: () => segmenti.first,
    );
    final f = corrente.fascia;
    final n = int.parse(f.label.split('.')[1]);
    final cat = f.categoria;
    final span = f.rankMax - f.rankMin + 1;
    final posizione =
        corrente.x + (_rank - f.rankMin + 0.5) / span * corrente.w;
    final altro = _sesso == 'M' ? 'F' : 'M';
    final gemella = widget.tabelle
        .tabellaFor(altro)
        .where((x) => x.label == f.label)
        .firstOrNull;
    final chi = _sesso == 'M' ? 'un uomo' : 'una donna';
    final altri = altro == 'M' ? 'gli uomini' : 'le donne';

    int daPosizione(double p) {
      final s = segmenti.firstWhere(
        (x) => p <= x.x + x.w,
        orElse: () => segmenti.last,
      );
      final sp = s.fascia.rankMax - s.fascia.rankMin + 1;
      return (s.fascia.rankMin + ((p - s.x) / s.w * sp).floor()).clamp(
        s.fascia.rankMin,
        s.fascia.rankMax,
      );
    }

    return Card(
      key: const Key('fasce-explorer'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'LE FASCE DEL LISTONE',
              style: testo.labelSmall?.copyWith(color: colori.primary),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('Trova la fascia di un rank', style: testo.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Ogni categoria è divisa in fasce. Il primo numero è la '
              'categoria, il secondo la fascia dentro la categoria. Il rank '
              'è la posizione nel ranking FITeT, separato fra uomini e donne.',
              style: testo.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            SegmentedButton<String>(
              key: const Key('fasce-sesso'),
              segments: const [
                ButtonSegment(value: 'M', label: Text('Uomini')),
                ButtonSegment(value: 'F', label: Text('Donne')),
              ],
              selected: {_sesso},
              showSelectedIcon: false,
              onSelectionChanged: (s) => _cambiaSesso(s.first),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Text('Rank', style: testo.titleSmall),
                const Spacer(),
                IconButton(
                  key: const Key('fasce-meno'),
                  tooltip: 'Rank precedente',
                  onPressed: _rank > 1 ? () => _vaiA(_rank - 1) : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text(
                  '$_rank',
                  key: const Key('fasce-rank'),
                  style: testo.titleLarge,
                ),
                IconButton(
                  key: const Key('fasce-piu'),
                  tooltip: 'Rank successivo',
                  onPressed: _rank < _max ? () => _vaiA(_rank + 1) : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            // Lo slider si muove nella scala della barra, così il cursore
            // resta sopra il segmento della sua fascia.
            // Senza margini laterali: il cursore deve cadere sopra il
            // segmento della sua fascia, non qualche pixel accanto.
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              ),
              child: Slider(
                key: const Key('fasce-slider'),
                value: posizione.clamp(0, 1),
                semanticFormatterCallback: (_) =>
                    'rank $_rank, fascia ${f.label}',
                onChanged: (p) => _vaiA(daPosizione(p)),
              ),
            ),
            LayoutBuilder(
              builder: (context, c) {
                final w = math.max(c.maxWidth, 48 / _minW);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: w,
                    height: 66,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (final s in segmenti)
                          Positioned(
                            left: s.x * w,
                            width: s.w * w,
                            top: 0,
                            height: 48,
                            child: _SegmentoBarra(
                              segmento: s,
                              attivo: identical(s, corrente),
                              larghezza: s.w * w,
                              onTap: () => _vaiA(s.fascia.rankMin),
                            ),
                          ),
                        Positioned(
                          left: posizione * w - 12,
                          top: 46,
                          child: Icon(
                            Icons.arrow_drop_up,
                            size: 24,
                            color: colori.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'rank 1 · fascia più alta',
                    style: testo.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text('rank $_max', style: testo.bodySmall),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              key: const Key('fasce-risultato'),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colori.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FasciaBadge(fascia: f.label, size: FasciaBadgeSize.grande),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Al rank $_rank $chi è in fascia ${f.label}.',
                            style: testo.titleSmall,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '$cat = la categoria: $catª\n'
                            '$n = la ${n <= _ordinali.length ? _ordinali[n - 1] : '$nª'} '
                            'fascia della $catª categoria\n'
                            'Rank ${f.rankMin}–${f.rankMax}; '
                            '${gemella != null ? 'per $altri la ${f.label} va da ${gemella.rankMin} a ${gemella.rankMax}' : 'fra $altri la ${f.label} non esiste'}.',
                            style: testo.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentoBarra extends StatelessWidget {
  const _SegmentoBarra({
    required this.segmento,
    required this.attivo,
    required this.larghezza,
    required this.onTap,
  });

  final _Segmento segmento;
  final bool attivo;
  final double larghezza;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = segmento.fascia;
    final tinta = fasciaColor(f.label);
    final testo = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: attivo,
      label: 'Fascia ${f.label}: rank ${f.rankMin}–${f.rankMax}',
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('fasce-seg-${f.label}'),
        onTap: onTap,
        child: Padding(
          // Il filo fra un segmento e l'altro.
          padding: const EdgeInsets.only(right: 2),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              color: tinta.withValues(alpha: attivo ? 1 : 0.72),
              borderRadius: BorderRadius.circular(AppRadius.xs),
              border: attivo
                  ? Border.all(
                      color: Theme.of(context).colorScheme.onSurface,
                      width: 2,
                    )
                  : null,
            ),
            alignment: Alignment.center,
            // L'etichetta solo dove entra: il risultato sotto la ripete in
            // grande per la fascia scelta.
            child: larghezza >= 22
                ? Text(
                    f.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    style: testo.labelSmall?.copyWith(
                      color: fasciaOnColor(),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0,
                      fontSize: larghezza >= 34 ? null : 10,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
