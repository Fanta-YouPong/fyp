import 'package:flutter/material.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/skeletons.dart';

/// La Home mentre il profilo sta arrivando.
///
/// Sostituisce uno spinner centrato a tutta pagina. Non è una questione di
/// gusto: quello spinner cancellava anche le parti che **non dipendono da
/// alcuna lettura** — la testata, la struttura della pagina, la posizione di
/// ogni blocco — e poi le faceva ricomparire tutte insieme, spostando il
/// contenuto sotto il dito di chi aveva già iniziato a scorrere.
///
/// ## La geometria è copiata, non somigliante
///
/// Uno scheletro che non combacia produce **esattamente il salto che esiste
/// per evitare**. Da qui tre vincoli, che vanno mantenuti insieme al file che
/// li rispecchia:
///
/// 1. la testata **è** una `PageHeader`, non una sua imitazione: la sua
///    altezza la decide la colonna del testo, non l'avatar, e ricostruirla a
///    mano sbagliava di 10 px;
/// 2. il corpo NON è dentro una `SafeArea`, perché il corpo vero non lo è;
/// 3. il corpo ha **sei posizioni**, come la colonna vera. Due sono vuote: in
///    regime normale (notifiche già attive, rosa completa) anche lì i widget
///    si riducono a nulla — ma `spacing` conta lo spazio comunque, quindi
///    ometterle sposterebbe tutto il resto in su di 24 px.
///
/// Lo scheletro è **fermo**, come tutti gli altri del progetto: la struttura
/// stabile dice già «sta arrivando contenuto qui», e un luccichio animato
/// costerebbe un'animazione continua su una schermata che per definizione è di
/// passaggio.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Vedi vincolo 1: la testata **è** una PageHeader, con gli stessi
        // parametri della Home vera. Ricostruirne la geometria a mano
        // significava inseguirne i numeri: il primo tentativo sbagliava di
        // 10 px, perché l'altezza la decide la colonna del testo e non
        // l'avatar. Riusando il componente il salto è impossibile per
        // costruzione, e non c'è alcun numero da tenere allineato.
        //
        // Il titolo è scritto per intero, e non è una svista: «Oggi» non
        // dipende da alcuna lettura, e ciò che è già certo si mostra subito.
        // Il nome della squadra, che invece è un dato, resta uno spazio —
        // occupa la sua riga senza affermare nulla.
        PageHeader(
          gap: 14,
          padding: const EdgeInsets.fromLTRB(AppLayout.pagePadding, 6, 6, 14),
          leading: const SkeletonBox(width: 52, height: 52, radius: 26),
          title: 'Oggi',
          subtitle: ' ',
          prominentSubtitle: true,
          trailing: const SkeletonBox(width: 40, height: 40, radius: 20),
        ),
        Expanded(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppLayout.pagePadding,
              AppSpacing.lg,
              AppLayout.pagePadding,
              AppSpacing.xl,
            ),
            child: ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: const [
                  // 1 · promemoria d'azione — vuoto in regime normale
                  SizedBox.shrink(),
                  // 2 · superficie di comando: il blocco più grande, e quello
                  // il cui arrivo si nota di più
                  SkeletonBox(height: 168, radius: AppRadius.lg),
                  // 3 · invito alle notifiche — vuoto una volta attivate
                  SizedBox.shrink(),
                  // 4 · coppia di metriche
                  Row(
                    spacing: AppSpacing.md,
                    children: [
                      Expanded(
                        child: SkeletonBox(height: 96, radius: AppRadius.lg),
                      ),
                      Expanded(
                        child: SkeletonBox(height: 96, radius: AppRadius.lg),
                      ),
                    ],
                  ),
                  // 5 · destinazione «Migliori giocatori»
                  SkeletonBox(height: 76, radius: AppRadius.lg),
                  // 6 · sezione pagelle
                  SkeletonBox(height: 132, radius: AppRadius.lg),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
