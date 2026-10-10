import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../models/rimossi_dalla_rosa.dart';
import '../services/avviso_rimossi_store.dart';

/// Mostra l'avviso sugli atleti tolti dalla formazione (#126), una volta sola
/// per evento su questo dispositivo.
///
/// Restituisce `true` se l'utente sceglie di completare la formazione: è il
/// chiamante a portarlo nell'editor, perché è lui a sapere dov'è.
///
/// Il «già visto» si segna appena prima di aprire il dialog, e solo se la
/// pagina c'è ancora: un avviso mai mostrato non deve risultare visto, uno
/// mostrato non deve ripresentarsi qualunque cosa l'utente faccia dopo. Un
/// `shared_preferences` che non risponde non blocca nulla: al peggio l'avviso
/// si ripete.
Future<bool> mostraAvvisoRimossiSeNuovo(
  BuildContext context, {
  required String uid,
  required AvvisoRimossi avviso,
  required bool puoiCompletare,
  AvvisoRimossiStore store = const SharedPrefsAvvisoRimossiStore(),
}) async {
  try {
    if (await store.giaVisto(uid, avviso.chiave)) return false;
  } catch (_) {
    // Si mostra comunque: meglio un avviso ripetuto che uno perso.
  }
  if (!context.mounted) return false;
  try {
    await store.segnaVisto(uid, avviso.chiave);
  } catch (_) {
    // Vedi sopra.
  }
  if (!context.mounted) return false;
  final scelta = await showDialog<bool>(
    context: context,
    builder: (_) =>
        AvvisoRimossiDialog(avviso: avviso, puoiCompletare: puoiCompletare),
  );
  return scelta ?? false;
}

/// «Formazione aggiornata»: chi è stato tolto, da dove, e perché.
///
/// I nomi sono divisi fra titolari e panchina perché pesano in modo diverso:
/// un titolare mancante lascia un buco che conta in classifica, un panchinaro
/// mancante accorcia solo la catena dei subentri.
class AvvisoRimossiDialog extends StatelessWidget {
  const AvvisoRimossiDialog({
    super.key,
    required this.avviso,
    required this.puoiCompletare,
  });

  final AvvisoRimossi avviso;

  /// Falso a finestra di schieramento chiusa: l'editor non si apre, e il
  /// pulsante non deve prometterlo.
  final bool puoiCompletare;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final uno = avviso.totale == 1;
    return AlertDialog(
      title: const Text('Formazione aggiornata'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              uno
                  ? 'Questo atleta non è più nella tua rosa, quindi è stato '
                        'tolto dalla formazione.'
                  : 'Questi atleti non sono più nella tua rosa, quindi sono '
                        'stati tolti dalla formazione.',
            ),
            if (avviso.titolari.isNotEmpty)
              _Sezione(titolo: 'Titolari', nomi: avviso.titolari),
            if (avviso.panchina.isNotEmpty)
              _Sezione(titolo: 'Panchina', nomi: avviso.panchina),
            const SizedBox(height: AppSpacing.md),
            Text(
              puoiCompletare
                  ? 'Scegli chi schierare al ${uno ? 'suo' : 'loro'} posto '
                        'prima della scadenza.'
                  : 'Potrai completare la formazione quando si riaprirà la '
                        'finestra di schieramento.',
              style: testo.bodySmall,
            ),
          ],
        ),
      ),
      actions: puoiCompletare
          ? [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Più tardi'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Completa la formazione'),
              ),
            ]
          : [
              FilledButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Ho capito'),
              ),
            ],
    );
  }
}

class _Sezione extends StatelessWidget {
  const _Sezione({required this.titolo, required this.nomi});

  final String titolo;
  final List<String> nomi;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titolo, style: tema.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          for (final nome in nomi)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(
                    Icons.person_remove_rounded,
                    size: 18,
                    color: tema.colorScheme.error,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(nome)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
