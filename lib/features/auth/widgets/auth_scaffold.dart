import 'package:flutter/material.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/status_banner.dart';
import '../../../core/widgets/support_dialog.dart';

/// Impalcatura condivisa delle pagine di autenticazione: logo, titolo,
/// sottotitolo, card del form (max width da form) ed eventuale footer.
/// Un solo posto per lo stile auth = tre pagine sempre coerenti.
class AuthScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> formChildren;
  final Widget? footer;
  final bool showBack;
  final bool showPublicSupport;

  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.formChildren,
    this.footer,
    this.showBack = false,
    this.showPublicSupport = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // SUPERFICIE BIANCA, non il fondo pagina.
      //
      // Nel design l'accesso e' una pagina bianca su cui i campi stanno
      // direttamente: qui il form viveva dentro una card bianca appoggiata sul
      // fondo grigio, cioe' una card che conteneva l'intera schermata. Una
      // card serve a separare un blocco dagli altri, e qui non ci sono altri
      // blocchi da cui separarsi.
      backgroundColor: AppColors.surface,
      appBar: showBack
          ? AppBar(backgroundColor: AppColors.surface, shape: const Border())
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppLayout.pagePadding,
              vertical: AppSpacing.xl,
            ),
            child: ContentWidth(
              maxWidth: AppLayout.formMaxWidth,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    'assets/logo.png',
                    height: 116,
                    errorBuilder: (context, error, stackTrace) => const Icon(
                      Icons.sports_tennis_rounded,
                      size: 116,
                      color: AppColors.brandDark,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    // Slot `display` (40/800, tracking negativo): il titolo
                    // dell'accesso e' il piu' grande dell'app, ed era in
                    // `headline` come un titolo di pagina qualunque.
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: formChildren,
                  ),
                  if (footer != null) ...[
                    const SizedBox(height: AppSpacing.xl),
                    footer!,
                  ],
                  if (showPublicSupport)
                    Align(
                      child: TextButton.icon(
                        onPressed: () =>
                            showSupportDialog(context, emailPubblica: true),
                        icon: const Icon(Icons.help_outline),
                        label: const Text('Assistenza'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Banner di errore inline del form auth (contrasto AA, icona + testo).
class AuthErrorBanner extends StatelessWidget {
  final String message;

  const AuthErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    // Avviso CONDIVISO: era un riquadro costruito a mano, con il bordo
    // derivato per alpha e il testo scritto con la TINTA d'errore — che su
    // `errorSoft` misura 4.12:1, sotto la soglia AA del testo. `StatusBanner`
    // scrive con l'inchiostro.
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: StatusBanner(kind: StatusKind.error, message: message),
    );
  }
}
