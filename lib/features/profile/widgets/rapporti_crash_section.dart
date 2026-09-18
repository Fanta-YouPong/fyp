import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../core/diagnostics/crash_reporting.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/settings_group.dart';

/// Il testo sotto l'interruttore, in una costante: le prove lo leggono.
///
/// Dice tre cose e nessuna di più: a cosa serve, cosa NON contiene, dove vale.
/// Il «cosa non contiene» è la parte che decide se una persona lo lascia
/// acceso — ed è anche verificabile: l'app non lega i rapporti all'account
/// (`crash_reporting.dart`).
///
/// ── PERCHE' NON DICE PIU' SOLO «SI BLOCCA» ──────────────────────────────────
///
/// Dal #50 l'app manda anche quando NON si blocca: quando un dato ricevuto
/// dal server ha una forma inattesa, lo sostituisce con un valore
/// predefinito e segnala il degrado, che altrimenti resterebbe invisibile.
/// È una registrazione propria dell'app, e questo testo è la descrizione del
/// trattamento su cui si regge l'interruttore: se descrive meno di quello che
/// succede, l'interruttore poggia su una promessa falsa. La promessa che
/// invece resta vera — e che è quella che conta per chi legge — è la seconda
/// frase: la segnalazione porta il punto del programma e il tipo del dato,
/// mai il valore.
const String kRapportiCrashSpiegazione =
    "Se l'app si blocca, o se riceve un dato che non riesce a leggere, ci "
    "manda una descrizione tecnica del problema per aiutarci a correggerlo. "
    'Non contiene il tuo nome, la tua email né quello che hai scritto. '
    'Vale per questo telefono.';

/// La sezione «Diagnostica» del Profilo: l'interruttore dei rapporti di crash.
///
/// ── PERCHE' ESISTE ──────────────────────────────────────────────────────────
///
/// Crashlytics raccoglie in beta e in produzione sul legittimo interesse di
/// correggere l'app (#49). Il legittimo interesse porta con sé il diritto di
/// opporsi, e l'informativa dell'app ammetteva che oggi non si poteva
/// esercitare su un singolo telefono. Questo interruttore è quel modo.
///
/// ── PERCHE' NON DIPENDE DAL PROFILO CARICATO ────────────────────────────────
///
/// A differenza delle notifiche, la scelta vive sul dispositivo e non su
/// `users/{uid}`: si mostra anche prima che il profilo arrivi, e non serve un
/// uid per salvarla.
///
/// ── L'OTTIMISMO, E IL SUO ROVESCIO ──────────────────────────────────────────
///
/// Lo switch si sposta subito al tocco. Se il salvataggio fallisce torna dove
/// era e lo dice: uno switch che mostra «Spenti» mentre la preferenza è
/// rimasta «accesi» sarebbe la bugia peggiore possibile, proprio su questa
/// voce.
class RapportiCrashSection extends StatefulWidget {
  const RapportiCrashSection({super.key, this.controllo, this.web = kIsWeb});

  /// Iniettabile per le prove; in produzione quello predefinito.
  final ControlloRapportiCrash? controllo;

  /// Su web Crashlytics non esiste, e un interruttore che non spegne niente
  /// non va mostrato.
  final bool web;

  @override
  State<RapportiCrashSection> createState() => _RapportiCrashSectionState();
}

class _RapportiCrashSectionState extends State<RapportiCrashSection> {
  late final ControlloRapportiCrash _controllo =
      widget.controllo ?? const ControlloRapportiCrashPredefinito();

  /// `null` finché la preferenza non è letta: lo switch resta disabilitato
  /// invece di mostrare un valore inventato.
  bool? _attivi;
  bool _inCorso = false;

  @override
  void initState() {
    super.initState();
    if (!widget.web) _carica();
  }

  Future<void> _carica() async {
    try {
      final attivi = await _controllo.attivi();
      if (mounted) setState(() => _attivi = attivi);
    } catch (_) {
      // Resta `null`: switch disabilitato. Meglio non poter toccare che
      // toccare un valore di cui non si conosce lo stato.
    }
  }

  Future<void> _cambia(bool attivi) async {
    final prima = _attivi;
    setState(() {
      _attivi = attivi;
      _inCorso = true;
    });
    try {
      await _controllo.imposta(attivi);
    } catch (_) {
      if (!mounted) return;
      setState(() => _attivi = prima);
      showAppSnack(
        context,
        'Non siamo riusciti a salvare la scelta. Riprova.',
        kind: SnackKind.error,
      );
    } finally {
      if (mounted) setState(() => _inCorso = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.web) return const SizedBox.shrink();
    final attivi = _attivi;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Diagnostica'),
        SettingsGroup(
          children: [
            SettingsRow(
              icon: Icons.bug_report_outlined,
              label: 'Rapporti sui crash',
              value: attivi == null ? null : (attivi ? 'Attivi' : 'Spenti'),
              // Colori dal tema, non da `AppColors`: il debito dei riferimenti
              // diretti e' congelato (CLAUDE.md), e uno switch non ha motivo di
              // discostarsi da quello che il tema gia' decide.
              trailing: Switch(
                value: attivi ?? false,
                onChanged: attivi == null || _inCorso ? null : _cambia,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Text(
            kRapportiCrashSpiegazione,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
