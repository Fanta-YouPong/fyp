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
/// **Perché mostra l'indirizzo invece di aprire la posta.** `url_launcher` è
/// nel frattempo entrato fra le dipendenze — lo richiede il muro
/// dell'aggiornamento obbligatorio, dove il pulsante è l'unica via d'uscita —
/// quindi l'argomento della dipendenza in più non vale più. Vale invece
/// l'altro, ed è quello che decide: un `mailto:` si apre solo se il
/// dispositivo ha un client di posta configurato, e su un telefono che non ce
/// l'ha il pulsante non farebbe nulla. Un indirizzo che si legge e si copia
/// funziona ovunque allo stesso modo — ed è per questo che il muro
/// dell'aggiornamento, dove l'apertura può fallire, ricade proprio qui.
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
  bool emailPubblica = false,
}) async {
  final email = emailPubblica
      ? kEmailSupporto
      : await indirizzoSupporto(documenti ?? DocumentiService());
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Supporto'),
      scrollable: true,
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
