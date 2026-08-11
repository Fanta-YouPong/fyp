import 'package:cloud_firestore/cloud_firestore.dart';
import '../diagnostics/market_load_trace.dart';
import '../models/player_model.dart';

/// Recupera i giocatori dato un elenco di id, in chunk (limite di whereIn = 30).
/// Evita di leggere l'intera collection `players` per poi filtrare lato client.
Future<List<PlayerModel>> fetchPlayersByIds(
  FirebaseFirestore firestore,
  List<String> ids, {
  MarketLoadTrace trace = MarketLoadTrace.disabled,
}) async {
  if (ids.isEmpty) return [];
  final result = <PlayerModel>[];
  const chunkSize = 30; // limite di Firestore per whereIn
  for (var i = 0; i < ids.length; i += chunkSize) {
    final end = (i + chunkSize < ids.length) ? i + chunkSize : ids.length;
    final chunk = ids.sublist(i, end);
    final querySpan = trace.start(
      MarketTracePhase.query,
      MarketTraceOperation.firestoreRosterPlayers,
    );
    late final QuerySnapshot<Map<String, dynamic>> snap;
    try {
      snap = await firestore
          .collection('players')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      querySpan.end(
        documentCount: snap.docs.length,
        source: _snapshotSource(snap.metadata),
      );
    } catch (_) {
      querySpan.error(MarketTraceErrorCategory.unknown);
      rethrow;
    }
    trace.snapshot(
      MarketTracePhase.indices,
      MarketTraceOperation.firestoreRosterPlayers,
      state: MarketTraceState.notExposedByClientSdk,
    );
    final mappingSpan = trace.start(
      MarketTracePhase.mapping,
      MarketTraceOperation.playerDeserialization,
    );
    try {
      result.addAll(snap.docs.map(PlayerModel.fromFirestore));
      mappingSpan.end(athleteCount: snap.docs.length);
    } catch (_) {
      mappingSpan.error(MarketTraceErrorCategory.unknown);
      rethrow;
    }
  }
  return result;
}

MarketTraceSource _snapshotSource(SnapshotMetadata metadata) =>
    metadata.isFromCache ? MarketTraceSource.cache : MarketTraceSource.server;
