import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'cup_catalog.dart';
import 'cup_result.dart';

class CupBadge extends StatelessWidget {
  const CupBadge({super.key, required this.award, this.expanded = false});

  final CupAward award;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final (ink, surface) = switch (award.rank) {
      1 => (AppColors.podiumGold, AppColors.podiumGoldSoft),
      2 => (AppColors.podiumSilver, AppColors.podiumSilverSoft),
      _ => (AppColors.podiumBronze, AppColors.podiumBronzeSoft),
    };
    final label = '${award.rank}º posto · ${cupDefinitions[award.cup]!.name}';
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        label: label,
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: expanded ? 10 : 4,
              vertical: expanded ? 6 : 2,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.emoji_events_outlined,
                  color: ink,
                  size: expanded ? 18 : 13,
                ),
                const SizedBox(width: 3),
                if (expanded)
                  Flexible(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                else
                  Text(
                    '${award.rank}º',
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.4),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CupAwardHistory extends StatefulWidget {
  const CupAwardHistory({super.key, required this.uid});
  final String uid;

  @override
  State<CupAwardHistory> createState() => _CupAwardHistoryState();
}

class _CupAwardHistoryState extends State<CupAwardHistory> {
  late Future<List<CupAward>> _awards;

  @override
  void initState() {
    super.initState();
    _awards = loadCupAwards(widget.uid);
  }

  @override
  void didUpdateWidget(CupAwardHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.uid != oldWidget.uid) _awards = loadCupAwards(widget.uid);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<CupAward>>(
    future: _awards,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(() => _awards = loadCupAwards(widget.uid)),
          child: const Text('Riprova a caricare i badge delle coppe'),
        );
      }
      final awards = snapshot.data;
      if (awards == null || awards.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final award in awards) CupBadge(award: award, expanded: true),
          ],
        ),
      );
    },
  );
}
