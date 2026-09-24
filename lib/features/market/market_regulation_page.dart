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
                  // #105: questi testi devono dire ciò che il motore
                  // calcola. La deadline è quella esplicita del calendario
                  // (CF-001 §2), mostrata in app per ogni giornata:
                  // `finestraSchieramento()` ricade su un anticipo fisso solo
                  // quando il calendario non la indica, quindi nessuna durata
                  // va scritta qui come regola.
                  _buildRegulationTile(
                    context,
                    icon: Icons.gavel_rounded,
                    title: 'Deadline della formazione',
                    description:
                        'Puoi modificare e salvare la formazione fino alla '
                        'deadline della giornata, che trovi indicata '
                        'nell\'app. Superata la deadline, la formazione di '
                        'quella giornata non si modifica più.',
                  ),
                  // Regolamento 2026/27 §9, GOV-005 §10: il coefficiente è
                  // del campionato in cui si gioca, non della categoria.
                  _buildRegulationTile(
                    context,
                    icon: Icons.sports_score_rounded,
                    title: 'Calcolo dei Punteggi',
                    description:
                        'Il voto di ogni atleta dipende dai suoi risultati '
                        'reali nei campionati a squadre: bonus e malus sono '
                        'pesati con il coefficiente del campionato in cui si '
                        'gioca la gara.',
                  ),
                  // Regolamento 2026/27 §2: in stagione c'è UNA finestra di
                  // riparazione. Finché il mercato è aperto la rosa
                  // confermata resta modificabile (modalità modifica del
                  // Mercato).
                  _buildRegulationTile(
                    context,
                    icon: Icons.loop_rounded,
                    title: 'Mercato di riparazione',
                    description:
                        'Finché il mercato è aperto puoi ancora modificare la '
                        'rosa. Durante la stagione è prevista una finestra di '
                        'mercato di riparazione: date e modalità saranno '
                        'comunicate prima dell\'apertura.',
                  ),
                  Text(
                    'Il regolamento completo è nel Profilo, alla voce '
                    'Regolamento.',
                    style: Theme.of(context).textTheme.bodyMedium,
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
