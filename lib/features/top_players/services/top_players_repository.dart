import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/models/fantagiornata_model.dart';
import '../models/top_player_row.dart';

/// Chip della pagina "Migliori giocatori" (piano v3 §12).
enum TopChip { giornata, acquistati, schierati, media }

/// Filtri combinabili della pagina. La fascia richiede il sesso (la UI
/// mostra le fasce solo dopo aver scelto M/F): il filtro più specifico
/// vince (sf > sc > sesso), come previsto dalla matrice di indici.
class TopFilters {
  const TopFilters({
    this.sesso,
    this.categoria,
    this.fascia,
    this.soloConVoto = false,
    this.search = '',
  });

  final String? sesso; // 'M' | 'F'
  final int? categoria; // richiede sesso
  final String? fascia; // label (richiede sesso)
  final bool soloConVoto;
  final String search;

  bool get hasSearch => search.trim().length >= 2;

  TopFilters copyWith({
    String? Function()? sesso,
    int? Function()? categoria,
    String? Function()? fascia,
    bool? soloConVoto,
    String? search,
  }) {
    return TopFilters(
      sesso: sesso != null ? sesso() : this.sesso,
      categoria: categoria != null ? categoria() : this.categoria,
      fascia: fascia != null ? fascia() : this.fascia,
      soloConVoto: soloConVoto ?? this.soloConVoto,
      search: search ?? this.search,
    );
  }
}

/// Pagina di risultati con il cursore per il blocco successivo.
class TopPage {
  const TopPage({required this.rows, this.cursore, required this.hasMore});

  final List<TopPlayerRow> rows;
  final DocumentSnapshot? cursore;
  final bool hasMore;
}

/// Datasource della pagina: query Firestore PAGINATE a cursori (blocchi
/// da 20), MAI full-scan del listino (vietato riusare la cache del
/// mercato). Le combinazioni di filtri corrispondono alla matrice di
/// indici deployata (sortKeys con parità globale nella chiave).
class TopPlayersRepository {
  TopPlayersRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const pageSize = 20;

  Future<List<FantagiornataModel>> giornateCalcolate() async {
    final snap = await _firestore
        .collection('fantagiornate')
        .where('stato', isEqualTo: 'calcolata')
        .orderBy('dataInizio')
        .get();
    return snap.docs.map(FantagiornataModel.fromFirestore).toList();
  }

  /// Applica alla query il filtro di uguaglianza più specifico.
  Query<Map<String, dynamic>> _applicaFiltri(
    Query<Map<String, dynamic>> q,
    TopFilters f,
  ) {
    if (f.sesso != null && f.fascia != null) {
      return q.where('sf', isEqualTo: '${f.sesso}|${f.fascia}');
    }
    if (f.sesso != null && f.categoria != null) {
      return q.where('sc', isEqualTo: '${f.sesso}|${f.categoria}');
    }
    if (f.sesso != null) return q.where('sesso', isEqualTo: f.sesso);
    return q;
  }

  /// Carica un blocco per la chip corrente. Con la RICERCA attiva
  /// l'ordinamento passa ad alfabetico (nomeLower) sui token di
  /// prefisso: il valore della chip resta visibile sulle card.
  Future<TopPage> fetchPage({
    required TopChip chip,
    required String gid,
    required TopFilters filters,
    DocumentSnapshot? startAfter,
  }) async {
    Query<Map<String, dynamic>> q;
    final bool daResults = chip == TopChip.giornata;

    if (daResults) {
      q = _firestore.collection('fantagiornate').doc(gid).collection('results');
    } else {
      q = _firestore.collection('players');
    }

    if (filters.hasSearch) {
      final token = filters.search.trim().toLowerCase();
      q = q.where('searchTokens', arrayContains: token);
      // In ricerca il solo filtro combinabile con l'indice è il sesso.
      if (filters.sesso != null) {
        q = q.where('sesso', isEqualTo: filters.sesso);
      }
      q = q.orderBy('nomeLower');
    } else {
      q = _applicaFiltri(q, filters);
      switch (chip) {
        case TopChip.giornata:
          if (filters.soloConVoto) {
            q = q.where('presente', isEqualTo: true);
          }
          q = q.orderBy('skVoto');
        case TopChip.media:
          // La media esclude chi non ha mai avuto voto (S.V. fuori dal
          // denominatore): hasVoto è sempre applicato.
          q = q.where('hasVoto', isEqualTo: true).orderBy('skMedia');
        case TopChip.acquistati:
          q = q.orderBy('skAcquisti');
        case TopChip.schierati:
          q = q.orderBy('skSchierati');
      }
    }

    // Solo atleti attivi (fyp#123): chi esce dal listino resta in `players`
    // con `isActive: false` e la publish gli scrive comunque le chiavi di
    // ordinamento. Il filtro è lato client per non chiedere un indice
    // composito per ogni chiave di ordinamento: si leggono blocchi da 20 e
    // si scartano i disattivati finché la pagina è piena o i documenti
    // finiscono. Il cursore è l'ultimo documento LETTO, anche se scartato,
    // quindi la pagina successiva riparte da lì: niente buchi né doppioni.
    final visibili = <DocumentSnapshot<Map<String, dynamic>>>[];
    DocumentSnapshot? cursore = startAfter;
    var hasMore = true;
    while (visibili.length < pageSize && hasMore) {
      final blocco = cursore == null ? q : q.startAfterDocument(cursore);
      final snap = await blocco.limit(pageSize).get();
      // `docs` crea wrapper nuovi a ogni accesso: si legge una volta sola e
      // si ragiona per indice, non per identità.
      final docs = snap.docs;
      hasMore = docs.length >= pageSize;
      for (var i = 0; i < docs.length; i++) {
        final d = docs[i];
        cursore = d;
        if (!_attivo(d.data())) continue;
        visibili.add(d);
        if (visibili.length == pageSize) {
          // Pagina piena a metà blocco: dopo il cursore restano documenti.
          if (i < docs.length - 1) hasMore = true;
          break;
        }
      }
    }

    var rows = visibili
        .map(
          (d) => daResults
              ? TopPlayerRow.fromResultDoc(d)
              : TopPlayerRow.fromPlayerDoc(d),
        )
        .toList();

    // Variazione rispetto alla giornata precedente: solo per la chip di
    // giornata e SOLO per la pagina visibile (letture mirate ≤ 20).
    if (chip == TopChip.giornata && rows.isNotEmpty) {
      rows = await _conVariazioni(gid, rows);
    }

    return TopPage(rows: rows, cursore: cursore, hasMore: hasMore);
  }

  /// Un documento senza `isActive` è attivo, come in
  /// `PlayerModel.fromFirestore` e nel backend: escluso solo `false`.
  /// Le righe di `results` non portano il campo e restano tutte.
  static bool _attivo(Map<String, dynamic> m) => m['isActive'] != false;

  Future<List<TopPlayerRow>> _conVariazioni(
    String gid,
    List<TopPlayerRow> rows,
  ) async {
    final giornate = await giornateCalcolate();
    final idx = giornate.indexWhere((g) => g.id == gid);
    if (idx <= 0) return rows; // prima giornata: nessun confronto

    final prevGid = giornate[idx - 1].id;
    final refs = rows
        .map(
          (r) => _firestore
              .collection('fantagiornate')
              .doc(prevGid)
              .collection('results')
              .doc(r.id),
        )
        .toList();
    // Nessuna API getAll lato client: letture puntuali della pagina.
    final prevSnaps = await Future.wait(refs.map((r) => r.get()));
    final prevVoti = <String, double?>{};
    for (final s in prevSnaps) {
      if (!s.exists) continue;
      final presente = s.get('presente') == true;
      prevVoti[s.id] = presente
          ? (s.get('votoFinale') as num?)?.toDouble()
          : null;
    }

    return [
      for (final r in rows)
        r.conVariazione(
          r.votoGiornata != null && prevVoti[r.id] != null
              ? double.parse(
                  (r.votoGiornata! - prevVoti[r.id]!).toStringAsFixed(1),
                )
              : null,
        ),
    ];
  }
}
