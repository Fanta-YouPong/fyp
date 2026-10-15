import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/stato_beta.dart';
import '../../../core/widgets/finestra_builder.dart';
import '../reminder_selector.dart';
import 'completa_rosa_card.dart';

/// Formazione salvata, nella forma in cui la restituisce il servizio.
typedef FormazioneSalvata = ({List<String> titolari, List<String> panchina});

/// Se la formazione salvata è completa: 11 titolari e 5 in panchina. `null`
/// finché non è arrivato nulla, perché il dubbio non genera avvisi.
bool? formazioneCompleta(FormazioneSalvata? formazione, {required bool nota}) {
  if (!nota) return null;
  if (formazione == null) return false; // il documento può non esistere
  return formazione.titolari.length == FypRules.totalTitolari &&
      formazione.panchina.length == FypRules.maxPanchina;
}

/// **L'unico** promemoria d'azione della Home: completare la rosa.
///
/// Chi decide se mostrarlo è [scegliPromemoria], una funzione pura: qui c'è
/// solo il disegno. Dall'audit UI del 15/10/2026 (intervento 4) l'invito non è
/// più un riquadro giallo «Ultima possibilità» ma la superficie di comando
/// della Home, [CompletaRosaCard]: in quel caso [HomeDashboard] fa scendere
/// la prossima giornata a striscia.
///
/// L'altro promemoria, «Formazione da schierare», non c'è più come avviso: lo
/// stato della formazione (pronta, incompleta) sta nella card della prossima
/// giornata, in testa alla Home (intervento 9), e un secondo invito sotto di
/// lei diceva la stessa cosa due volte.
class HomeReminder extends StatelessWidget {
  const HomeReminder({
    super.key,
    required this.onboardingVisto,
    required this.rosaCompletata,
    required this.acquistati,
    required this.mercatoAperto,
    this.crediti,
    this.giornateStream,
    this.statoBetaStream,
  });

  final bool onboardingVisto;
  final bool rosaCompletata;

  /// Atleti già in rosa.
  final int acquistati;

  /// Crediti residui, se noti.
  final int? crediti;

  /// Tri-stato, come in [scegliPromemoria]: `null` = non ancora saputo.
  final bool? mercatoAperto;

  /// Passati a [FinestraBuilder], che senza di essi legge da Firestore.
  final Stream<List<FantagiornataModel>>? giornateStream;
  final Stream<StatoBeta>? statoBetaStream;

  /// Se la Home mostra l'invito alla rosa: in quel caso la superficie di
  /// comando è sua.
  static bool mostraRosa({
    required bool onboardingVisto,
    required bool rosaCompletata,
  }) =>
      scegliPromemoria(
        onboardingVisto: onboardingVisto,
        rosaCompletata: rosaCompletata,
        mancantiRosa: 0,
        mercatoAperto: null,
        finestraAperta: false,
        formazioneCompleta: null,
      )?.tipo ==
      TipoPromemoria.rosaIncompleta;

  @override
  Widget build(BuildContext context) {
    if (!mostraRosa(
      onboardingVisto: onboardingVisto,
      rosaCompletata: rosaCompletata,
    )) {
      return const SizedBox.shrink();
    }
    // La finestra serve solo alla frase sulla scadenza: finché non è nota la
    // card c'è comunque, senza quella frase.
    return FinestraBuilder(
      giornateStream: giornateStream,
      statoBetaStream: statoBetaStream,
      builder: (context, finestra) => CompletaRosaCard(
        acquistati: acquistati,
        crediti: crediti,
        finestra: finestra,
        mercatoAperto: mercatoAperto,
        onVaiAlMercato: () => context.go('/market'),
      ),
    );
  }
}
