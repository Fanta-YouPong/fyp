import 'package:flutter/material.dart';

class ActivityTimeline extends StatelessWidget {
  const ActivityTimeline({required this.entries, super.key});

  final List<String> entries;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final entry in entries)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.circle, size: 10),
          title: Text(entry),
        ),
    ],
  );
}
