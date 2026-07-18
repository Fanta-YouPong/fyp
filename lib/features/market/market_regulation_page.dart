import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';

/// Regole base del gioco, mostrate dopo la prima conferma della rosa e
/// raggiungibili dal Profilo.
class MarketRegulationPage extends StatelessWidget {
  /// `true` quando la pagina è aperta dal flusso post-conferma rosa:
  /// niente back automatico e CTA verso la formazione.
  final bool fromMarketFlow;

  const MarketRegulationPage({super.key, this.fromMarketFlow = true});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Regolamento'),
        automaticallyImplyLeading: !fromMarketFlow,
      ),
      body: ContentWidth(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (fromMarketFlow) ...[
                Text(
                  'Rosa creata!',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Prima di schierare la formazione, prenditi un momento per '
                  'le regole base del gioco:',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
              Expanded(
                child: ListView(
                  children: [
                    _buildRegulationTile(
                      context,
                      icon: Icons.gavel_rounded,
                      title: 'Validità della formazione',
                      description:
                          'Puoi modificare e salvare il tuo schieramento fino a '
                          '15 minuti prima dell\'inizio del primo match ufficiale '
                          'della giornata di campionato.',
                    ),
                    _buildRegulationTile(
                      context,
                      icon: Icons.sports_score_rounded,
                      title: 'Calcolo dei punteggi',
                      description:
                          'I punteggi dei singoli atleti saranno calcolati sulla '
                          'base delle vittorie e sconfitte reali e dei coefficienti '
                          'legati alla loro categoria di appartenenza.',
                    ),
                    _buildRegulationTile(
                      context,
                      icon: Icons.loop_rounded,
                      title: 'Finestre di trasferimento',
                      description:
                          'Una volta confermata la rosa, eventuali cambi o '
                          'sostituzioni strutturali saranno possibili solo durante '
                          'le finestre di mercato dedicate.',
                    ),
                  ],
                ),
              ),
              if (fromMarketFlow)
                SafeArea(
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 52),
                      ),
                      onPressed: () {
                        // Chiudiamo la view a schermo intero (root navigator) e
                        // passiamo al tab "Squadra".
                        final router = GoRouter.of(context);
                        Navigator.of(context).pop();
                        router.go('/team');
                      },
                      child: const Text('Vai alla formazione'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRegulationTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.brandBlueSoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(icon, color: AppColors.brandDark, size: 24),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(description, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
