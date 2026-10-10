import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/schieramento_window.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/status_banner.dart';
import '../../calendar/widgets/scadenza_giornata_strip.dart';

/// Cosa mostra la scheda Formazione quando la giornata bersaglio si gioca a
/// PRONOSTICI (FYP-CONTRACT-TP-001 §1).
///
/// Non e' uno stato d'errore e non e' una formazione bloccata: e' una
/// giornata che si gioca in un altro modo, e la schermata lo dice con il
/// varco verso il posto giusto.
class GiornataTorneoView extends StatelessWidget {
  const GiornataTorneoView({super.key, required this.finestra});

  final FinestraSchieramento finestra;

  @override
  Widget build(BuildContext context) {
    final giornata = finestra.giornataTarget;
    final numero = giornata == null ? '' : '${giornata.numero}ª Giornata: ';
    return ListView(
      padding: const EdgeInsets.all(AppLayout.pagePadding),
      children: [
        // Che torneo è e entro quando si compila: prima del perché.
        ScadenzaGiornataStrip(
          finestra: finestra,
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
        ),
        StatusBanner(
          key: const ValueKey('team-giornata-torneo'),
          kind: StatusKind.info,
          icon: Icons.help_outline_rounded,
          title: 'Questa giornata si gioca con i pronostici',
          message:
              '${numero}non si schiera la formazione. Rispondi alle dieci '
              'domande della scheda entro la scadenza: parti da 60 punti e '
              'arrivi fino a 90.',
          actionLabel: 'Vai ai pronostici',
          onAction: () => context.push(kPronosticiPath),
        ),
      ],
    );
  }
}
