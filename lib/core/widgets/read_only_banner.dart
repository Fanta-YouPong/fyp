import 'package:flutter/material.dart';

import '../app_mode/app_mode_notifier.dart';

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

    return Material(
      color: const Color(0xFFB45309),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  msg,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
