import 'package:flutter/material.dart';

class FutureFeatureBadge extends StatelessWidget {
  const FutureFeatureBadge({
    required this.label,
    this.icon = Icons.science_outlined,
    super.key,
  });

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Chip(
    avatar: Icon(icon, size: 18),
    label: Text(label),
    visualDensity: VisualDensity.compact,
  );
}
