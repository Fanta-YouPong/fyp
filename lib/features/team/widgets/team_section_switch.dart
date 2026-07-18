import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

enum TeamSection { formation, roster }

TeamSection initialTeamSection({required bool hasSavedLineup}) =>
    hasSavedLineup ? TeamSection.formation : TeamSection.roster;

TeamSection resolveTeamSection({
  required TeamSection? selected,
  required bool hasSavedLineup,
}) =>
    selected ?? initialTeamSection(hasSavedLineup: hasSavedLineup);

class TeamSectionSwitch extends StatelessWidget {
  const TeamSectionSwitch({
    super.key = const Key('team-section-switch'),
    required this.selected,
    required this.onSelected,
    this.enabled = true,
  });

  final TeamSection selected;
  final ValueChanged<TeamSection> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget segment({
      required Key key,
      required String label,
      required TeamSection section,
    }) {
      final isSelected = selected == section;
      return Expanded(
        child: Semantics(
          key: key,
          button: true,
          enabled: enabled,
          selected: isSelected,
          label: label,
          child: InkWell(
            excludeFromSemantics: true,
            borderRadius: BorderRadius.circular(10),
            onTap: !enabled || isSelected ? null : () => onSelected(section),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.electricBlue : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : AppColors.electricBlue,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.electricBlue.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            segment(
              key: const Key('team-section-formation'),
              label: 'Formazione',
              section: TeamSection.formation,
            ),
            segment(
              key: const Key('team-section-roster'),
              label: 'Rosa',
              section: TeamSection.roster,
            ),
          ],
        ),
      ),
    );
  }
}
