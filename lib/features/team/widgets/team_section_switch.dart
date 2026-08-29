import 'package:flutter/material.dart';

import '../../../core/widgets/app_segmented.dart';

enum TeamSection { formation, roster }

TeamSection initialTeamSection({required bool hasSavedLineup}) =>
    hasSavedLineup ? TeamSection.formation : TeamSection.roster;

TeamSection resolveTeamSection({
  required TeamSection? selected,
  required bool hasSavedLineup,
}) => selected ?? initialTeamSection(hasSavedLineup: hasSavedLineup);

/// Selettore di sezione della pagina Squadra: Formazione | Rosa.
///
/// Nel design system questa è **navigazione di primo livello della schermata**,
/// non un filtro di vista: sta attaccata alla testata, occupa tutta la
/// larghezza e si segna con la sottolineatura. Era una pastiglia blu piena
/// dentro una traccia blu all'8%, cioè la forma che il sistema riserva ai
/// filtri — e per giunta alta 40dp, sotto il target minimo.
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
    return AppSegmented(
      variant: SegmentedVariant.sottolineatura,
      enabled: enabled,
      value: selected.name,
      onChanged: (id) => onSelected(
        id == TeamSection.formation.name
            ? TeamSection.formation
            : TeamSection.roster,
      ),
      items: const [
        SegmentedItem(
          id: 'formation',
          label: 'Formazione',
          key: Key('team-section-formation'),
        ),
        SegmentedItem(
          id: 'roster',
          label: 'Rosa',
          key: Key('team-section-roster'),
        ),
      ],
    );
  }
}
