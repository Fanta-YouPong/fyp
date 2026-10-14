import 'package:flutter/material.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_banner.dart';
import '../models/lineup_draft.dart';

/// I due blocchi della formazione, **impilati su telefono e affiancati da
/// 600 px in su** (opzione B scelta dal titolare il 14/10/2026).
///
/// Perché i blocchi e non «Titolari» e «Panchina»: un titolare S.V. viene
/// sostituito solo dal primo panchinaro DELLO STESSO BLOCCO. Con la panchina in
/// una lista a parte non si capiva chi entra per chi — segnalazione di un
/// utente; ora ogni blocco porta sotto i suoi titolari i suoi cambi.
class BlocchiFormazione extends StatelessWidget {
  const BlocchiFormazione({super.key, required this.builder});

  /// Costruisce la sezione di un blocco, di norma una [SezioneBlocco].
  final Widget Function(BuildContext context, BloccoFormazione blocco) builder;

  /// Sotto questa larghezza DISPONIBILE i blocchi restano impilati anche su
  /// tablet: con la NavigationRail o una finestra stretta, due colonne da meno
  /// di 260 px non contengono le tre schede dei titolari.
  static const double larghezzaMinimaAffiancati = 520;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => _disponi(
        context,
        affiancati:
            !context.isCompact &&
            constraints.maxWidth >= larghezzaMinimaAffiancati,
      ),
    );
  }

  Widget _disponi(BuildContext context, {required bool affiancati}) {
    final alto = builder(context, BloccoFormazione.alto);
    final basso = builder(context, BloccoFormazione.basso);
    if (!affiancati) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          alto,
          const SizedBox(height: AppSpacing.lg),
          basso,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: alto),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: basso),
      ],
    );
  }
}

/// Sezione di un blocco: titolo con la quota dei titolari, i titolari, poi
/// «Cambi del blocco …» nell'ordine di subentro — o l'avviso che non ce ne
/// sono.
class SezioneBlocco extends StatelessWidget {
  const SezioneBlocco({
    super.key,
    required this.blocco,
    required this.draft,
    required this.titolari,
    required this.cambi,
    this.inCoda,
  });

  final BloccoFormazione blocco;
  final LineupDraft draft;

  /// I titolari del blocco, già impaginati (griglia nel riepilogo, righe con
  /// le azioni in modifica).
  final Widget titolari;

  /// I panchinari del blocco, già impaginati. Ignorato quando il blocco non
  /// ha cambi: al suo posto c'è l'avviso.
  final Widget cambi;

  /// Contenuto in fondo alla sezione (es. il varco per aggiungere).
  final Widget? inCoda;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schierati = draft.titolariDi(blocco).length;
    final nCambi = draft.panchinaDi(blocco).length;
    return KeyedSubtree(
      key: Key('blocco-${blocco.name}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: blocco.titolo,
            meta: blocco.categorie,
            count: '$schierati / ${blocco.quotaTitolari}',
            complete: schierati == blocco.quotaTitolari,
          ),
          titolari,
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text.rich(
              TextSpan(
                text: 'Cambi del blocco ${blocco.nome}',
                children: [
                  if (nCambi > 0)
                    TextSpan(
                      text: '  · in ordine di subentro',
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              style: tema.textTheme.titleSmall,
            ),
          ),
          if (nCambi > 0) cambi else AvvisoCambi(blocco: blocco, draft: draft),
          ?inCoda,
        ],
      ),
    );
  }
}

/// Avviso del blocco senza cambi.
///
/// Due casi: panchina ancora vuota (informativo), oppure panchina tutta
/// nell'altro blocco — qui l'avviso diventa un suggerimento, perché un
/// titolare S.V. di questo blocco resterebbe senza sostituto.
class AvvisoCambi extends StatelessWidget {
  const AvvisoCambi({super.key, required this.blocco, required this.draft});

  final BloccoFormazione blocco;
  final LineupDraft draft;

  @override
  Widget build(BuildContext context) {
    final sbilanciata = draft.bloccoSenzaCambi == blocco;
    // «di 1ª o 2ª»: qui si parla di UN atleta, che è dell'una o dell'altra.
    final unaDelle = blocco.categorie.replaceFirst(' e ', ' o ');
    return StatusBanner(
      key: Key('avviso-cambi-${blocco.name}'),
      kind: sbilanciata ? StatusKind.warning : StatusKind.info,
      title: 'Nessun cambio per il blocco ${blocco.nome}',
      message: sbilanciata
          ? 'Tutti i panchinari sono del blocco ${blocco.altro.nome}: se un '
                'titolare di $unaDelle non gioca, nessuno entra al '
                'suo posto. Conviene mettere in panchina anche qualcuno di '
                '$unaDelle.'
          : 'Un titolare di $unaDelle che non gioca viene sostituito solo '
                'da un panchinaro di $unaDelle.',
    );
  }
}
