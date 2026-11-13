import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/date_format_it.dart';
import 'cup_catalog.dart';
import 'cup_result.dart';

IconData cupSeasonIcon(String id) => switch (id) {
  'autunno' => Icons.eco_outlined,
  'inverno' => Icons.ac_unit,
  _ => Icons.local_florist_outlined,
};

class CupIndexPage extends StatefulWidget {
  const CupIndexPage({super.key});

  @override
  State<CupIndexPage> createState() => _CupIndexPageState();
}

class _CupIndexPageState extends State<CupIndexPage> {
  late final _dates = watchCupDates();
  late final _results = watchCupsWithResults();
  late final _closed = watchClosedCups();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Coppe')),
    body: StreamBuilder<Map<String, DateTime>>(
      stream: _dates,
      builder: (context, dates) => StreamBuilder<Set<String>>(
        stream: _results,
        builder: (context, results) => StreamBuilder<List<String>>(
          stream: _closed,
          builder: (context, closed) {
            final archived = closed.data ?? const [];
            final now = DateTime.now();
            final active = cupNames.keys
                .where(
                  (id) =>
                      !archived.contains(id) &&
                      cupVisible(
                        dates.data?[id],
                        now,
                        hasResults: results.data?.contains(id) ?? false,
                      ),
                )
                .toList();
            Widget tile(String id, {required bool finished}) {
              final date = dates.data?[id];
              final status = finished
                  ? 'Conclusa'
                  : date != null && now.isBefore(date)
                  ? 'In programma'
                  : 'In corso';
              return Card(
                child: ListTile(
                  leading: Icon(cupSeasonIcon(id)),
                  title: Text(cupNames[id]!),
                  subtitle: Text(
                    '$status · ${cupRounds[id]}${date != null && !finished ? ' · ${formatGiornoMeseIt(date.toLocal())}' : ''}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/leaderboard/coppe/$id'),
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (active.isNotEmpty) ...[
                  Text(
                    'Da seguire',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  for (final id in active.reversed) tile(id, finished: false),
                ],
                if (archived.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Risultati delle coppe',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  for (final id in archived.reversed) tile(id, finished: true),
                ],
                if (active.isEmpty && archived.isEmpty)
                  if (dates.hasError || results.hasError || closed.hasError)
                    const Text('Le coppe non sono disponibili al momento.')
                  else if (!dates.hasData ||
                      !results.hasData ||
                      !closed.hasData)
                    const Center(child: CircularProgressIndicator())
                  else
                    const Text(
                      'La prossima coppa comparirà una settimana prima dell’inizio.',
                    ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
