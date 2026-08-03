import 'package:flutter/foundation.dart';

import '../constants/fyp_rules.dart';

/// SENTINELLA del disallineamento fra le regole del client e quelle del
/// server (X-03).
///
/// `FypRules` è uno specchio di `functions/validators.js` nel repo gestfyp, e
/// le due copie potevano divergere senza che nulla lo dicesse. Il server resta
/// l'autorità — una rosa non valida viene comunque rifiutata — ma un client
/// disallineato produce il difetto più difficile da diagnosticare: un
/// pulsante spento senza motivo visibile, o un salvataggio che fallisce
/// dopo che l'interfaccia lo aveva promesso.
///
/// PERCHÉ È GLOBALE. Il repo evita i singleton e usa gli InheritedWidget, per
/// una buona ragione: le dipendenze devono essere sostituibili nei test. Qui
/// però la condizione osservata non appartiene a una schermata né a una
/// sessione: è una proprietà della BUILD installata. Vale per tutta l'app,
/// non cambia navigando, e passarla di widget in widget significherebbe
/// attraversare mezzo albero per un caso che si spera non accada mai.
/// Resta comunque azzerabile ([reimposta]), così i test non si influenzano
/// a vicenda.
class RegoleSentinella {
  RegoleSentinella._();

  static final RegoleSentinella istanza = RegoleSentinella._();

  /// Firma ricevuta dal server quando NON coincide con la nostra; `null`
  /// quando tutto combacia o quando il server non l'ha ancora comunicata.
  final ValueNotifier<String?> firmaServerDivergente = ValueNotifier(null);

  bool get disallineato => firmaServerDivergente.value != null;

  /// Registra la firma che il server ha allegato a una risposta.
  ///
  /// Va chiamata con il valore GREZZO: la decisione su cosa sia un
  /// disallineamento sta in [FypRules.firmaDisallineata], che tratta
  /// l'assenza come «non lo so» e non come «è rotto».
  void registra(Object? firmaServer) {
    final divergente = FypRules.firmaDisallineata(firmaServer);
    final nuovo = divergente ? firmaServer as String : null;
    // Assegnare sempre farebbe notificare i listener a ogni salvataggio anche
    // quando non è cambiato nulla.
    if (firmaServerDivergente.value != nuovo) {
      firmaServerDivergente.value = nuovo;
    }
  }

  /// Azzera lo stato. Serve ai test, e a un eventuale logout.
  void reimposta() => firmaServerDivergente.value = null;

  /// Messaggio per l'utente, o `null` se non c'è nulla da dire.
  String? get avviso {
    final f = firmaServerDivergente.value;
    if (f == null) return null;
    return 'Questa versione dell\'app usa regole di gioco diverse da quelle '
        'del server: aggiornala. Finché non lo fai, alcuni limiti mostrati '
        'qui potrebbero non corrispondere a quelli applicati davvero.';
  }
}
