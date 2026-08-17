import 'package:flutter/material.dart';

class SeasonHeader extends StatelessWidget {
  const SeasonHeader({
    required this.title,
    required this.seasonLabel,
    super.key,
  });

  final String title;
  final String seasonLabel;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 4),
      Text(seasonLabel, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
