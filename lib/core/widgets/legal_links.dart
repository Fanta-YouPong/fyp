import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/legal_urls.dart';

/// Apre un indirizzo nel browser di sistema.
///
/// `LaunchMode.externalApplication` e non la vista in-app: questi sono
/// documenti legali, e chi li legge deve poter vedere la barra degli indirizzi
/// con il dominio vero. Una pagina legale dentro una WebView senza URL e' una
/// pagina di cui l'utente deve fidarsi sulla parola.
///
/// NON usa `canLaunchUrl`: per http/https la risposta su Android dipende dai
/// `<queries>` del manifest e darebbe `false` per un motivo che non ha niente
/// a che vedere con la raggiungibilita' del sito. Si tenta e, se non si apre,
/// lo si dice.
Future<bool> apriIndirizzo(String url) async {
  try {
    return await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    return false;
  }
}

/// Funzione che apre un indirizzo. Iniettabile: i widget test non aprono
/// browser, e senza questo aggancio l'unica cosa verificabile sarebbe la
/// presenza del testo.
typedef ApriIndirizzo = Future<bool> Function(String url);

/// IL RICHIAMO AL CONSENSO, prima di un'azione che lo presuppone (#54).
///
/// Chi arriva qui ha gia' accettato Termini e Privacy sul sito, al momento
/// dell'iscrizione: il consenso versionato e' registrato la' (`paidClaims.legal`),
/// e questa non e' una seconda accettazione. E' il RICHIAMO — la frase che
/// dice all'utente che cosa ha accettato e dove lo puo' rileggere, prima di
/// premere il pulsante che completa l'ingresso.
///
/// Per questo NON c'e' una casella da spuntare. Una casella affermerebbe che
/// il consenso si sta raccogliendo qui, e sarebbe falso: il consenso vive nel
/// verbale del sito, con la sua versione e la sua data. Una seconda
/// accettazione senza versione, raccolta in un punto diverso, non aggiunge
/// tutela — aggiunge un secondo posto in cui cercare quando qualcuno chiede
/// «cosa ha accettato questo utente, e quando».
class RichiamoConsenso extends StatelessWidget {
  const RichiamoConsenso({super.key, this.apri = apriIndirizzo});

  final ApriIndirizzo apri;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final base = tema.textTheme.bodySmall?.copyWith(
      color: tema.colorScheme.onSurfaceVariant,
    );
    final link = base?.copyWith(
      color: tema.colorScheme.primary,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: tema.colorScheme.primary,
    );

    return Text.rich(
      TextSpan(
        style: base,
        children: [
          const TextSpan(text: 'Continuando confermi i '),
          _span(context, 'Termini di servizio', kUrlTermini, link),
          const TextSpan(text: ' e l\''),
          _span(context, 'Informativa privacy', kUrlPrivacy, link),
          const TextSpan(text: ' che hai accettato sul sito.'),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }

  InlineSpan _span(
    BuildContext context,
    String etichetta,
    String url,
    TextStyle? stile,
  ) => TextSpan(
    text: etichetta,
    style: stile,
    // `semanticsLabel` dice che e' un collegamento: il testo da solo, per uno
    // screen reader, e' indistinguibile dal resto della frase.
    semanticsLabel: '$etichetta, apre il sito',
    recognizer: TapGestureRecognizer()
      ..onTap = () async {
        final messenger = ScaffoldMessenger.maybeOf(context);
        final aperto = await apri(url);
        if (aperto) return;
        // Non si apre: si dice l'indirizzo, cosi' resta trascrivibile a mano.
        // Tacere lascerebbe l'utente a premere un testo che non fa niente.
        messenger?.showSnackBar(SnackBar(content: Text('Apri $url')));
      },
  );
}

/// Il rimando all'ORIGINALE di un documento letto dentro l'app.
///
/// I testi in `config/documenti` sono una copia di servizio; la versione
/// pubblicata vive sul sito. Questo bottone dice dove, e insieme al numero di
/// versione mostrato in testa rende una divergenza fra le due fonti visibile
/// invece che silenziosa.
class ApriSulSito extends StatelessWidget {
  const ApriSulSito({super.key, required this.url, this.apri = apriIndirizzo});

  final String url;
  final ApriIndirizzo apri;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () async {
      final messenger = ScaffoldMessenger.maybeOf(context);
      final aperto = await apri(url);
      if (aperto) return;
      messenger?.showSnackBar(SnackBar(content: Text('Apri $url')));
    },
    icon: const Icon(Icons.open_in_new_rounded, size: 18),
    label: const Text('Apri la versione pubblicata sul sito'),
  );
}
