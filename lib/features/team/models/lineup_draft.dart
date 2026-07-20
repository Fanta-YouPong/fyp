import 'package:equatable/equatable.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/player_model.dart';
import 'lineup_validation.dart';

/// Modello della formazione a 3 "bucket":
/// - [titolari]  : esattamente 11 (5 di 1ª/2ª + 6 di 3ª/4ª)
/// - [panchina]  : fino a [FypRules.maxPanchina] sostituti, ORDINATI per priorità
/// - riserve     : i restanti della rosa, non convocati (derivati, vedi [riserve])
class LineupDraft extends Equatable {
  final List<PlayerModel> roster; // tutti i giocatori della rosa (25)
  final List<PlayerModel> titolari;
  final List<PlayerModel> panchina;

  const LineupDraft({
    this.roster = const [],
    this.titolari = const [],
    this.panchina = const [],
  });

  LineupDraft copyWith({
    List<PlayerModel>? roster,
    List<PlayerModel>? titolari,
    List<PlayerModel>? panchina,
  }) {
    return LineupDraft(
      roster: roster ?? this.roster,
      titolari: titolari ?? this.titolari,
      panchina: panchina ?? this.panchina,
    );
  }

  /// Giocatori in rosa non schierati (né titolari né in panchina).
  List<PlayerModel> get riserve => roster
      .where((p) => !titolari.contains(p) && !panchina.contains(p))
      .toList();

  // --- Metriche per i vincoli di categoria ---
  int get titolariCat12 =>
      titolari.where((p) => p.categoria == 1 || p.categoria == 2).length;

  int get titolariCat34 =>
      titolari.where((p) => p.categoria == 3 || p.categoria == 4).length;

  // --- Getter di completamento (selettore/CTA/dialog del flusso guidato) ---

  /// Slot titolari ancora liberi per la 1ª/2ª categoria (mai negativo:
  /// la guardia del bloc limita solo il totale, non la categoria).
  int get slotLiberiCat12 =>
      (FypRules.titolariCat12 - titolariCat12).clamp(0, FypRules.titolariCat12);

  /// Slot titolari ancora liberi per la 3ª/4ª categoria (mai negativo).
  int get slotLiberiCat34 =>
      (FypRules.titolariCat34 - titolariCat34).clamp(0, FypRules.titolariCat34);

  bool get isTitolariCompleti => titolari.length == FypRules.totalTitolari;

  bool get isPanchinaCompleta => panchina.length == FypRules.maxPanchina;

  /// Conteggi grezzi per i messaggi di validazione.
  LineupConteggi get conteggi => LineupConteggi(
    titolari: titolari.length,
    titolariCat12: titolariCat12,
    titolariCat34: titolariCat34,
    panchina: panchina.length,
  );

  /// Validazione conforme al regolamento: 11 titolari (5 di 1ª/2ª + 6 di
  /// 3ª/4ª), panchina completa, nessun duplicato, tutti in rosa.
  ///
  /// Unica fonte di verità: banner, dialog, pulsante di salvataggio e guardia
  /// del bloc leggono da qui. Prima ciascuno controllava il pezzo di regola
  /// che gli serviva — il selettore in modalità panchina guardava solo
  /// `isPanchinaCompleta` — e i tre potevano contraddirsi.
  ///
  /// L'ordine dei problemi segue il flusso guidato: chi deve indicare "cosa
  /// manca" prende il primo e ha già quello giusto.
  LineupValidation get validazione {
    final problemi = <LineupProblema>[];

    if (titolari.length < FypRules.totalTitolari) {
      problemi.add(LineupProblema.titolariIncompleti);
    } else if (titolari.length > FypRules.totalTitolari) {
      problemi.add(LineupProblema.titolariEccedenti);
    }
    // I vincoli di categoria si segnalano solo quando il numero di titolari è
    // quello giusto: con la lista a metà sono ovviamente non rispettati, e
    // dirlo aggiungerebbe rumore a un passo che l'utente sta già facendo.
    if (titolari.length == FypRules.totalTitolari) {
      if (titolariCat12 != FypRules.titolariCat12) {
        problemi.add(LineupProblema.cat12NonRispettata);
      }
      if (titolariCat34 != FypRules.titolariCat34) {
        problemi.add(LineupProblema.cat34NonRispettata);
      }
    }

    if (panchina.length < FypRules.maxPanchina) {
      problemi.add(LineupProblema.panchinaIncompleta);
    } else if (panchina.length > FypRules.maxPanchina) {
      problemi.add(LineupProblema.panchinaEccedente);
    }

    // Incoerenze dei dati: non nascono dall'uso normale (il bloc rimuove il
    // giocatore dagli altri bucket prima di aggiungerlo), ma possono arrivare
    // da una formazione salvata quando la rosa cambia sotto, o da una
    // risposta del server malformata. Meglio rifiutarle che salvarle.
    final schierati = [...titolari, ...panchina];
    final idsSchierati = schierati.map((p) => p.id).toList();
    if (idsSchierati.toSet().length != idsSchierati.length) {
      problemi.add(LineupProblema.duplicati);
    }
    final idsRoster = roster.map((p) => p.id).toSet();
    if (idsRoster.isNotEmpty &&
        idsSchierati.any((id) => !idsRoster.contains(id))) {
      problemi.add(LineupProblema.fuoriRosa);
    }

    return LineupValidation(List.unmodifiable(problemi));
  }

  /// Scorciatoia storica, ora derivata da [validazione] per non avere due
  /// definizioni di "valida" che possono divergere.
  bool get isLineupValid => validazione.isValida;

  @override
  List<Object?> get props => [roster, titolari, panchina];
}
