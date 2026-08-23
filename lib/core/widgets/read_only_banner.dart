import 'package:flutter/material.dart';

import '../app_mode/app_mode_notifier.dart';
import '../theme/app_colors.dart';
import 'global_strip.dart';

/// Striscia globale mostrata quando l'app è in `readOnly`: comunica che le
/// modifiche sono temporaneamente sospese. Montata nella shell sopra il
/// contenuto dei tab; la visibilità la decide il chiamante
/// (`appInSolaLettura`), qui si rende solo il messaggio (dal notifier, con un
/// default). La SICUREZZA reale resta server-side: questo è UX.
class ReadOnlyBanner extends StatelessWidget {
  const ReadOnlyBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final appMode = AppModeScope.maybeOf(context);
    final msg = (appMode?.messaggio?.isNotEmpty ?? false)
        ? appMode!.messaggio!
        : 'Sola lettura: le modifiche sono temporaneamente sospese.';

    return GlobalStrip(
      icon: Icons.lock_outline_rounded,
      message: msg,
      tone: AppColors.warning,
    );
  }
}
