import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import 'fantagiornata_model.dart';
import 'schieramento_window.dart';

/// APERTURE PER UTENTE di mercato e formazione (gestfyp, `aperture.js`).
///
/// Due fonti:
/// - `aperture/{uid}`: le eccezioni personali concesse dall'amministratore
///   (`mercato.fino`, `formazione.{gid, fino}`) e l'ammissione alle aperture
///   ristrette (`ammesso.{mercato|formazione}`);
/// - `config/aperturaRistretta`: se mercato o formazione sono aperti solo a
///   un elenco di utenti (il flag; l'elenco non arriva mai al client).
///
/// Come la finestra e il mercato, è una PROIEZIONE: il permesso vero lo
/// concedono `saveRoster` e `saveLineup` con le stesse regole. Serve a non
/// mostrare chiuso a chi ha un'eccezione, e aperto a chi resta fuori.
class AperturePersonali extends Equatable {
  const AperturePersonali({
    this.mercatoFino,
    this.formazioneGid,
    this.formazioneFino,
    this.ammessoMercato = false,
    this.ammessoFormazione = false,
    this.mercatoRistretto = false,
    this.formazioneRistretta = false,
  });

  /// Nessuna apertura: le regole ordinarie valgono così come sono.
  static const assente = AperturePersonali();

  final DateTime? mercatoFino;
  final String? formazioneGid;
  final DateTime? formazioneFino;
  final bool ammessoMercato;
  final bool ammessoFormazione;
  final bool mercatoRistretto;
  final bool formazioneRistretta;

  factory AperturePersonali.daDocumenti(
    Map<String, dynamic>? personale,
    Map<String, dynamic>? ristretta,
  ) {
    DateTime? data(Object? v) => v is Timestamp ? v.toDate() : null;
    final p = personale ?? const {};
    final mercato = p['mercato'] is Map ? p['mercato'] as Map : const {};
    final formazione = p['formazione'] is Map
        ? p['formazione'] as Map
        : const {};
    final ammesso = p['ammesso'] is Map ? p['ammesso'] as Map : const {};
    return AperturePersonali(
      mercatoFino: data(mercato['fino']),
      formazioneGid: formazione['gid']?.toString(),
      formazioneFino: data(formazione['fino']),
      ammessoMercato: ammesso['mercato'] == true,
      ammessoFormazione: ammesso['formazione'] == true,
      mercatoRistretto: ristretta?['mercato'] == true,
      formazioneRistretta: ristretta?['formazione'] == true,
    );
  }

  bool _attiva(DateTime? fino, DateTime ora) =>
      fino != null && ora.isBefore(fino);

  /// Il mercato per QUESTO utente, a partire da quello ordinario
  /// ([apertoBase], con la sua scadenza [chiusuraBase]).
  ({bool aperto, DateTime? chiusuraAt}) mercatoPerUtente(
    bool apertoBase,
    DateTime? chiusuraBase,
    DateTime ora,
  ) {
    if (_attiva(mercatoFino, ora)) {
      // Il conto alla rovescia è quello della sua eccezione.
      return (aperto: true, chiusuraAt: mercatoFino);
    }
    if (apertoBase && mercatoRistretto && !ammessoMercato) {
      // Chiuso senza spiegazioni: nessun riferimento a chi è ammesso.
      return (aperto: false, chiusuraAt: null);
    }
    return (aperto: apertoBase, chiusuraAt: chiusuraBase);
  }

  /// La finestra di formazione per QUESTO utente.
  FinestraSchieramento applicaAllaFormazione(
    FinestraSchieramento base,
    List<FantagiornataModel> giornate,
    DateTime ora,
  ) {
    if (_attiva(formazioneFino, ora)) {
      for (final g in giornate) {
        if (g.id == formazioneGid && g.stato != StatoGiornata.calcolata) {
          // Deadline personale: la giornata è sua fino a `formazioneFino`.
          return FinestraSchieramento(
            aperta: true,
            motivo: MotivoFinestraSchieramento.apertaDaAdmin,
            giornataTarget: g,
            termine: formazioneFino,
          );
        }
      }
    }
    if (base.aperta && formazioneRistretta && !ammessoFormazione) {
      return FinestraSchieramento(
        aperta: false,
        motivo: MotivoFinestraSchieramento.chiusaDaAdmin,
        giornataTarget: base.giornataTarget,
        termine: base.termine,
      );
    }
    return base;
  }

  @override
  List<Object?> get props => [
    mercatoFino,
    formazioneGid,
    formazioneFino,
    ammessoMercato,
    ammessoFormazione,
    mercatoRistretto,
    formazioneRistretta,
  ];
}
