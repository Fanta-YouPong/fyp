import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'fascia_badge.dart';
import 'player_avatar_circle.dart';
import 'skeleton_box.dart';

/// Stato di una riga atleta.
enum PlayerRowState {
  /// Selezionabile e non scelto.
  normale,

  /// Già scelto / già in rosa.
  scelto,

  /// Non selezionabile. **Porta sempre un [PlayerRowCard.reason]**: un divieto
  /// muto è un difetto, non uno stile.
  bloccato,
}

/// **Riga atleta** — il componente più frequente del sistema.
///
/// Il segno che la distingue è il **dorso di categoria**: il bordo sinistro di
/// 3px colorato con la tinta della categoria. È il dispositivo visivo più
/// riconoscibile del redesign e vale solo qui, nello slot di pagella e nella
/// card di slot mancante: non è un accento da appoggiare a una card qualsiasi.
///
/// Perché il dorso è un figlio e non un `Border` non uniforme: `BoxDecoration`
/// vieta un bordo di spessori diversi insieme a `borderRadius`, e un dorso
/// squadrato dentro una card arrotondata si vede. Qui la riga ha il suo bordo
/// uniforme da 1px e il dorso è una striscia dentro il ritaglio, che segue la
/// curvatura come fa il `border-left` del design.
///
/// [trailing] è lo slot delle azioni a destra: pastiglia del voto, spunta,
/// icona di divieto, bottoni. La riga non decide cosa ci va.
class PlayerRowCard extends StatelessWidget {
  const PlayerRowCard({
    super.key,
    required this.name,
    this.meta,
    this.reason,
    this.categoria = 4,
    this.fascia,
    this.avatarUrl = '',
    this.index,
    this.state = PlayerRowState.normale,
    this.onTap,
    this.onLongPress,
    this.trailing = const [],
    this.nomeIntero = false,
    this.loading = false,
  });

  final String name;
  final bool loading;

  /// Riga di contesto sotto il nome: «3ª · 12 presenze a voto».
  final String? meta;

  /// **Il motivo del divieto.** Quando c'è prende il posto di [meta] e si
  /// scrive nell'inchiostro d'avviso: ogni divieto porta il suo motivo, con i
  /// numeri.
  final String? reason;

  final int categoria;

  /// Fascia ufficiale dell'atleta («2.3»), mostrata come [FasciaBadge] in
  /// testa alla riga di contesto. `null` (atleta fuori listone, o documento
  /// senza fascia) ⇒ nessuna pastiglia.
  final String? fascia;

  final String avatarUrl;

  /// Casella dell'indice a sinistra, **già scritta dal chiamante**.
  ///
  /// È una stringa e non un numero perché l'indice non ha una forma sola: la
  /// classifica atleti scrive `7`, la panchina scrive `2º` (ordinale maschile,
  /// «secondo a subentrare»). Farla formattare qui vorrebbe dire scegliere per
  /// tutti, e uno dei due contesti perderebbe il proprio significato.
  final String? index;

  final PlayerRowState state;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final List<Widget> trailing;

  /// Il nome per intero, su più righe se serve, anche al 100%: nelle liste
  /// della Squadra il nome è il soggetto della riga (audit UI del
  /// 15/10/2026, intervento 10). Altrove resta su una riga con l'ellissi.
  final bool nomeIntero;

  /// Riga di contesto: pastiglia della fascia, poi metadati o motivo.
  ///
  /// Col testo grande va a capo invece di stare su una riga: accanto al voto,
  /// al 200% la pastiglia e i metadati non ci stavano e la riga debordava.
  Widget _contesto(
    TextTheme testo, {
    required bool scelto,
    required bool aCapo,
  }) {
    final parole = (reason != null || meta != null)
        ? Text(
            reason ?? meta!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: testo.bodySmall?.copyWith(
              fontWeight: reason != null ? FontWeight.w700 : FontWeight.w500,
              color: reason != null
                  ? AppColors.warningInk
                  : scelto
                  ? AppColors.successInk
                  : AppColors.textTertiary,
            ),
          )
        : null;
    final pastiglia = fascia == null ? null : FasciaBadge(fascia: fascia!);
    if (aCapo) {
      return Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [?pastiglia, ?parole],
      );
    }
    return Row(
      children: [
        if (pastiglia != null) ...[
          pastiglia,
          const SizedBox(width: AppSpacing.sm),
        ],
        if (parole != null) Flexible(child: parole),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final cat = categoria >= 1 && categoria <= 4 ? categoria : 4;
    // ACCESSIBILITÀ SOPRA IL DESIGN.
    //
    // Il design tronca il nome con l'ellissi e tiene la riga su una riga sola:
    // ai corpi normali i nomi ci stanno, e righe di altezza uguale sono ciò che
    // rende leggibile un elenco lungo. A corpo ingrandito però l'ellissi
    // *cancella* il nome, e perdere contenuto quando si ingrandisce il testo è
    // esattamente ciò che l'accessibilità vieta. Sopra il 130% il nome va a
    // capo quanto serve invece di tagliare: con due righe soltanto, al 200%
    // «STOYANOV NIAGOL IVANOV» diventava «STOYANOV NIAGOL IVA…» (audit UI del
    // 15/10/2026, intervento 8).
    final testoGrande = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final int? righeNome = (nomeIntero || testoGrande) ? null : 1;
    final scelto = state == PlayerRowState.scelto;
    final bloccato = state == PlayerRowState.bloccato;

    final fondo = bloccato
        ? AppColors.surfaceDim
        : scelto
        ? AppColors.ownedSoft
        : AppColors.surface;
    final bordo = scelto ? AppColors.ownedBorder : AppColors.border;
    final dorso = bloccato
        ? AppColors.border
        : scelto
        ? AppColors.success
        : AppColors.categoria(cat);

    final contenuto = Row(
      children: [
        if (index != null) ...[
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 16),
            child: Text(
              index!,
              textAlign: TextAlign.center,
              style: AppNumeric.delta.copyWith(
                fontSize: 14,
                color: AppColors.textTertiary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
        ],
        Opacity(
          // Riga bloccata: l'avatar sbiadisce, il MOTIVO resta pienamente
          // leggibile. Attenuare anche la spiegazione renderebbe il divieto
          // meno comprensibile proprio quando serve di più.
          opacity: bloccato ? 0.55 : 1,
          child: loading
              ? const SkeletonBox(width: 42, height: 42, radius: 21)
              : PlayerAvatarCircle(
                  avatarUrl: avatarUrl,
                  name: name,
                  radius: 21,
                  categoria: cat,
                ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const SkeletonBox(width: 140, height: 18)
              else
                Text(
                  name,
                  maxLines: righeNome,
                  overflow: righeNome == null
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                  style: testo.titleMedium?.copyWith(
                    color: bloccato
                        ? AppColors.textTertiary
                        : AppColors.textPrimary,
                  ),
                ),
              if (reason != null || meta != null || fascia != null)
                Padding(
                  padding: EdgeInsets.only(
                    top: fascia != null ? AppSpacing.xs : 0,
                  ),
                  child: loading
                      ? const SkeletonBox(width: 90, height: 14)
                      : _contesto(testo, scelto: scelto, aCapo: testoGrande),
                ),
            ],
          ),
        ),
        if (trailing.isNotEmpty) ...[
          const SizedBox(width: AppSpacing.md),
          // Coda limitata a 1,5x: sono pastiglie e bottoni, non testo da
          // leggere, e al 200% spingevano la riga fuori dallo schermo
          // togliendo spazio al nome.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.sm,
              children: trailing,
            ),
          ),
        ],
      ],
    );

    // IL DORSO E' UNA STRISCIA IN OVERLAY, NON UNA COLONNA DI UNA `Row`.
    //
    // Con `Row(crossAxisAlignment: stretch)` la striscia riceve vincoli di
    // altezza TIGHT, e dentro una lista — dove l'altezza e' illimitata — quel
    // "tight" vale infinito: `BoxConstraints forces an infinite height`. Con lo
    // `Stack` l'altezza la decide il contenuto e la striscia ci si adatta,
    // senza `IntrinsicHeight` (che rifa' il layout dei figli due volte, in una
    // lista di venticinque righe).
    final corpo = ClipRSuperellipse(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Stack(
        children: [
          Padding(
            // 13 di padding piu' i 3 del dorso, come nel design.
            padding: const EdgeInsets.fromLTRB(
              13 + AppStroke.spine,
              11,
              13,
              11,
            ),
            child: contenuto,
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: AppStroke.spine,
            child: ColoredBox(color: dorso),
          ),
        ],
      ),
    );

    // La riga bloccata perde il TAP, non il LONG PRESS: la scheda dell'atleta
    // resta consultabile anche quando non lo si può schierare. È il motivo per
    // cui i due gesti non collassano in uno solo.
    final tap = bloccato ? null : onTap;

    // SUPERFICIE `Material` CON L'INKWELL DENTRO, non un overlay sopra.
    //
    // Un `InkWell` in `Positioned.fill` sopra il contenuto intercetta ogni
    // tocco, compresi quelli destinati ai bottoni in coda: nel Mercato il
    // «Rimuovi dal roster» smetteva di funzionare, e nessuno se ne accorgeva
    // guardando lo schermo. Con l'InkWell come GENITORE del contenuto il
    // bottone e' un suo discendente e vince la contesa del gesto, che e'
    // esattamente il comportamento atteso.
    final corpoInterattivo = Material(
      color: fondo,
      clipBehavior: Clip.antiAlias,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: bordo),
      ),
      child: tap == null && onLongPress == null
          ? corpo
          : InkWell(onTap: tap, onLongPress: onLongPress, child: corpo),
    );

    final result = Semantics(
      button: tap != null,
      selected: scelto,
      enabled: !bloccato,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          // «Bordo, non ombra»: l'unica ombra ammessa e' quella della riga di
          // lista, che deve staccarsi dal fondo. La riga bloccata non ne ha:
          // non galleggia, e' appoggiata e spenta.
          boxShadow: bloccato
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x140F172A), // #0F172A all'8%
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ],
        ),
        child: corpoInterattivo,
      ),
    );
    return loading ? ExcludeSemantics(child: result) : result;
  }
}
