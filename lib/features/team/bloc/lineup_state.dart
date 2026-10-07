import 'package:equatable/equatable.dart';
import '../models/lineup_draft.dart';
import '../models/rimossi_dalla_rosa.dart';

sealed class LineupState extends Equatable {
  const LineupState();

  @override
  List<Object?> get props => [];
}

class LineupLoading extends LineupState {
  const LineupLoading();
}

/// Fase del salvataggio: lo stato attivo conserva SEMPRE il draft
/// (pattern MarketStatus del Mercato — mai stati marker senza dati).
enum LineupSaveStatus { idle, saving, success }

class LineupActive extends LineupState {
  final LineupDraft draft;
  final String? errorMessage;
  final LineupSaveStatus saveStatus;

  /// Atleti tolti dalla formazione perché non sono più in rosa (#126).
  /// Presente SOLO nell'emissione del caricamento: la pagina decide se
  /// mostrarlo, le emissioni successive non lo ripetono.
  final AvvisoRimossi? avvisoRimossi;

  const LineupActive({
    required this.draft,
    this.errorMessage,
    this.saveStatus = LineupSaveStatus.idle,
    this.avvisoRimossi,
  });

  // saveStatus DEVE stare nei props: tra saving e success il draft è lo
  // stesso oggetto e senza di esso Equatable sopprimerebbe le emissioni.
  @override
  List<Object?> get props => [draft, errorMessage, saveStatus, avvisoRimossi];
}

/// Riservato al fallimento del caricamento iniziale (nessun draft da
/// preservare). Gli errori di salvataggio restano su LineupActive.
class LineupError extends LineupState {
  final String message;
  const LineupError(this.message);

  @override
  List<Object?> get props => [message];
}
