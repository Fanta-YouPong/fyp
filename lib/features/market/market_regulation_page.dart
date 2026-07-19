import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'package:go_router/go_router.dart';

class MarketRegulationPage extends StatelessWidget {
  const MarketRegulationPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('Regolamento Fanta YouPong'),
        automaticallyImplyLeading: false,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Roster Creato con Successo!',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Prima di schierare la tua formazione per la prossima giornata, prenditi un momento per consultare le regole base del gioco:',
              style: TextStyle(
                fontSize: 15,
                color: AppColors.textPrimary,
              ), // FIX: black87 invece di black70
            ),
            const SizedBox(height: 24),
            Expanded(
              child: ListView(
                children: [
                  _buildRegulationTile(
                    context,
                    icon: Icons.gavel_rounded,
                    title: 'Validità della Formazione',
                    description:
                        'Puoi modificare e salvare il tuo schieramento fino a 15 minuti prima dell\'inizio del primo match ufficiale della giornata di campionato.',
                  ),
                  _buildRegulationTile(
                    context,
                    icon: Icons.sports_score_rounded,
                    title: 'Calcolo dei Punteggi',
                    description:
                        'I punteggi dei singoli atleti saranno calcolati sulla base delle vittorie/sconfitte reali e dei coefficienti legati alla loro categoria di appartenenza.',
                  ),
                  _buildRegulationTile(
                    context,
                    icon: Icons.loop_rounded,
                    title: 'Finestre di Trasferimento',
                    description:
                        'Una volta confermato il roster, eventuali cambi o sostituzioni strutturali saranno possibili solo durante le finestre di mercato dedicate.',
                  ),
                ],
              ),
            ),
            SafeArea(
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    backgroundColor: Theme.of(context).colorScheme.primary,
                  ),
                  onPressed: () {
                    // Chiudiamo la view a schermo intero (root navigator) e
                    // passiamo al tab "Squadra".
                    final router = GoRouter.of(context);
                    Navigator.of(context).pop();
                    router.go('/team');
                  },
                  child: const Text(
                    'ACCETTA E VAI ALLA FORMAZIONE',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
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
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: Theme.of(context).colorScheme.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color:
                        AppColors.textPrimary, // FIX: black87 invece di black80
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
