import 'package:flutter/material.dart';

import '../../../core/models/fantagiornata_model.dart';
import '../../scores/pagelle_logic.dart';

sealed class FormationContent {
  const FormationContent();
}

class CurrentFormationContent extends FormationContent {
  const CurrentFormationContent();

  @override
  bool operator ==(Object other) => other is CurrentFormationContent;

  @override
  int get hashCode => runtimeType.hashCode;
}

class MatchdayFormationContent extends FormationContent {
  const MatchdayFormationContent(this.gid);

  final String gid;

  @override
  bool operator ==(Object other) =>
      other is MatchdayFormationContent && other.gid == gid;

  @override
  int get hashCode => Object.hash(runtimeType, gid);
}

class FormationContentSelector extends StatelessWidget {
  const FormationContentSelector({
    super.key = const Key('formation-content-selector'),
    required this.selected,
    required this.giornate,
    required this.onSelected,
  });

  final FormationContent selected;
  final List<FantagiornataModel> giornate;
  final ValueChanged<FormationContent> onSelected;

  @override
  Widget build(BuildContext context) {
    final newestFirst = [...giornate]
      ..sort((a, b) => b.numero.compareTo(a.numero));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: DropdownButtonFormField<FormationContent>(
        initialValue: selected,
        isExpanded: true,
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        items: [
          const DropdownMenuItem(
            value: CurrentFormationContent(),
            child: Text('Formazione corrente'),
          ),
          for (final giornata in newestFirst)
            DropdownMenuItem(
              value: MatchdayFormationContent(giornata.id),
              child: Text(etichettaGiornata(giornata.id)),
            ),
        ],
        onChanged: (value) {
          if (value != null) onSelected(value);
        },
      ),
    );
  }
}
