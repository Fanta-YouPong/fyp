import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../../../core/models/player_model.dart';

/// Nome mostrato quando l'anagrafica di un atleta tolto non si riesce a
/// leggere: l'avviso resta, perché il fatto che conta è che la formazione è
/// cambiata, non il nome.
const String kNomeAtletaSconosciuto = 'Atleta non più disponibile';

/// Atleti tolti dalla formazione perché non sono più nella rosa (#126).
///
/// Lo scrive il backend (gestfyp#234) su `users/{uid}/lineups/current` come
/// `rimossiDallaRosa: {titolari: [id], panchina: [id], at: Timestamp}`, e
/// sparisce al successivo `saveLineup`. Lo stesso modello descrive anche gli
/// scarti fatti dal client su una formazione salvata prima di quel deploy, che
/// non ha il campo: lì [at] è null.
class RimossiDallaRosa extends Equatable {
  const RimossiDallaRosa({
    this.titolari = const [],
    this.panchina = const [],
    this.at,
  });

  final List<String> titolari;
  final List<String> panchina;
  final DateTime? at;

  bool get isEmpty => titolari.isEmpty && panchina.isEmpty;

  /// Identifica l'evento per il «già visto» su questo dispositivo.
  ///
  /// Con [at] vale l'istante del server: è lui a dire che c'è stato un evento
  /// nuovo. Senza, valgono gli id (ordinati): la stessa formazione incoerente
  /// riletta a ogni apertura non deve riproporre l'avviso.
  String get chiave {
    final istante = at;
    if (istante != null) return 'at:${istante.millisecondsSinceEpoch}';
    final ids = [...titolari, ...panchina]..sort();
    return 'ids:${ids.join(',')}';
  }

  /// Lettura TOLLERANTE del campo: i documenti vecchi non lo hanno, e un
  /// valore di forma inattesa non deve far fallire il caricamento della
  /// formazione. Restituisce null se non c'è niente da segnalare.
  static RimossiDallaRosa? daFirestore(Object? raw) {
    if (raw is! Map) return null;
    List<String> ids(Object? v) =>
        v is List ? v.whereType<String>().toList() : const <String>[];
    final at = switch (raw['at']) {
      final Timestamp t => t.toDate(),
      final DateTime d => d,
      _ => null,
    };
    final r = RimossiDallaRosa(
      titolari: ids(raw['titolari']),
      panchina: ids(raw['panchina']),
      at: at,
    );
    return r.isEmpty ? null : r;
  }

  @override
  List<Object?> get props => [titolari, panchina, at];
}

/// `lineups/current` come lo legge il servizio della formazione.
class FormazioneCorrente {
  const FormazioneCorrente({
    required this.titolari,
    required this.panchina,
    this.rimossiDallaRosa,
  });

  final List<String> titolari;
  final List<String> panchina;

  /// Assente nei documenti vecchi e dopo ogni `saveLineup`.
  final RimossiDallaRosa? rimossiDallaRosa;
}

/// Ricostruisce la formazione dalla rosa CORRENTE: ogni id che non è in rosa
/// viene scartato, così un atleta che non è più in rosa non compare mai come
/// titolare. Gli scarti si sommano a quelli dichiarati dal server
/// ([dalServer]); un id che nel frattempo è tornato in rosa non si segnala,
/// perché il motivo dell'avviso («non è più nella tua rosa») sarebbe falso.
({
  List<PlayerModel> titolari,
  List<PlayerModel> panchina,
  RimossiDallaRosa? rimossi,
})
riconciliaFormazione({
  required List<PlayerModel> roster,
  required List<String> titolariIds,
  required List<String> panchinaIds,
  required RimossiDallaRosa? dalServer,
}) {
  final byId = {for (final p in roster) p.id: p};
  List<PlayerModel> inRosa(List<String> ids) =>
      ids.map((id) => byId[id]).whereType<PlayerModel>().toList();
  List<String> fuoriRosa(List<String> server, List<String> locali) =>
      {...server, ...locali}.where((id) => !byId.containsKey(id)).toList();

  final rimossi = RimossiDallaRosa(
    titolari: fuoriRosa(dalServer?.titolari ?? const [], titolariIds),
    panchina: fuoriRosa(dalServer?.panchina ?? const [], panchinaIds),
    at: dalServer?.at,
  );
  return (
    titolari: inRosa(titolariIds),
    panchina: inRosa(panchinaIds),
    rimossi: rimossi.isEmpty ? null : rimossi,
  );
}

/// Ciò che l'avviso mostra: i NOMI degli atleti tolti, divisi fra titolari e
/// panchina, e la [chiave] dell'evento per il «già visto».
class AvvisoRimossi extends Equatable {
  const AvvisoRimossi({
    required this.titolari,
    required this.panchina,
    required this.chiave,
  });

  final List<String> titolari;
  final List<String> panchina;
  final String chiave;

  int get totale => titolari.length + panchina.length;

  @override
  List<Object?> get props => [titolari, panchina, chiave];
}
