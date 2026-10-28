import 'package:flutter/material.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../bloc/lineup_bloc.dart';
import '../bloc/lineup_event.dart';
import '../bloc/lineup_state.dart';
import '../models/lineup_draft.dart';
import 'player_row.dart';

/// Bottom-sheet di scambio quando il reparto di destinazione è pieno:
/// tap su chi esce = scambio immediato con [entrante].
///
/// Per i titolari i candidati all'uscita sono SOLO quelli dello stesso
/// blocco (1ª/2ª o 3ª/4ª) dell'entrante: togliere dall'altro blocco
/// lascerebbe la formazione invalida per i vincoli di categoria.
///
/// Per la panchina vengono PRIMA i cambi dello stesso blocco dell'entrante:
/// è lo scambio che lascia invariato chi copre chi. L'entrante prende il
/// posto dell'uscente nell'ordine di subentro. I cambi dell'altro blocco
/// restano scambiabili, sotto, con il loro titolo.
Future<void> showSwapSheet({
  required BuildContext context,
  required LineupBloc bloc,
  required PlayerModel entrante,
  required bool versoTitolari,
}) {
  final s = bloc.state;
  if (s is! LineupActive) return Future.value();
  final draft = s.draft;

  final blocco = BloccoFormazione.di(entrante.categoria);
  // Gruppi di candidati all'uscita, ciascuno col suo titolo (null = nessun
  // titolo: c'è un gruppo solo).
  final List<(String?, List<PlayerModel>)> gruppi;
  final String titolo;
  if (versoTitolari) {
    gruppi = [(null, draft.titolariDi(blocco))];
    titolo = 'Titolari al completo: chi esce?';
  } else {
    gruppi = [
      for (final b in [blocco, blocco.altro])
        if (draft.panchinaDi(b).isNotEmpty)
          ('Cambi del blocco ${b.nome}', draft.panchinaDi(b)),
    ];
    titolo = 'Panchina piena: chi esce?';
  }

  // Fondo e raggio arrivano dal BottomSheetTheme: erano riscritti qui con un
  // raggio 20 che non appartiene alla scala — il token del foglietto e'
  // `AppRadius.sheet` (22), e tenerlo inline faceva di questo l'unico
  // foglietto dell'app con una curvatura sua.
  return showAppBottomSheet<void>(
    context: context,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppLayout.pagePadding,
            AppSpacing.sm,
            AppLayout.pagePadding,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titolo, style: Theme.of(sheetContext).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Entra ${entrante.nome} · ${entrante.categoria}ª categoria · '
                '${blocco.titolo.toLowerCase()}',
                style: Theme.of(
                  sheetContext,
                ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
              ),
              const SizedBox(height: AppSpacing.md),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final (titoloGruppo, uscenti) in gruppi) ...[
                      if (titoloGruppo != null)
                        Padding(
                          padding: const EdgeInsets.only(
                            top: AppSpacing.xs,
                            bottom: AppSpacing.sm,
                          ),
                          child: Text(
                            titoloGruppo,
                            style: Theme.of(sheetContext).textTheme.titleSmall,
                          ),
                        ),
                      for (final (i, uscente) in uscenti.indexed)
                        PlayerRow(
                          player: uscente,
                          // In panchina conta l'ordine di subentro.
                          orderIndex: versoTitolari ? null : i + 1,
                          actions: [
                            IconButton(
                              // Gradino d'icona di riga (21), non un 28 fuori
                              // scala. Il target resta 48 per costruzione.
                              icon: const Icon(
                                Icons.swap_horiz_rounded,
                                color: AppColors.brandBlue,
                                size: 21,
                              ),
                              tooltip: 'Scambia',
                              onPressed: () {
                                if (versoTitolari) {
                                  // FIFO: prima l'uscita, poi l'ingresso — la
                                  // guardia del bloc trova lo slot già libero.
                                  bloc.add(MovePlayerToRiserve(uscente));
                                  bloc.add(MovePlayerToTitolari(entrante));
                                } else {
                                  // In panchina l'entrante eredita il posto
                                  // dell'uscente nell'ordine di subentro.
                                  bloc.add(
                                    ScambiaPanchinaro(
                                      uscente: uscente,
                                      entrante: entrante,
                                    ),
                                  );
                                }
                                Navigator.pop(sheetContext);
                              },
                            ),
                          ],
                        ),
                    ],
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
