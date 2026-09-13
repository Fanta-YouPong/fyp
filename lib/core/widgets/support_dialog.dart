import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../constants/legal_urls.dart';
import '../services/documenti_service.dart';

/// Il contatto di supporto, in un posto solo.
///
/// **Perché è condiviso.** Viveva dentro la pagina Profilo, cioè dentro una
/// schermata che chi è stato bloccato non può nemmeno aprire: la sola persona
/// che ha davvero bisogno di scrivere al supporto era l'unica a non avere il
/// modo di farlo. Un contatto raggiungibile è anche ciò che gli store
/// richiedono a un'app con contenuti scelti dagli utenti.
///
/// **Perché mostra l'indirizzo invece di aprire la posta.** Aprire un `mailto:`
/// richiederebbe `url_launcher`, una dipendenza in più e la dichiarazione
/// degli intent su Android, e il risultato dipenderebbe comunque da come è
/// configurato il dispositivo. Un indirizzo che si legge e si copia funziona
/// ovunque allo stesso modo.
/// L'indirizzo da mostrare: quello pubblicato su Firestore, altrimenti
/// [kEmailSupporto]. Una lettura fallita vale come assente: il ripiego esiste
/// proprio perché il dialogo non resti mai senza un contatto.
Future<String> indirizzoSupporto(DocumentiService documenti) async {
  try {
    final email = (await documenti.emailSupporto()).trim();
    return email.isEmpty ? kEmailSupporto : email;
  } catch (_) {
    return kEmailSupporto;
  }
}

Future<void> showSupportDialog(
  BuildContext context, {
  DocumentiService? documenti,
}) async {
  final email = await indirizzoSupporto(documenti ?? DocumentiService());
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Supporto'),
      content: email.isEmpty
          ? const Text('Il contatto di supporto non è ancora stato pubblicato.')
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Per segnalare un problema scrivi a:'),
                const SizedBox(height: 8),
                SelectableText(
                  email,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
      actions: [
        if (email.isNotEmpty)
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: email));
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Copia indirizzo'),
          ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Chiudi'),
        ),
      ],
    ),
  );
}
