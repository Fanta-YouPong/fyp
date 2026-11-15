import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/date_format_it.dart';
import 'cup_catalog.dart';
import 'cup_result.dart';

class CupCalendarClock extends StatefulWidget {
  const CupCalendarClock({
    super.key,
    required this.dates,
    required this.builder,
  });

  final Iterable<DateTime> dates;
  final Widget Function(BuildContext, DateTime) builder;

  @override
  State<CupCalendarClock> createState() => _CupCalendarClockState();
}

class _CupCalendarClockState extends State<CupCalendarClock>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _timer?.cancel();
    final now = DateTime.now();
    final boundaries = [
      for (final date in widget.dates) ...[
        date.subtract(const Duration(days: 7)),
        date,
      ],
    ].where((date) => date.isAfter(now)).toList()..sort();
    if (boundaries.isNotEmpty) {
      _timer = Timer(boundaries.first.difference(now), () => setState(() {}));
    }
    return widget.builder(context, now);
  }
}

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
  Stream<Map<String, DateTime>> _dates = watchCupDates();
  Stream<Map<String, CupStatus>> _statuses = watchCupStatuses();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Coppe')),
    body: StreamBuilder<Map<String, DateTime>>(
      stream: _dates,
      builder: (context, dates) => StreamBuilder<Map<String, CupStatus>>(
        stream: _statuses,
        builder: (context, statuses) => CupCalendarClock(
          dates: dates.data?.values ?? const [],
          builder: (context, now) {
            final archived = cupDefinitions.keys
                .where((id) => statuses.data?[id]?.closed ?? false)
                .toSet();
            final active = cupDefinitions.keys
                .where(
                  (id) =>
                      !archived.contains(id) &&
                      cupVisible(
                        dates.data?[id],
                        now,
                        hasResults: statuses.data?[id]?.played ?? false,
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
                  title: Text(cupDefinitions[id]!.name),
                  subtitle: Text(
                    '$status · ${cupRoundLabel(id)}${date != null && !finished ? ' · ${formatGiornoMeseIt(date.toLocal())}' : ''}',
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
                  for (final id in archived.toList().reversed)
                    tile(id, finished: true),
                ],
                if (active.isEmpty && archived.isEmpty)
                  if (dates.hasError || statuses.hasError)
                    TextButton(
                      onPressed: () => setState(() {
                        _dates = watchCupDates();
                        _statuses = watchCupStatuses();
                      }),
                      child: const Text('Riprova a caricare le coppe'),
                    )
                  else if (!dates.hasData || !statuses.hasData)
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
