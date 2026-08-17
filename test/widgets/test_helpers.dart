import 'package:flutter/material.dart';
import 'package:fyp/core/models/player_model.dart';

/// Giocatore di test con avatarUrl VUOTO: PlayerAvatarCircle usa il fallback
/// alle iniziali e nessun test tocca la rete.
PlayerModel testPlayer({
  String id = 'p1',
  String nome = 'Mario Rossi',
  int categoria = 1,
  int rank = 10,
  int prezzo = 30,
  double punteggioMedio = 0,
  String sesso = 'M',
}) {
  return PlayerModel(
    id: id,
    nome: nome,
    categoria: categoria,
    rank: rank,
    prezzo: prezzo,
    punteggioMedio: punteggioMedio,
    sesso: sesso,
    dataNascita: DateTime(2000, 1, 1),
    avatarUrl: '',
  );
}

/// Host minimale con il tema dell'app per i widget test.
Widget testApp(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme,
    home: Scaffold(body: child),
  );
}
