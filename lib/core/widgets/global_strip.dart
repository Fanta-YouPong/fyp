import 'package:flutter/material.dart';

import 'avviso_chiudibile.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// **Striscia globale**: sessione scaduta, sola lettura, regole disallineate.
///
/// Il design system **non copre questo pattern** e lo dichiara apertamente: il
/// suo `Banner` è un avviso *contestuale*, che sta nel flusso accanto a ciò che
/// descrive, e non è questo. Le tre strisce esistevano già nel repo, ognuna con
/// il proprio esadecimale scritto a mano — `0xFFB45309`, `0xFFB91C1C` — e la
/// propria misura di testo.
///
/// Questo componente **non inventa un pattern nuovo**: raccoglie quello che
/// c'era già in una forma sola e lo aggancia ai token. Sta sopra tutto perché
/// riguarda tutta l'app, occupa poco perché non è il contenuto, e usa lo slot
/// dell'**etichetta tecnica** perché è un dato di sistema, non prosa.
class GlobalStrip extends StatelessWidget {
  const GlobalStrip({
    super.key,
    required this.icon,
    required this.message,
    required this.tone,
  });

  // Anche la striscia ha la sua X (regola del titolare, 14/10/2026: ogni
  // avviso si chiude). Si riapre se cambia il messaggio o se la condizione
  // che la mostra cessa e poi torna.

  final IconData icon;
  final String message;

  /// Tinta piena della striscia. Usare i token semantici: `AppColors.warning`
  /// per la sola lettura, `AppColors.error` per la sessione scaduta.
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return AvvisoChiudibile(
      contenuto: message,
      builder: (context, chiudi) => _striscia(chiudi),
    );
  }

  Widget _striscia(VoidCallback chiudi) {
    return Material(
      color: tone,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: AppTypography.technical.copyWith(
                    color: Colors.white,
                    // Il tracking largo dell'etichetta tecnica serve alle
                    // sigle, non a una frase: qui resta il peso e il corpo, e
                    // il tracking torna a zero perché la riga è prosa breve.
                    letterSpacing: 0,
                    fontSize: 12.5,
                  ),
                ),
              ),
              ChiudiAvvisoButton(color: Colors.white, onPressed: chiudi),
            ],
          ),
        ),
      ),
    );
  }
}
