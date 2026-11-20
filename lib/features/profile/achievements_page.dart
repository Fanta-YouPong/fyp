import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../../core/constants/backend.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeletons.dart';

const _catalog = [
  (
    id: 'firstLineup',
    name: 'Prima formazione',
    detail: 'Salva una formazione valida completa.',
    icon: Icons.groups_2_outlined,
  ),
  (
    id: 'firstRound',
    name: 'Esordio',
    detail: 'Completa una giornata con un risultato ufficiale.',
    icon: Icons.sports_score_outlined,
  ),
  (
    id: 'firstH2hWin',
    name: 'Prima vittoria H2H',
    detail: 'Vinci uno scontro diretto in una lega.',
    icon: Icons.compare_arrows_rounded,
  ),
  (
    id: 'firstPlace',
    name: 'In testa',
    detail: 'Conquista il primo posto ufficiale in una giornata.',
    icon: Icons.looks_one_outlined,
  ),
  (
    id: 'firstCupPodium',
    name: 'Sul podio',
    detail: 'Chiudi una Coppa tra i primi tre.',
    icon: Icons.leaderboard_outlined,
  ),
  (
    id: 'firstCupWin',
    name: 'Coppa vinta',
    detail: 'Conquista una Coppa ufficiale, anche a pari merito.',
    icon: Icons.emoji_events_outlined,
  ),
  (
    id: 'consecutiveRounds',
    name: 'Tre di fila',
    detail: 'Completa tre giornate consecutive con un risultato ufficiale.',
    icon: Icons.bolt_outlined,
  ),
];

class AchievementsPage extends StatefulWidget {
  const AchievementsPage({super.key, this.load});

  final Future<Set<String>> Function()? load;

  @override
  State<AchievementsPage> createState() => _AchievementsPageState();
}

class _AchievementsPageState extends State<AchievementsPage> {
  late Future<Set<String>> _result = _load();

  Future<Set<String>> _load() async {
    if (widget.load case final load?) return load();
    final response = await FirebaseFunctions.instanceFor(
      region: kFunctionsRegion,
    ).httpsCallable('getPersonalAchievements').call<Map<String, dynamic>>();
    return {
      for (final entry in response.data.entries)
        if (entry.value == true) entry.key,
    };
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Riconoscimenti')),
      body: SafeArea(
        child: FutureBuilder<Set<String>>(
          future: _result,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ErrorState(
                message: 'Impossibile caricare i riconoscimenti.',
                onRetry: () => setState(() => _result = _load()),
              );
            }
            if (!snapshot.hasData) return const SkeletonList();
            final unlocked = snapshot.data!;
            final complete = _catalog
                .where((item) => unlocked.contains(item.id))
                .length;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    '$complete di ${_catalog.length} ottenuti',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 12),
                for (final item in _catalog) ...[
                  Builder(
                    builder: (context) {
                      final earned = unlocked.contains(item.id);
                      final icon = CircleAvatar(
                        foregroundColor: earned
                            ? colors.onPrimaryContainer
                            : colors.onSurfaceVariant,
                        backgroundColor: earned
                            ? colors.primaryContainer
                            : colors.surfaceContainerHighest,
                        child: Icon(
                          earned ? item.icon : Icons.lock_outline_rounded,
                        ),
                      );
                      return Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          leading: ExcludeSemantics(
                            child: earned && !reduce
                                ? TweenAnimationBuilder<double>(
                                    tween: Tween(begin: .65, end: 1),
                                    duration: const Duration(milliseconds: 220),
                                    builder: (_, value, child) =>
                                        Opacity(opacity: value, child: child),
                                    child: icon,
                                  )
                                : icon,
                          ),
                          title: Text(item.name),
                          subtitle: Text(
                            '${earned ? 'Ottenuto' : 'Da ottenere'} · ${item.detail}',
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
