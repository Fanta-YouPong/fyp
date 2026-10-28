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
    this.errorMessage,
  });

  final CenterStatus status;
  final List<AppNotification> items;
  final bool hasMore;
  final bool loadingMore;
  final String? errorMessage;

  NotificationCenterState copyWith({
    CenterStatus? status,
    List<AppNotification>? items,
    bool? hasMore,
    bool? loadingMore,
    String? errorMessage,
  }) {
    return NotificationCenterState(
      status: status ?? this.status,
      items: items ?? this.items,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    items,
    hasMore,
    loadingMore,
    errorMessage,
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
  bool _moreHasMore = false;
  final _pendingReads = <String, Object>{};
  bool _readingAll = false;

  void avvia() {
    _sub?.cancel();
    _sub = _repo
        .primaPaginaStream(_uid)
        .listen(
          (page) {
            _firstPage = page.items;
            _firstPageLast = page.lastDoc;
            _firstHasMore = page.hasMore;
            _emettiUnione();
          },
          onError: (Object e) {
            if (!isClosed) emit(state.copyWith(status: CenterStatus.error));
          },
        );
  }

  Future<void> caricaAltre() async {
    if (state.loadingMore || !state.hasMore) return;
    final cursore = _moreLast ?? _firstPageLast;
    if (cursore == null) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await _repo.caricaPaginaSuccessiva(_uid, cursore);
      _more = [..._more, ...page.items];
      _moreLast = page.lastDoc;
      _moreHasMore = page.hasMore;
      _emettiUnione();
    } catch (e) {
      if (!isClosed) emit(state.copyWith(loadingMore: false));
    }
  }

  Future<void> segnaLetta(AppNotification n) async {
    if (n.isRead || _pendingReads.containsKey(n.id)) return;
    await _leggi({n.id}, () => _repo.segnaLetta(_uid, n.id));
  }

  Future<void> segnaTutteLette() async {
    if (_readingAll) return;
    final ids = state.items
        .where((n) => !n.isRead && !_pendingReads.containsKey(n.id))
        .map((n) => n.id)
        .toSet();
    if (ids.isEmpty) return;
    _readingAll = true;
    try {
      await _leggi(ids, () => _repo.segnaTutteLette(_uid));
    } finally {
      _readingAll = false;
    }
  }

  Future<void> _leggi(Set<String> ids, Future<void> Function() persisti) async {
    final token = Object();
    for (final id in ids) {
      _pendingReads[id] = token;
    }
    _emettiUnione();
    String? errore;
    try {
      await persisti();
      // Le pagine successive non hanno uno stream: confermare anche lì.
      _firstPage = _firstPage
          .map((n) => ids.contains(n.id) ? n.copyWith(isRead: true) : n)
          .toList();
      _more = _more
          .map((n) => ids.contains(n.id) ? n.copyWith(isRead: true) : n)
          .toList();
    } catch (_) {
      errore = 'Lettura non salvata. Riprova quando sei online.';
    }
    for (final id in ids) {
      if (identical(_pendingReads[id], token)) _pendingReads.remove(id);
    }
    _emettiUnione(errorMessage: errore);
  }

  void _emettiUnione({String? errorMessage}) {
    if (isClosed) return;
    final perId = <String, AppNotification>{};
    for (final n in [..._firstPage, ..._more]) {
      perId[n.id] = _pendingReads.containsKey(n.id)
          ? n.copyWith(isRead: true)
          : n;
    }
    final lista = perId.values.toList()
      ..sort((a, b) {
        final c = b.createdAt.compareTo(a.createdAt);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    // Se abbiamo caricato pagine oltre la prima, il "ci sono altre" dipende
    // dall'ultima pagina caricata; altrimenti dalla prima pagina realtime.
    final hasMore = _more.isEmpty ? _firstHasMore : _moreHasMore;
    emit(
      state.copyWith(
        status: CenterStatus.ready,
        items: lista,
        errorMessage: errorMessage,
        hasMore: hasMore,
        loadingMore: false,
      ),
    );
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
