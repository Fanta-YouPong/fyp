import 'package:equatable/equatable.dart';
import '../models/lineup_draft.dart';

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

  const LineupActive({
    required this.draft,
    this.errorMessage,
    this.saveStatus = LineupSaveStatus.idle,
  });

  // saveStatus DEVE stare nei props: tra saving e success il draft è lo
  // stesso oggetto e senza di esso Equatable sopprimerebbe le emissioni.
  @override
  List<Object?> get props => [draft, errorMessage, saveStatus];
}

/// Riservato al fallimento del caricamento iniziale (nessun draft da
/// preservare). Gli errori di salvataggio restano su LineupActive.
class LineupError extends LineupState {
  final String message;
  const LineupError(this.message);

  @override
  List<Object?> get props => [message];
}
