import 'package:equatable/equatable.dart';

import '../../../core/constants/fyp_rules.dart';

/// Sezione del flusso di composizione a cui un problema si riferisce.
///
/// Serve a portare l'utente dove manca qualcosa invece di dirgli soltanto che
/// qualcosa manca: il selettore la usa per proporre la sezione giusta.
enum LineupSezione { titolari, panchina }

/// Singolo requisito non soddisfatto.
///
/// È un tipo enumerato e non una stringa perché la UI deve poter decidere
/// *dove* mandare l'utente, non solo cosa scrivergli.
enum LineupProblema {
  titolariIncompleti,
  titolariEccedenti,
  cat12NonRispettata,
  cat34NonRispettata,
  panchinaIncompleta,
  panchinaEccedente,
  duplicati,
  fuoriRosa,
}

/// Esito della validazione di una formazione.
///
/// Esisteva già `LineupDraft.isLineupValid`, ma restituiva solo un booleano:
/// chi doveva spiegare all'utente cosa mancava se lo ricostruiva per conto
/// proprio, e chi non voleva spiegarlo si limitava a controllare un pezzo
/// della regola. Da lì il difetto corretto insieme a questa classe: il
/// selettore, in modalità panchina, apriva il dialog "Titolari e panchina sono
/// al completo" guardando SOLO `isPanchinaCompleta`. Con i titolari incompleti
/// l'utente veniva invitato a salvare, il bloc rifiutava e comparivano in
/// sequenza un invito e un errore che si contraddicevano.
///
/// Ora banner, dialog, pulsante di salvataggio e guardia del bloc leggono
/// tutti da qui: non possono più divergere.
class LineupValidation extends Equatable {
  const LineupValidation(this.problemi);

  /// Requisiti non soddisfatti, in ordine di comparsa nel flusso guidato
  /// (prima i titolari, poi la panchina): il primo è quello da risolvere.
  final List<LineupProblema> problemi;

  static const LineupValidation valida = LineupValidation(<LineupProblema>[]);

  bool get isValida => problemi.isEmpty;

  /// Sezione da completare per prima, `null` se la formazione è valida.
  ///
  /// Duplicati e giocatori fuori rosa non appartengono a una sezione: sono
  /// incoerenze dei dati, non passi mancanti del flusso, e vanno mostrate
  /// senza spedire l'utente da nessuna parte.
  LineupSezione? get sezioneDaCompletare {
    for (final p in problemi) {
      switch (p) {
        case LineupProblema.titolariIncompleti:
        case LineupProblema.titolariEccedenti:
        case LineupProblema.cat12NonRispettata:
        case LineupProblema.cat34NonRispettata:
          return LineupSezione.titolari;
        case LineupProblema.panchinaIncompleta:
        case LineupProblema.panchinaEccedente:
          return LineupSezione.panchina;
        case LineupProblema.duplicati:
        case LineupProblema.fuoriRosa:
          continue;
      }
    }
    return null;
  }

  /// Descrizioni rivolte all'utente, una per requisito mancante.
  List<String> descrizioni(LineupConteggi c) {
    return [for (final p in problemi) _descrizione(p, c)];
  }

  /// Riga singola per banner e snackbar: il primo problema, che è anche il
  /// primo da risolvere. Elencarli tutti insieme genera muri di testo che
  /// nessuno legge.
  String? riepilogo(LineupConteggi c) =>
      problemi.isEmpty ? null : _descrizione(problemi.first, c);

  String _descrizione(LineupProblema p, LineupConteggi c) {
    switch (p) {
      case LineupProblema.titolariIncompleti:
        final mancanti = FypRules.totalTitolari - c.titolari;
        return 'Mancano $mancanti titolari su ${FypRules.totalTitolari}.';
      case LineupProblema.titolariEccedenti:
        return 'Hai ${c.titolari} titolari: il massimo è '
            '${FypRules.totalTitolari}.';
      case LineupProblema.cat12NonRispettata:
        return 'Servono ${FypRules.titolariCat12} titolari di 1ª/2ª categoria '
            '(ora ${c.titolariCat12}).';
      case LineupProblema.cat34NonRispettata:
        return 'Servono ${FypRules.titolariCat34} titolari di 3ª/4ª categoria '
            '(ora ${c.titolariCat34}).';
      case LineupProblema.panchinaIncompleta:
        final mancanti = FypRules.maxPanchina - c.panchina;
        return 'Mancano $mancanti in panchina su ${FypRules.maxPanchina}.';
      case LineupProblema.panchinaEccedente:
        return 'Hai ${c.panchina} in panchina: il massimo è '
            '${FypRules.maxPanchina}.';
      case LineupProblema.duplicati:
        return 'Un giocatore risulta schierato due volte.';
      case LineupProblema.fuoriRosa:
        return 'Un giocatore schierato non è più nella tua rosa.';
    }
  }

  @override
  List<Object?> get props => [problemi];
}

/// Conteggi grezzi su cui si basano i messaggi.
///
/// Tenuti separati dalla validazione perché le descrizioni servono anche a
/// chi ha già i numeri sotto mano e non vuole ricalcolarli.
class LineupConteggi extends Equatable {
  const LineupConteggi({
    required this.titolari,
    required this.titolariCat12,
    required this.titolariCat34,
    required this.panchina,
  });

  final int titolari;
  final int titolariCat12;
  final int titolariCat34;
  final int panchina;

  @override
  List<Object?> get props => [titolari, titolariCat12, titolariCat34, panchina];
}
