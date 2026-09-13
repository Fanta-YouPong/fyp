import 'package:flutter/foundation.dart';

/// Ciò che alla Home resta da chiedere all'utente, quando resta qualcosa.
enum TipoPromemoria {
  /// La rosa non è completa: senza, non si prendono punti — e la formazione
  /// non è nemmeno raggiungibile.
  rosaIncompleta,

  /// La rosa c'è, la finestra è aperta, la formazione salvata non è completa.
  formazioneIncompleta,
}

/// L'unico promemoria d'azione della Home, con i dati che gli servono.
@immutable
class Promemoria {
  const Promemoria(this.tipo, {this.mancantiRosa, this.mercatoAperto});

  final TipoPromemoria tipo;

  /// Quanti atleti mancano alla rosa. `null` quando non è pertinente.
  final int? mancantiRosa;

  /// Tri-stato: `null` significa «non ancora saputo», e allora il messaggio
  /// non afferma nulla sul mercato.
  final bool? mercatoAperto;

  @override
  bool operator ==(Object other) =>
      other is Promemoria &&
      other.tipo == tipo &&
      other.mancantiRosa == mancantiRosa &&
      other.mercatoAperto == mercatoAperto;

  @override
  int get hashCode => Object.hash(tipo, mancantiRosa, mercatoAperto);

  @override
  String toString() =>
      'Promemoria($tipo, mancanti: $mancantiRosa, mercato: $mercatoAperto)';
}

/// Sceglie **l'unico** promemoria d'azione da mostrare in Home. PURA.
///
/// ## Perché uno solo, e perché quest'ordine
///
/// L'ordine non è una preferenza estetica: è il regolamento. La formazione
/// **non è raggiungibile** finché la rosa non è confermata — la pagina Squadra
/// mostra `_RosterIncompletoView` invece del campo, e la callable `saveLineup`
/// rifiuta comunque il salvataggio lato server. Chiedere le due cose insieme
/// significa quindi mandare l'utente su `/team` perché una schermata gli dica
/// di tornare al Mercato: è successo davvero, perché i due avvisi nascevano da
/// condizioni disgiunte e nessuno dei due guardava l'altro.
///
/// Da qui la regola: **se manca la rosa, si chiede solo la rosa.**
///
/// ## Cosa NON entra in questa scelta
///
/// - I blocchi globali (aggiornamento obbligatorio, manutenzione, account
///   bloccato, assenza di rete) coprono l'app intera: quando ci sono, questa
///   funzione non viene nemmeno interrogata.
/// - Le strisce di sistema (sessione scaduta, sola lettura, regole
///   disallineate) sono un altro pattern e stanno nella shell, non qui.
/// - L'invito ad attivare le notifiche non blocca nulla e non costa punti:
///   resta fuori dalla coda e vive sotto il promemoria, non al suo posto.
/// - Il countdown della prossima giornata non è un promemoria: è la superficie
///   di comando, e resta al suo posto qualunque cosa questa funzione decida.
///
/// ## Il dubbio non genera avvisi
///
/// [formazioneCompleta] è un tri-stato apposta. Finché non è arrivato il primo
/// dato non si sa se la formazione sia stata schierata, e un avviso mostrato
/// «per sicurezza» lampeggerebbe a ogni apertura della Home per poi sparire.
Promemoria? scegliPromemoria({
  required bool onboardingVisto,
  required bool rosaCompletata,
  required int mancantiRosa,
  required bool? mercatoAperto,
  required bool finestraAperta,
  required bool? formazioneCompleta,
}) {
  // Durante l'onboarding l'app sta ancora spiegando: non si chiede nulla.
  // È la stessa condizione che già governava l'avviso sulla rosa.
  if (!onboardingVisto) return null;

  if (!rosaCompletata) {
    return Promemoria(
      TipoPromemoria.rosaIncompleta,
      mancantiRosa: mancantiRosa,
      mercatoAperto: mercatoAperto,
    );
  }

  // Finestra chiusa: la formazione è bloccata di fatto, nessuna azione è
  // possibile ⇒ nessun invito a compierla.
  if (!finestraAperta) return null;

  if (formazioneCompleta == false) {
    return const Promemoria(TipoPromemoria.formazioneIncompleta);
  }

  return null;
}
