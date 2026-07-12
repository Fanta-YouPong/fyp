import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/user_model.dart';
import '../services/leaderboard_service.dart';

abstract class LeaderboardState {}

class LeaderboardLoading extends LeaderboardState {}

/// Errore nel caricamento iniziale (chip non disponibili).
class LeaderboardError extends LeaderboardState {
  final String message;

  LeaderboardError(this.message);
}

/// Dati di una singola chip. Per la GENERALE, quando non esiste ancora
/// nessuna pubblicazione (`classifiche/generale` vuota), si usa il
/// fallback legacy sulla collection users (punteggi tutti a zero a
/// inizio beta): [fallback] è valorizzato al posto di [classifica].
class ClassificaTab {
  final ClassificaResult? classifica;
  final LeaderboardResult? fallback;

  const ClassificaTab({this.classifica, this.fallback});

  bool get isFallback => fallback != null;
}

class LeaderboardReady extends LeaderboardState {
  /// Giornate CALCOLATE (chip visibili); le altre restano nascoste.
  final List<FantagiornataModel> giornate;

  /// 'generale' oppure l'id della giornata selezionata.
  final String selectedTab;

  final Map<String, ClassificaTab> cache;
  final Set<String> loadingTabs;
  final Map<String, String> errori;
  final String currentUserId;

  LeaderboardReady({
    required this.giornate,
    required this.selectedTab,
    required this.cache,
    required this.loadingTabs,
    required this.errori,
    required this.currentUserId,
  });

  LeaderboardReady copyWith({
    List<FantagiornataModel>? giornate,
    String? selectedTab,
    Map<String, ClassificaTab>? cache,
    Set<String>? loadingTabs,
    Map<String, String>? errori,
  }) {
    return LeaderboardReady(
      giornate: giornate ?? this.giornate,
      selectedTab: selectedTab ?? this.selectedTab,
      cache: cache ?? this.cache,
      loadingTabs: loadingTabs ?? this.loadingTabs,
      errori: errori ?? this.errori,
      currentUserId: currentUserId,
    );
  }
}

/// Riferimento a UserModel per compatibilità con user_detail_sheet.
typedef LeaderboardUser = UserModel;
