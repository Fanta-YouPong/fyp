import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

import '../../core/models/fantagiornata_model.dart';
import '../../core/models/player_model.dart';
import '../../core/models/user_model.dart';
import '../../core/router/auth_notifier.dart';
import '../../core/services/market_service.dart';
import '../../core/services/players_query.dart';
import '../../core/services/season_service.dart';
import '../team/services/lineup_service.dart';
import 'startup.dart';

/// Dati caricati mentre il loader è a schermo, così le prime schermate
/// nascono già popolate invece di ripartire ognuna dal proprio spinner.
///
/// Tutti i campi sono facoltativi: il prefetch è un'ottimizzazione, non una
/// precondizione. Se scade il tempo o la rete manca, i consumatori ricadono sul
/// comportamento che avevano prima.
@immutable
class PrefetchedData {
  const PrefetchedData({
    this.profile,
    this.rosterPlayers = const [],
    this.giornate = const [],
    this.savedLineup,
  });

  final UserModel? profile;
  final List<PlayerModel> rosterPlayers;
  final List<FantagiornataModel> giornate;
  final ({List<String> titolari, List<String> panchina})? savedLineup;

  PrefetchedData copyWith({
    UserModel? profile,
    List<PlayerModel>? rosterPlayers,
    List<FantagiornataModel>? giornate,
    ({List<String> titolari, List<String> panchina})? savedLineup,
  }) {
    return PrefetchedData(
      profile: profile ?? this.profile,
      rosterPlayers: rosterPlayers ?? this.rosterPlayers,
      giornate: giornate ?? this.giornate,
      savedLineup: savedLineup ?? this.savedLineup,
    );
  }
}

/// Letture necessarie al prefetch, isolate dietro un contratto perché
/// [AppPrefetch] sia verificabile senza Firebase.
abstract interface class PrefetchReader {
  Future<UserModel?> profile(String uid);
  Future<List<PlayerModel>> rosterPlayers(List<String> ids);
  Future<List<FantagiornataModel>> giornate();
  Future<({List<String> titolari, List<String> panchina})?> savedLineup(
    String uid,
  );

  /// Riscalda la cache di sessione del catalogo giocatori. Non fa parte
  /// dell'attesa: gira in sottofondo mentre l'utente guarda la Home.
  Future<void> warmMarketCatalogue();
}

class FirestorePrefetchReader implements PrefetchReader {
  FirestorePrefetchReader({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<UserModel?> profile(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    return doc.exists ? UserModel.fromFirestore(doc) : null;
  }

  @override
  Future<List<PlayerModel>> rosterPlayers(List<String> ids) =>
      fetchPlayersByIds(_firestore, ids);

  @override
  Future<List<FantagiornataModel>> giornate() =>
      SeasonService().giornateStream.first;

  @override
  Future<({List<String> titolari, List<String> panchina})?> savedLineup(
    String uid,
  ) => LineupService().getSavedLineup(uid);

  @override
  Future<void> warmMarketCatalogue() => MarketService().getAllActivePlayers();
}

/// Carica in anticipo i dati delle prime schermate.
///
/// Implementa [AppReadiness] così il gate di avvio può attenderlo insieme
/// all'autenticazione. Il proprio `initialized` diventa vero **in ogni caso**
/// entro [budget]: un prefetch lento o fallito non deve mai trattenere il
/// loader.
class AppPrefetch extends ChangeNotifier implements AppReadiness {
  AppPrefetch({
    Stream<String?>? uidStream,
    PrefetchReader? reader,
    this.budget = const Duration(milliseconds: 1500),
  }) : _reader = reader ?? FirestorePrefetchReader() {
    _sub = (uidStream ?? firebaseUidStream()).listen(_onUid);
  }

  final PrefetchReader _reader;

  /// Tempo massimo che il loader concede al prefetch. Oltre, si prosegue con
  /// i dati parziali raccolti fino a quel momento.
  final Duration budget;

  late final StreamSubscription<String?> _sub;

  PrefetchedData? _data;
  bool _ready = false;
  String? _loadedFor;

  /// Dati disponibili, o `null` se l'utente non è autenticato o il prefetch
  /// non ha prodotto nulla.
  PrefetchedData? get data => _data;

  @override
  bool get initialized => _ready;

  Future<void> _onUid(String? uid) async {
    if (uid == null) {
      _data = null;
      _loadedFor = null;
      _ready = true;
      notifyListeners();
      return;
    }
    if (_loadedFor == uid) return;
    _loadedFor = uid;
    await _load(uid);
  }

  Future<void> _load(String uid) async {
    var collected = const PrefetchedData();

    try {
      await Future(() async {
        // Il calendario non dipende dal profilo: parte subito, in parallelo.
        final giornateFuture = _reader.giornate();
        final lineupFuture = _reader.savedLineup(uid);

        final profile = await _reader.profile(uid);
        collected = collected.copyWith(profile: profile);

        // La rosa si può leggere solo conoscendo gli id dal profilo.
        final rosterFuture = _reader.rosterPlayers(profile?.roster ?? const []);

        collected = collected.copyWith(
          rosterPlayers: await rosterFuture,
          giornate: await giornateFuture,
          savedLineup: await lineupFuture,
        );
      }).timeout(budget);
    } on TimeoutException {
      logBootstrap('prefetch oltre il budget: proseguo con i dati parziali');
    } catch (error) {
      logBootstrap('prefetch non riuscito', error);
    }

    if (_loadedFor != uid) return; // utente cambiato durante l'attesa
    _data = collected;
    _ready = true;
    notifyListeners();

    _warmCatalogueIfUseful(collected.profile);
  }

  /// Il catalogo completo è ~1.400 documenti: precaricarlo a ogni avvio
  /// costerebbe altrettante letture Firestore anche a chi non apre il mercato.
  /// Lo riscaldiamo solo nella fase in cui il mercato è l'attività principale,
  /// cioè finché la rosa non è completa.
  void _warmCatalogueIfUseful(UserModel? profile) {
    if (profile == null || profile.rosterCompletato) return;
    _reader.warmMarketCatalogue().then(
      (_) => logBootstrap('catalogo mercato pronto in cache'),
      onError: (Object e) =>
          logBootstrap('catalogo mercato non precaricato', e),
    );
  }

  /// Rilancia il prefetch. Usato dal pulsante "Riprova" del gate di avvio.
  @override
  Future<void> retryResolution() async {
    final uid = _loadedFor;
    _ready = false;
    if (uid != null) {
      await _load(uid);
    } else {
      _ready = true;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

/// Rende i dati precaricati raggiungibili dalle pagine, nello stesso stile di
/// [AuthScope]: nessun singleton globale mutabile.
class PrefetchScope extends InheritedWidget {
  const PrefetchScope({super.key, required this.data, required super.child});

  final PrefetchedData? data;

  /// Restituisce `null` dove lo scope non è montato (per esempio nei test di
  /// una singola pagina), così i consumatori restano usabili da soli.
  static PrefetchedData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PrefetchScope>()?.data;

  @override
  bool updateShouldNotify(PrefetchScope oldWidget) => data != oldWidget.data;
}
