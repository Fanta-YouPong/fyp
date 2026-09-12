import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// L'elenco dei requisiti della password che si spunta mentre si digita.
///
/// ── PERCHE' NON BASTAVA LA FRASE SOTTO IL CAMPO ─────────────────────────────
///
/// Perche' una frase si legge una volta e poi sparisce dall'attenzione:
/// l'utente scrive, preme «Salva la password», e scopre solo allora quale
/// delle quattro regole non aveva rispettato — il rifiuto del server non dice
/// QUALE manca, dice che la password non va bene. Con l'elenco davanti, il
/// tentativo sbagliato non parte nemmeno.
///
/// ── COME SI TIENE ALLINEATO ─────────────────────────────────────────────────
///
/// Non conosce nessuna regola: le prende da [kRequisitiPassword], la stessa
/// lista da cui esce la frase e su cui il cubit decide se lasciar partire la
/// richiesta. Aggiungerne una la fa comparire qui da se'.
///
/// ── PERCHE' ASCOLTA IL CONTROLLER ───────────────────────────────────────────
///
/// `CustomTextField` non espone `onChanged`, e aggiungerglielo per questo
/// avrebbe toccato ogni form dell'app. Il controller e' gia' condiviso fra il
/// campo e la schermata: ascoltarlo e' la stessa informazione senza toccare
/// niente d'altro.
class RequisitiPassword extends StatelessWidget {
  const RequisitiPassword({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, valore, _) {
        final password = valore.text;
        // A campo vuoto nessuna regola e' «mancante»: sono tutte ancora da
        // fare, e dipingerle di rosso accoglierebbe l'utente con quattro
        // errori che non ha ancora commesso.
        final vuoto = password.isEmpty;
        return Semantics(
          container: true,
          label: 'Requisiti della password',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final requisito in kRequisitiPassword)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: _Riga(
                    etichetta: requisito.etichetta,
                    soddisfatto: requisito.soddisfattoDa(password),
                    neutro: vuoto,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Riga extends StatelessWidget {
  const _Riga({
    required this.etichetta,
    required this.soddisfatto,
    required this.neutro,
  });

  final String etichetta;
  final bool soddisfatto;
  final bool neutro;

  @override
  Widget build(BuildContext context) {
    final colore = neutro
        ? AppColors.textTertiary
        : (soddisfatto ? AppColors.successInk : AppColors.textSecondary);
    final icona = neutro
        ? Icons.radio_button_unchecked
        : (soddisfatto ? Icons.check_circle : Icons.radio_button_unchecked);

    return Semantics(
      // Il colore da solo non basta: chi non lo distingue deve sentirlo dire.
      label: '$etichetta: ${soddisfatto ? 'soddisfatto' : 'mancante'}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icona, size: 16, color: colore),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              etichetta,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colore,
                fontWeight: soddisfatto && !neutro
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
