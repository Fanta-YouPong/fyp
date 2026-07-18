import '../../team/models/lineup_draft.dart';

abstract class UserDetailState {}

class UserDetailLoading extends UserDetailState {}

class UserDetailLoaded extends UserDetailState {
  final LineupDraft draft;

  UserDetailLoaded(this.draft);
}

class UserDetailError extends UserDetailState {
  final String message;

  UserDetailError(this.message);
}
