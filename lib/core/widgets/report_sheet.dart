import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import 'app_bottom_sheet.dart';
import '../constants/backend.dart';
import '../constants/environment.dart';
import '../moderation/blocked_users_store.dart';
import '../services/documenti_service.dart';
import '../theme/app_tokens.dart';
import 'app_snackbar.dart';
import 'support_dialog.dart';

/// Che cosa si sta segnalando.
enum ReportTargetType {
  utente,
  lega;

  String get etichetta => this == ReportTargetType.utente ? 'utente' : 'lega';
}

/// Il bersaglio di una segnalazione.
///
/// [id] è l'identificativo tecnico (uid o leagueId): serve a chi riceve la
/// segnalazione per trovare il contenuto senza doverlo cercare per nome, ed è
/// la ragione per cui questa procedura è utile invece che cerimoniale.
class ReportTarget {
  const ReportTarget({
    required this.tipo,
    required this.id,
    required this.nomeVisibile,
  });

  final ReportTargetType tipo;
  final String id;
  final String nomeVisibile;
}

/// I motivi di segnalazione: **elenco chiuso, nessun campo libero**.
///
/// Un campo di testo libero sarebbe contenuto generato dagli utenti dentro uno
/// strumento nato per gestire contenuto generato dagli utenti: si creerebbe il
/// problema che si sta risolvendo. Con un elenco chiuso la segnalazione è
/// anche classificabile senza leggerla.
enum ReportReason {
  nomeOffensivo('Nome o squadra offensivi'),
  immagineInappropriata('Immagine inappropriata'),
  impersonificazione('Si spaccia per qualcun altro'),
  spam('Spam o pubblicità'),
  altro('Altro');

  const ReportReason(this.etichetta);

  final String etichetta;
}

/// Apre il foglio di segnalazione per [target].
///
/// **Perché prepara un'email invece di inviarla.** Una segnalazione che si
/// scrive su Firestore richiede una collezione e una regola, e le regole
/// vivono nella repo del backoffice: senza, la scrittura verrebbe negata e
/// l'utente vedrebbe un errore dopo aver fatto la cosa giusta. Qui la
/// segnalazione viene **composta per intero e messa negli appunti**, con
/// l'indirizzo di supporto pubblicato dall'app: parte davvero, dal client di
/// posta che la persona già usa, e non dipende da nulla che possa mancare.
///
/// Il blocco locale è offerto **nello stesso gesto**: chi segnala di solito
/// vuole anche smettere di vedere quel contenuto, e chiederglielo in due
/// momenti diversi significa che la seconda metà non la fa nessuno.
Future<void> showReportSheet(
  BuildContext context, {
  required ReportTarget target,
  DocumentiService? documenti,
}) async {
  final scelta = await showAppBottomSheet<ReportReason>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _FoglioMotivi(target: target),
  );
  if (scelta == null || !context.mounted) return;

  // Stesso ripiego del dialogo «Supporto»: una segnalazione che dice «mandala
  // al supporto» senza un indirizzo non parte.
  final email = await indirizzoSupporto(documenti ?? DocumentiService());
  if (!context.mounted) return;

  final testo = componiSegnalazione(target: target, motivo: scelta);
  final store = BlockedUsersScope.maybeOf(context);
  final puoBloccare =
      target.tipo == ReportTargetType.utente &&
      store != null &&
      !store.bloccato(target.id);

  var haBloccato = false;
  var haCopiato = false;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Segnalazione pronta'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              email.isEmpty
                  ? 'Copia il testo qui sotto e mandalo al supporto.'
                  : 'Copia il testo qui sotto e mandalo a $email.',
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            SelectableText(
              testo,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        if (puoBloccare)
          TextButton(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text: email.isEmpty ? testo : '$testo\n\nA: $email',
                ),
              );
              haCopiato = true;
              await store.blocca(target.id);
              haBloccato = true;
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Copia e blocca'),
          ),
        TextButton(
          onPressed: () {
            haCopiato = true;
            Clipboard.setData(
              ClipboardData(
                text: email.isEmpty ? testo : '$testo\n\nA: $email',
              ),
            );
            Navigator.of(dialogContext).pop();
          },
          child: const Text('Copia segnalazione'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Chiudi'),
        ),
      ],
    ),
  );

  if (!context.mounted || !haCopiato) return;
  showAppSnack(
    context,
    'Segnalazione pronta negli appunti.',
    kind: SnackKind.success,
    onUndo: haBloccato ? () => store!.sblocca(target.id) : null,
  );
}

/// Compone il testo della segnalazione. **Funzione pura**, per essere provata
/// senza montare niente: è il pezzo che deve restare corretto nel tempo,
/// perché è l'unica cosa che arriva davvero a chi modera.
String componiSegnalazione({
  required ReportTarget target,
  required ReportReason motivo,
}) {
  return [
    'Segnalazione FantaYouPong',
    'Tipo: ${target.tipo.etichetta}',
    'Nome visibile: ${target.nomeVisibile}',
    'Identificativo: ${target.id}',
    'Motivo: ${motivo.etichetta}',
    'Ambiente: $kFypEnv',
    'Build: $gitShaLabel',
  ].join('\n');
}

class _FoglioMotivi extends StatelessWidget {
  const _FoglioMotivi({required this.target});

  final ReportTarget target;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppLayout.pagePadding,
                0,
                AppLayout.pagePadding,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Segnala', style: testo.headlineMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Che cosa non va in «${target.nomeVisibile}»?',
                    style: testo.bodySmall,
                  ),
                ],
              ),
            ),
            for (final motivo in ReportReason.values)
              ListTile(
                title: Text(motivo.etichetta),
                onTap: () => Navigator.of(context).pop(motivo),
              ),
          ],
        ),
      ),
    );
  }
}
