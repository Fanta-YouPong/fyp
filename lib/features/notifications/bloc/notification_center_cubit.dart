import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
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
  });

  final CenterStatus status;
  final List<AppNotification> items;
  final bool hasMore;
  final bool loadingMore;

  NotificationCenterState copyWith({
    CenterStatus? status,
    List<AppNotification>? items,
    bool? hasMore,
    bool? loadingMore,
  }) {
    return NotificationCenterState(
      status: status ?? this.status,
      items: items ?? this.items,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
    );
  }

  @override
  List<Object?> get props => [status, items, hasMore, loadingMore];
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
  DocumentSnapshot? _firstPageLast;
  DocumentSnapshot? _moreLast;
  bool _firstHasMore = false;
  bool _moreHasMore = false;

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
    if (n.isRead) return;
    // Aggiornamento immediato: la prima pagina si aggiorna comunque dallo
    // stream, ma gli elementi delle pagine successive no.
    _more = _more
        .map((x) => x.id == n.id ? x.copyWith(isRead: true) : x)
        .toList();
    _firstPage = _firstPage
        .map((x) => x.id == n.id ? x.copyWith(isRead: true) : x)
        .toList();
    _emettiUnione();
    try {
      await _repo.segnaLetta(_uid, n.id);
    } catch (_) {
      // Lo stream realtime correggerà eventualmente lo stato reale.
    }
  }

  Future<void> segnaTutteLette() async {
    _more = _more.map((x) => x.copyWith(isRead: true)).toList();
    _firstPage = _firstPage.map((x) => x.copyWith(isRead: true)).toList();
    _emettiUnione();
    try {
      await _repo.segnaTutteLette(_uid);
    } catch (_) {}
  }

  void _emettiUnione() {
    if (isClosed) return;
    final perId = <String, AppNotification>{};
    for (final n in [..._firstPage, ..._more]) {
      perId[n.id] = n;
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
