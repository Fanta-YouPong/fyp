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

class LineupActive extends LineupState {
  final LineupDraft draft;
  final String? errorMessage;

  const LineupActive({required this.draft, this.errorMessage});

  @override
  List<Object?> get props => [draft, errorMessage];
}

class LineupSuccess extends LineupState {
  const LineupSuccess();
}

class LineupError extends LineupState {
  final String message;
  const LineupError(this.message);

  @override
  List<Object?> get props => [message];
}
