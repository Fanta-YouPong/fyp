import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/features/market/bloc/market_bloc.dart';
import 'package:fyp/features/market/bloc/market_event.dart';
import 'package:fyp/features/market/bloc/market_state.dart';
import 'package:fyp/features/market/models/market_draft.dart';

/// #85 — «Annulla modifiche» poteva confermare una bozza mai confermata.
///
/// Con una rosa gia' confermata il server tiene la modifica in corso in
/// `rosterBozza` e lascia `roster` intatta (gestfyp, roster_save_plan.js).
/// Il mercato pero' caricava la bozza come se fosse la rosa: il riepilogo
/// mostrava una squadra che non era in gara, «Modifica rosa» la prendeva come
/// originale e «Annulla» la rimandava al server con `confirm: true`, cioe' la
/// rendeva attiva. Il dialogo intanto prometteva di tornare «alla squadra
/// attuale».
///
/// Le letture passano dal `MarketService` vero su un Firestore finto: il
/// difetto stava proprio in quale campo del documento utente veniva letto.
/// Solo la callable di salvataggio e' sostituita, per registrare cosa sarebbe
/// stato inviato.
void main() {
  setUp(MarketService.resetCatalogCacheForTest);

  test(
    'il riepilogo mostra la rosa confermata anche se esiste una bozza',
    () async {
      final h = await _harness();

      h.bloc.add(LoadMarketDraft());
      await _attendi(h.bloc, (s) => s.status == MarketStatus.alreadyCompleted);

      expect(_ids(h.bloc.state.draft), _idsConfermati);
      await h.bloc.close();
    },
  );

  test('«Modifica rosa» riprende la bozza in corso', () async {
    final h = await _harness();

    h.bloc.add(LoadMarketDraft());
    await _attendi(h.bloc, (s) => s.status == MarketStatus.alreadyCompleted);
    h.bloc.add(EditMarket());
    await _attendi(h.bloc, (s) => s.isEditMode);

    expect(_ids(h.bloc.state.draft), _idsBozza);
    await h.bloc.close();
  });

  test(
    '«Annulla» riconferma la rosa confermata, non la bozza caricata',
    () async {
      final h = await _harness();

      h.bloc.add(LoadMarketDraft());
      await _attendi(h.bloc, (s) => s.status == MarketStatus.alreadyCompleted);
      h.bloc.add(EditMarket());
      await _attendi(h.bloc, (s) => s.isEditMode);
      h.bloc.add(CancelEdit());
      await _attendi(
        h.bloc,
        (s) => !s.isEditMode && s.status == MarketStatus.alreadyCompleted,
      );

      expect(h.service.salvataggi, hasLength(1));
      expect(h.service.salvataggi.single.conferma, isTrue);
      expect(h.service.salvataggi.single.ids, _idsConfermati);
      expect(_ids(h.bloc.state.draft), _idsConfermati);
      await h.bloc.close();
    },
  );
}

// --- dati ---

const _uid = 'utente-85';

/// Rosa valida 3/7/10/5: quella in gara.
final List<String> _confermata = [
  for (var i = 0; i < 3; i++) 'c1_$i',
  for (var i = 0; i < 7; i++) 'c2_$i',
  for (var i = 0; i < 10; i++) 'c3_$i',
  for (var i = 0; i < 5; i++) 'c4_$i',
];

/// Modifica in corso, salvata come bozza e mai confermata: un giocatore di
/// quarta categoria tolto e non ancora sostituito.
final List<String> _bozza = [..._confermata]..remove('c4_4');

final Set<String> _idsConfermati = _confermata.toSet();
final Set<String> _idsBozza = _bozza.toSet();

Set<String> _ids(MarketDraft draft) => draft.players.map((p) => p.id).toSet();

Map<String, dynamic> _giocatore(String id) => {
  'nome': 'Giocatore $id',
  'categoria': int.parse(id.substring(1, 2)),
  'rank': 1,
  'prezzo': 10,
  'punteggioMedio': 6.0,
  'sesso': 'M',
  'dataNascita': Timestamp.fromDate(DateTime(2000)),
  'isActive': true,
  'avatarUrl': '',
};

// --- harness ---

Future<({MarketBloc bloc, _MarketServiceRegistrato service})> _harness() async {
  final firestore = FakeFirebaseFirestore();
  await firestore.collection('users').doc(_uid).set({
    'roster': _confermata,
    'rosterCompletato': true,
    'rosterBozza': _bozza,
  });
  for (final id in _confermata) {
    await firestore.collection('players').doc(id).set(_giocatore(id));
  }
  final service = _MarketServiceRegistrato(firestore);
  final bloc = MarketBloc(marketService: service, authService: _AuthFinta());
  return (bloc: bloc, service: service);
}

Future<void> _attendi(
  MarketBloc bloc,
  bool Function(MarketState) condizione,
) async {
  if (condizione(bloc.state)) return;
  await bloc.stream
      .firstWhere(condizione)
      .timeout(
        const Duration(seconds: 5),
        onTimeout: () => fail('stato atteso non raggiunto: ${bloc.state}'),
      );
}

class _MarketServiceRegistrato extends MarketService {
  _MarketServiceRegistrato(FirebaseFirestore firestore)
    : super(firestore: firestore);

  final salvataggi = <({Set<String> ids, bool conferma})>[];

  @override
  Future<List<PlayerModel>> getAllActivePlayers() async => const [];

  @override
  Future<void> saveUserDraft(
    String uid,
    MarketDraft draft,
    bool isComplete,
  ) async {
    salvataggi.add((ids: _ids(draft), conferma: isComplete));
  }
}

class _UtenteFinto implements User {
  @override
  String get uid => _uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AuthFinta implements AuthService {
  final User _utente = _UtenteFinto();

  @override
  User? get currentUser => _utente;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
