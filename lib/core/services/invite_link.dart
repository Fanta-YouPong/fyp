/// Trasporto dei link d'invito, lato client.
///
/// COSA NON È. Un link non autorizza niente. Tutto ciò che c'è qui dentro
/// serve a portare un token opaco fino a `resolveLeagueInvite`, che è l'unico
/// posto dove si decide qualcosa. Un token ben formato non significa invito
/// valido, e un token malformato si scarta subito solo per non fare un giro di
/// rete inutile.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// Segmento di rotta della pagina di conferma invito.
const String kInvitePathPrefix = '/invito';

/// Location interna dell'app per un invito.
String leagueInviteLocation(String inviteId) => '$kInvitePathPrefix/$inviteId';

/// Caratteri ammessi in un token: alfanumerici, trattino e underscore
/// (base64url senza padding). Vale come filtro di forma, non di validità.
final RegExp _formaToken = RegExp(r'^[A-Za-z0-9_-]{16,64}$');

/// `true` se la stringa ha la FORMA di un token d'invito.
bool inviteIdBenFormato(String? raw) =>
    raw != null && _formaToken.hasMatch(raw);

/// Estrae il token d'invito da un URI, qualunque forma abbia.
///
/// Le tre forme convivono per una ragione precisa:
/// - `https://<host>/invito/<token>` è il link che gira nelle chat e che il
///   sito userà per rimandare in app dopo l'onboarding;
/// - `fyp://invite/<token>` è lo schema custom, l'unico che funziona senza
///   associazione di dominio in produzione;
/// - `?invite=<token>` è la via di ritorno da un flusso web che ha già una
///   sua path (per esempio il redirect dopo il pagamento), dove aggiungere un
///   parametro è l'unica cosa che si può fare senza toccare la rotta.
///
/// Restituisce `null` se non c'è un token ben formato: la pagina di conferma
/// mostrerà «invito non valido» invece di interrogare il server a vuoto.
String? inviteIdFromUri(Uri uri) {
  final segmenti = uri.pathSegments
      .where((s) => s.isNotEmpty)
      .toList(growable: false);

  // .../invito/<token> oppure .../invite/<token>, a qualsiasi profondità:
  // il sito potrebbe servirlo sotto un prefisso di lingua o di campagna.
  for (var i = 0; i < segmenti.length - 1; i++) {
    final s = segmenti[i].toLowerCase();
    if (s == 'invito' || s == 'invite') {
      final candidato = segmenti[i + 1];
      if (inviteIdBenFormato(candidato)) return candidato;
      return null;
    }
  }

  // fyp://invite/<token> — con lo schema custom l'host mangia il primo
  // segmento, quindi «invite» arriva in uri.host e non nel path.
  final host = uri.host.toLowerCase();
  if ((host == 'invite' || host == 'invito') && segmenti.length == 1) {
    return inviteIdBenFormato(segmenti.first) ? segmenti.first : null;
  }

  final query =
      uri.queryParameters['invite'] ?? uri.queryParameters['inviteId'];
  return inviteIdBenFormato(query) ? query : null;
}

/// Contesto d'invito messo da parte in attesa che l'utente possa usarlo.
class PendingInvite {
  const PendingInvite({required this.inviteId, required this.savedAt});

  final String inviteId;
  final DateTime savedAt;
}

/// Conserva l'invito che l'utente ha aperto ma non ha ancora potuto accettare.
///
/// PERCHÉ ESISTE, dato che le notifiche ne hanno già uno. Quello di
/// [NotificationNavigationService] vive in memoria, scade in due minuti e si
/// azzera al logout: giusto per una notifica, sbagliato qui. Un invito deve
/// sopravvivere esattamente alle cose che lo distruggerebbero:
///
/// - chi tocca il link spesso NON ha ancora un account, quindi il contesto
///   deve attraversare registrazione e onboarding;
/// - se non è abbonato passerà dal sito e da un pagamento, e tornerà minuti o
///   ore dopo, magari dopo aver chiuso l'app;
/// - il ritorno dal web può arrivare su un processo nuovo, quindi la memoria
///   di processo non basta.
///
/// Da qui la persistenza su disco e la scadenza lunga. NON è uno stato di cui
/// fidarsi: dice solo «prova a riaprire questo token», e la validità la
/// ristabilisce il server ogni volta.
abstract class PendingInviteStore {
  Future<void> salva(String inviteId);
  Future<PendingInvite?> leggi();
  Future<void> pulisci();
}

/// Quanto a lungo un invito messo da parte resta valido. Copre con margine il
/// giro «sito → pagamento → ritorno in app» anche se interrotto e ripreso il
/// giorno dopo; oltre, riaprire da solo una pagina d'invito dimenticata
/// sarebbe una sorpresa, non un servizio.
const Duration kPendingInviteTtl = Duration(days: 7);

/// Implementazione su [SharedPreferences] (già dipendenza del progetto per il
/// deviceId: nessun pacchetto nuovo).
class SharedPreferencesInviteStore implements PendingInviteStore {
  SharedPreferencesInviteStore({SharedPreferences? prefs})
    : _prefsOverride = prefs;

  final SharedPreferences? _prefsOverride;

  static const _chiaveToken = 'pending_invite_id';
  static const _chiaveData = 'pending_invite_saved_at';

  Future<SharedPreferences> get _prefs async =>
      _prefsOverride ?? await SharedPreferences.getInstance();

  @override
  Future<void> salva(String inviteId) async {
    if (!inviteIdBenFormato(inviteId)) return;
    final p = await _prefs;
    await p.setString(_chiaveToken, inviteId);
    await p.setInt(_chiaveData, DateTime.now().millisecondsSinceEpoch);
  }

  @override
  Future<PendingInvite?> leggi() async {
    final p = await _prefs;
    final token = p.getString(_chiaveToken);
    final ms = p.getInt(_chiaveData);
    if (token == null || ms == null) return null;
    final savedAt = DateTime.fromMillisecondsSinceEpoch(ms);
    if (DateTime.now().difference(savedAt) > kPendingInviteTtl) {
      await pulisci();
      return null;
    }
    return PendingInvite(inviteId: token, savedAt: savedAt);
  }

  @override
  Future<void> pulisci() async {
    final p = await _prefs;
    await p.remove(_chiaveToken);
    await p.remove(_chiaveData);
  }
}

/// Store in memoria: per i test e per le piattaforme in cui la persistenza non
/// serve (l'URL del browser è già il contesto).
class MemoryInviteStore implements PendingInviteStore {
  PendingInvite? _corrente;

  @override
  Future<void> salva(String inviteId) async {
    if (!inviteIdBenFormato(inviteId)) return;
    _corrente = PendingInvite(inviteId: inviteId, savedAt: DateTime.now());
  }

  @override
  Future<PendingInvite?> leggi() async {
    final c = _corrente;
    if (c == null) return null;
    if (DateTime.now().difference(c.savedAt) > kPendingInviteTtl) {
      _corrente = null;
      return null;
    }
    return c;
  }

  @override
  Future<void> pulisci() async {
    _corrente = null;
  }
}
