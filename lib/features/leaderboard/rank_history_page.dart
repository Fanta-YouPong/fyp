import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/utils/score_format.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeletons.dart';
import 'services/rank_history.dart';

class RankHistoryPage extends StatefulWidget {
  const RankHistoryPage({super.key, required this.load});

  final Future<List<RankPoint>> Function() load;

  @override
  State<RankHistoryPage> createState() => _RankHistoryPageState();
}

class _RankHistoryPageState extends State<RankHistoryPage> {
  late Future<List<RankPoint>> _result = widget.load();
  int? _selected;
  bool _ranking = true;

  Future<void> _refresh() async {
    final next = widget.load();
    setState(() => _result = next);
    await next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Andamento squadra')),
    body: SafeArea(
      child: FutureBuilder<List<RankPoint>>(
        future: _result,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorState(
              message: 'Impossibile caricare l’andamento.',
              onRetry: _refresh,
            );
          }
          if (!snapshot.hasData) return const SkeletonList();
          final points = snapshot.data!;
          if (!points.any(
            (point) => point.rank != null || point.points != null,
          )) {
            return const EmptyState(
              icon: Icons.show_chart_rounded,
              title: 'Andamento non disponibile',
              message:
                  'Qui compariranno i risultati pubblicati della tua squadra.',
            );
          }
          final selected = _selected ?? points.last.round;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Posizione'),
                      selected: _ranking,
                      onSelected: (_) => setState(() => _ranking = true),
                    ),
                    ChoiceChip(
                      label: const Text('Punti cumulati'),
                      selected: !_ranking,
                      onSelected: (_) => setState(() => _ranking = false),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _ranking
                      ? 'Piazzamento nella classifica di ciascuna giornata.'
                      : 'Somma delle giornate disponibili, prima dei macrobonus.',
                ),
                const SizedBox(height: 16),
                _TrendChart(
                  points: points,
                  selected: selected,
                  ranking: _ranking,
                  onSelect: (n) => setState(() => _selected = n),
                ),
                for (final point in points)
                  if (point.round == selected) _RoundDetail(point: point),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({
    required this.points,
    required this.selected,
    required this.ranking,
    required this.onSelect,
  });

  final List<RankPoint> points;
  final int selected;
  final bool ranking;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final values = [
      for (final point in points)
        ranking ? point.rank?.toDouble() : point.runningPoints,
    ];
    final present = values.whereType<double>().toList();
    final minValue = ranking ? 1.0 : present.fold(0.0, math.min);
    final maxValue = present.fold(ranking ? 1.0 : 0.0, math.max);
    double fraction(double value) {
      final range = math.max(1.0, maxValue - minValue);
      final relative = (value - minValue) / range;
      return ranking ? relative : 1 - relative;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(
          56 * points.length.toDouble(),
          constraints.maxWidth,
        );
        final step = width / points.length;
        const plotHeight = 168.0;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: SizedBox(
            width: width,
            height: plotHeight + 56,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: CustomPaint(
                      painter: _TrendLine(
                        data: [
                          for (final (i, value) in values.indexed)
                            value == null
                                ? null
                                : Offset(
                                    step * (i + .5),
                                    24 + (plotHeight - 48) * fraction(value),
                                  ),
                        ],
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
                for (final (i, point) in points.indexed)
                  Positioned(
                    left: step * (i + .5) - 24,
                    top: values[i] == null
                        ? plotHeight - 48
                        : (plotHeight - 48) * fraction(values[i]!),
                    child: IconButton(
                      tooltip: 'Giornata ${point.round}',
                      isSelected: point.round == selected,
                      onPressed: () => onSelect(point.round),
                      icon: Icon(
                        values[i] == null
                            ? Icons.remove_circle_outline
                            : Icons.circle_outlined,
                      ),
                      selectedIcon: const Icon(Icons.adjust_rounded),
                      color: colors.primary,
                    ),
                  ),
                for (final (i, point) in points.indexed)
                  Positioned(
                    left: i * step,
                    top: plotHeight,
                    width: step,
                    child: ExcludeSemantics(
                      child: Center(child: Text('G${point.round}')),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TrendLine extends CustomPainter {
  const _TrendLine({required this.data, required this.color});

  final List<Offset?> data;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (var i = 1; i < data.length; i++) {
      final a = data[i - 1];
      final b = data[i];
      if (a != null && b != null) canvas.drawLine(a, b, paint);
    }
  }

  @override
  bool shouldRepaint(_TrendLine oldDelegate) =>
      data != oldDelegate.data || color != oldDelegate.color;
}

class _RoundDetail extends StatelessWidget {
  const _RoundDetail({required this.point});

  final RankPoint point;

  @override
  Widget build(BuildContext context) {
    final rank = point.rank;
    final points = point.points;
    final delta = point.delta;
    return Semantics(
      liveRegion: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Giornata ${point.round}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (rank != null) Text('$rankº posto'),
              if (points != null)
                Text('${formattaPunti(points)} punti nella giornata'),
              if (point.runningPoints case final total?)
                Text('${formattaPunti(total)} punti cumulati'),
              if (delta != null)
                Text(switch (delta) {
                  0 => 'Stessa posizione della giornata precedente',
                  > 0 => 'Posizioni guadagnate: $delta',
                  _ => 'Posizioni perse: ${-delta}',
                }),
              if (rank == null && points == null)
                const Text('Risultato non disponibile per questa giornata.'),
            ],
          ),
        ),
      ),
    );
  }
}
