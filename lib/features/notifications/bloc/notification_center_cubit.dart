import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/app_notification.dart';
import '../services/notification_repository.dart';

enum CenterStatus { loading, ready, error }

class NotificationCenterState extends Equatable {
  const NotificationCenterState({
    required this.status,
    this.items = const [],
    this.hasMore = false,
    this.loadingMore = false,
    this.paginationFailed = false,
    this.markingAllRead = false,
  });

  final CenterStatus status;
  final List<AppNotification> items;
  final bool hasMore;
  final bool loadingMore;
  final bool paginationFailed;
  final bool markingAllRead;

  NotificationCenterState copyWith({
    CenterStatus? status,
    List<AppNotification>? items,
    bool? hasMore,
    bool? loadingMore,
    bool? paginationFailed,
    bool? markingAllRead,
  }) {
    return NotificationCenterState(
      status: status ?? this.status,
      items: items ?? this.items,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
      paginationFailed: paginationFailed ?? this.paginationFailed,
      markingAllRead: markingAllRead ?? this.markingAllRead,
    );
  }

  @override
  List<Object?> get props => [
    status,
    items,
    hasMore,
    loadingMore,
    paginationFailed,
    markingAllRead,
  ];
}

/// Stato del centro notifiche.
///
/// Paginazione robusta (correzione al mix fragile stream+cursore):
/// - la PRIMA pagina è realtime (riflette subito nuove notifiche e letture);
/// - le pagine successive sono query one-shot con cursore, accumulate a parte;
/// - la lista mostrata è l'unione DEDUPLICATA per id, ordinata in modo stabile
///   (createdAt desc, poi id). Così una nuova notifica in arrivo non causa né
///   perdite né doppioni al confine tra le pagine.
class NotificationCenterCubit extends Cubit<NotificationCenterState> {
  NotificationCenterCubit({
    required String uid,
    required NotificationRepository repository,
  }) : _uid = uid,
       _repo = repository,
       super(const NotificationCenterState(status: CenterStatus.loading));

  final String _uid;
  final NotificationRepository _repo;

  StreamSubscription<NotificationPage>? _sub;

  List<AppNotification> _firstPage = const [];
  List<AppNotification> _more = const [];
  Object? _firstPageLast;
  Object? _moreLast;
  bool _firstHasMore = false;
  bool? _moreHasMore;
  final Set<String> _pendingReads = {};

  void avvia() {
    _sub?.cancel();
    _sub = _repo
        .primaPaginaStream(_uid)
        .listen(
          (page) {
            _firstPage = page.items;
            _firstPageLast = page.lastDoc;
            _firstHasMore = page.hasMore;
            _emettiUnione(primaPagina: true);
          },
          onError: (Object e) {
            if (!isClosed) emit(state.copyWith(status: CenterStatus.error));
          },
        );
  }

  Future<void> caricaAltre({bool riprova = false}) async {
    if (state.loadingMore ||
        !state.hasMore ||
        (state.paginationFailed && !riprova)) {
      return;
    }
    final cursore = _moreLast ?? _firstPageLast;
    if (cursore == null) return;
    emit(state.copyWith(loadingMore: true, paginationFailed: false));
    try {
      final page = await _repo.caricaPaginaSuccessiva(_uid, cursore);
      _more = [..._more, ...page.items];
      _moreLast = page.lastDoc;
      _moreHasMore = page.hasMore;
      _emettiUnione(loadingMore: false);
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(loadingMore: false, paginationFailed: true));
      }
    }
  }

  Future<bool> segnaLetta(AppNotification n) async {
    if (n.isRead || !_pendingReads.add(n.id)) return true;
    _emettiUnione();
    try {
      await _repo.segnaLetta(_uid, n.id);
      _confermaLette({n.id});
      return true;
    } catch (_) {
      return false;
    } finally {
      _pendingReads.remove(n.id);
      _emettiUnione();
    }
  }

  Future<bool> segnaTutteLette() async {
    if (state.markingAllRead) return true;
    final presenti = state.items.map((item) => item.id).toSet();
    emit(state.copyWith(markingAllRead: true));
    try {
      await _repo.segnaTutteLette(_uid);
      _confermaLette(presenti);
      _emettiUnione();
      return true;
    } catch (_) {
      return false;
    } finally {
      if (!isClosed) emit(state.copyWith(markingAllRead: false));
    }
  }

  void _confermaLette(Set<String> ids) {
    AppNotification conferma(AppNotification item) =>
        ids.contains(item.id) ? item.copyWith(isRead: true) : item;
    _firstPage = _firstPage.map(conferma).toList();
    _more = _more.map(conferma).toList();
  }

  void _emettiUnione({bool primaPagina = false, bool? loadingMore}) {
    if (isClosed) return;
    final perId = <String, AppNotification>{};
    for (final n in [..._more, ..._firstPage]) {
      perId[n.id] = _pendingReads.contains(n.id) ? n.copyWith(isRead: true) : n;
    }
    final lista = perId.values.toList()
      ..sort((a, b) {
        final c = b.createdAt.compareTo(a.createdAt);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    // Se abbiamo caricato pagine oltre la prima, il "ci sono altre" dipende
    // dall'ultima pagina caricata; altrimenti dalla prima pagina realtime.
    final hasMore = _moreHasMore ?? _firstHasMore;
    emit(
      state.copyWith(
        status: primaPagina ? CenterStatus.ready : state.status,
        items: lista,
        hasMore: hasMore,
        loadingMore: loadingMore,
      ),
    );
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
