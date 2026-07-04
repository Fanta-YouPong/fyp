import 'package:equatable/equatable.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/player_model.dart';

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

  /// Validazione conforme al regolamento:
  /// 11 titolari (5 di 1ª/2ª + 6 di 3ª/4ª) e panchina completa.
  bool get isLineupValid {
    if (titolari.length != FypRules.totalTitolari) return false;
    if (panchina.length != FypRules.maxPanchina) return false;
    if (titolariCat12 != FypRules.titolariCat12) return false;
    if (titolariCat34 != FypRules.titolariCat34) return false;
    return true;
  }

  @override
  List<Object?> get props => [roster, titolari, panchina];
}
