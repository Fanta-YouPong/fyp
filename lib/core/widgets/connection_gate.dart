import 'package:flutter/material.dart';

import '../services/connectivity_notifier.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Blocca l'app quando Internet non è raggiungibile.
///
/// È un OVERLAY sopra il router, non una rotta, e la scelta è deliberata:
/// spingere una schermata offline nello stack avrebbe richiesto di gestire a
/// mano i loop di navigazione, le istanze duplicate quando la connessione
/// oscilla e il ripristino della pagina di partenza. Sovrapponendola, sotto
/// non cambia nulla — la rotta corrente, lo stato dei bloc e la sessione
/// restano dove sono — e al ritorno della linea l'utente si ritrova
/// esattamente dov'era.
///
/// Perché bloccare invece del solo banner che c'era prima: Firestore ha la
/// persistenza offline attiva di default, quindi senza rete le pagine si
/// popolano comunque dalla cache e sembrano funzionanti. Le letture passano,
/// le scritture restano in coda locale e le callable (salvataggio formazione,
/// mercato) falliscono soltanto allo scadere del timeout. L'utente vedeva dati
/// plausibili ma potenzialmente vecchi e scopriva il problema solo al momento
/// di salvare. Un banner discreto sopra una schermata che sembra viva non è
/// abbastanza.
class ConnectionGate extends StatefulWidget {
  const ConnectionGate({
    super.key,
    required this.notifier,
    required this.child,
  });

  final ConnectivityNotifier notifier;
  final Widget child;

  @override
  State<ConnectionGate> createState() => _ConnectionGateState();
}

class _ConnectionGateState extends State<ConnectionGate> {
  @override
  Widget build(BuildContext context) {
    return ConnectivityScope(
      notifier: widget.notifier,
      child: AnimatedBuilder(
        animation: widget.notifier,
        builder: (context, _) {
          return Stack(
            children: [
              widget.child,
              if (widget.notifier.deveBloccare)
                // Opaco e a schermo intero: sotto resta tutto montato, ma nulla
                // è raggiungibile né leggibile.
                Positioned.fill(
                  child: _SchermataOffline(
                    verificaInCorso:
                        widget.notifier.stato ==
                        StatoConnessione.verificaInCorso,
                    onRiprova: widget.notifier.verifica,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SchermataOffline extends StatelessWidget {
  const _SchermataOffline({
    required this.verificaInCorso,
    required this.onRiprova,
  });

  final bool verificaInCorso;
  final VoidCallback onRiprova;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.formMaxWidth,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    decoration: const BoxDecoration(
                      color: AppColors.brandBlueSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.wifi_off_rounded,
                      size: 48,
                      color: AppColors.brandBlue,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    'Nessuna connessione',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'FantaYouPong ha bisogno di Internet per mostrarti dati '
                    'aggiornati e salvare le tue scelte.\n\n'
                    'Controlla Wi-Fi o dati mobili: riprendiamo da dove eri '
                    'rimasto.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      // Durante la verifica il pulsante si disattiva ma la
                      // schermata resta: farla sparire e riapparire a ogni
                      // tentativo sarebbe uno sfarfallio.
                      onPressed: verificaInCorso ? null : onRiprova,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandBlue,
                        disabledBackgroundColor: AppColors.brandBlue,
                        minimumSize: const Size.fromHeight(
                          AppLayout.minTouchTarget,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                      ),
                      child: verificaInCorso
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Riprova',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'Il controllo è automatico: appena torni online questa '
                    'schermata sparisce da sola.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textDisabled,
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
