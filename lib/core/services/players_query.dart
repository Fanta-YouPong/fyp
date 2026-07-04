import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/player_model.dart';

/// Recupera i giocatori dato un elenco di id, in chunk (limite di whereIn = 30).
/// Evita di leggere l'intera collection `players` per poi filtrare lato client.
Future<List<PlayerModel>> fetchPlayersByIds(
  FirebaseFirestore firestore,
  List<String> ids,
) async {
  if (ids.isEmpty) return [];
  final result = <PlayerModel>[];
  const chunkSize = 30; // limite di Firestore per whereIn
  for (var i = 0; i < ids.length; i += chunkSize) {
    final end = (i + chunkSize < ids.length) ? i + chunkSize : ids.length;
    final chunk = ids.sublist(i, end);
    final snap = await firestore
        .collection('players')
        .where(FieldPath.documentId, whereIn: chunk)
        .get();
    result.addAll(snap.docs.map((d) => PlayerModel.fromFirestore(d)));
  }
  return result;
}
