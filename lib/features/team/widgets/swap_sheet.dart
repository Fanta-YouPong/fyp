import 'package:flutter/material.dart';

import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/player_tile.dart';
import '../bloc/lineup_bloc.dart';
import '../bloc/lineup_event.dart';
import '../bloc/lineup_state.dart';

/// Bottom-sheet di scambio quando il reparto di destinazione è pieno:
/// tap su chi esce = scambio immediato con [entrante].
///
/// Per i titolari i candidati all'uscita sono SOLO quelli dello stesso
/// gruppo di categoria (1ª/2ª o 3ª/4ª) dell'entrante: togliere dall'altro
/// gruppo lascerebbe la formazione invalida per i vincoli di categoria.
Future<void> showSwapSheet({
  required BuildContext context,
  required LineupBloc bloc,
  required PlayerModel entrante,
  required bool versoTitolari,
}) {
  final s = bloc.state;
  if (s is! LineupActive) return Future.value();
  final draft = s.draft;

  final List<PlayerModel> uscenti;
  final String titolo;
  if (versoTitolari) {
    final gruppo12 = entrante.categoria <= 2;
    uscenti = draft.titolari
        .where((p) => (p.categoria <= 2) == gruppo12)
        .toList();
    titolo = 'Titolari al completo: chi esce?';
  } else {
    uscenti = List.of(draft.panchina);
    titolo = 'Panchina piena: chi esce?';
  }

  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titolo, style: Theme.of(sheetContext).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Entra: ${entrante.nome} (${entrante.categoria}ª categoria)',
                style: Theme.of(sheetContext).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final uscente in uscenti)
                      PlayerTile(
                        player: uscente,
                        trailing: [
                          IconButton(
                            icon: const Icon(
                              Icons.swap_horiz_rounded,
                              color: AppColors.brandBlue,
                              size: 26,
                            ),
                            tooltip: 'Scambia con ${uscente.nome}',
                            onPressed: () {
                              // FIFO: prima l'uscita, poi l'ingresso — la
                              // guardia del bloc trova lo slot già libero.
                              bloc.add(MovePlayerToRiserve(uscente));
                              bloc.add(
                                versoTitolari
                                    ? MovePlayerToTitolari(entrante)
                                    : MovePlayerToPanchina(entrante),
                              );
                              Navigator.pop(sheetContext);
                            },
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
