import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/fyp_rules.dart';
import '../../core/layout/responsive.dart';
import '../../core/router/auth_notifier.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/widgets/app_snackbar.dart';

/// Benvenuto post-registrazione: le 3 regole base e la scelta se iniziare
/// subito il mercato. Superficie navy di brand, coerente con le card dati.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  bool _isLoading = false;

  Future<void> _completeOnboarding(bool goToMarket) async {
    setState(() => _isLoading = true);

    // Cattura PRIMA del gap async (MAI BuildContext attraverso gap async).
    // GoRouter è di proprietà di _FantaYouPongAppState → vive per tutta la
    // sessione, indipendente dal ciclo di vita di questo widget.
    final auth = AuthScope.of(context);
    final router = GoRouter.of(context);
    final service = AuthServiceScope.of(context);

    try {
      // La scrittura del flag vive nel servizio (niente Firestore nella UI).
      await service.markOnboardingSeen();

      // Aggiorna il notifier (sincrono): needsOnboarding = false da subito.
      // Il redirect valuta la nuova destinazione vedendo già il flag a true
      // → nessun loop verso /onboarding.
      auth.markOnboardingSeen();
      router.go(goToMarket ? '/market' : '/home');
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        showAppSnack(context, friendlyError(e), kind: SnackKind.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.brandDark,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                // La colonna è ALMENO alta quanto lo schermo: gli Spacer
                // distribuiscono lo spazio reale disponibile.
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Center(
                    child: ContentWidth(
                      maxWidth: AppLayout.formMaxWidth,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                          vertical: AppSpacing.lg,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Spacer(flex: 2),
                            Image.asset(
                              'assets/logo.png',
                              height: 64,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(
                                    Icons.sports_tennis_rounded,
                                    size: 64,
                                    color: Colors.white,
                                  ),
                            ),
                            const Spacer(flex: 1),
                            const Text(
                              'Benvenuto in\nFantaYouPong',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Il tuo club è stato fondato. Prima di schierare '
                              'la formazione, costruisci la tua rosa.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 15,
                                height: 1.4,
                              ),
                            ),
                            const Spacer(flex: 2),
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.lg,
                                ),
                              ),
                              child: Column(
                                children: [
                                  _buildRule(
                                    Icons.account_balance_wallet_rounded,
                                    'Hai ${FypRules.maxBudget} Fantapalline',
                                    'Gestisci il budget con attenzione.',
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  _buildRule(
                                    Icons.groups_rounded,
                                    'Scegli ${FypRules.totalRosterSize} giocatori',
                                    'Rispetta i limiti per categoria.',
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  _buildRule(
                                    Icons.calendar_month_rounded,
                                    'Schiera ${FypRules.totalTitolari} titolari',
                                    'A ogni giornata, prima del blocco.',
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(flex: 3),
                            if (_isLoading)
                              const Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: AppSpacing.xl,
                                ),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            else ...[
                              FilledButton(
                                onPressed: () => _completeOnboarding(true),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppColors.brandDark,
                                  minimumSize: const Size(double.infinity, 52),
                                ),
                                child: const Text('Inizia il mercato'),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              TextButton(
                                onPressed: () => _completeOnboarding(false),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                                child: const Text('Lo faccio più tardi'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildRule(IconData icon, String title, String desc) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: const BoxDecoration(
            color: AppColors.brandBlueSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: AppColors.brandDark),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(desc, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
