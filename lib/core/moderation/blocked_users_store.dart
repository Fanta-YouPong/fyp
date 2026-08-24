import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Utenti che questo dispositivo ha scelto di non vedere.
///
/// **Che cosa È.** Un elenco di `uid` tenuto SUL DISPOSITIVO. Dove compare un
/// nome, una squadra o una foto scelti da un'altra persona, un utente bloccato
/// viene mostrato come «Utente bloccato» con un'iniziale neutra.
///
/// **Che cosa NON È, e va detto anche all'utente.** Non è una segnalazione,
/// non rimuove nulla per gli altri, non impedisce all'altra persona di vedere
/// te, e non attraversa i dispositivi: cambiando telefono l'elenco riparte
/// vuoto. Un blocco che facesse quelle cose sarebbe una scrittura sul server,
/// e il server delle leghe e della classifica vive in un'altra repo.
///
/// **Perché il mascheramento e non la sparizione.** In classifica le posizioni
/// sono calcolate dal server con dense ranking: togliere una riga farebbe
/// leggere «1, 2, 4» come se qualcuno fosse stato squalificato, e rinumerare
/// sarebbe raccontare una classifica che non esiste. Il punteggio è un fatto
/// di gioco; il nome è la parte che si può scegliere e quindi la parte che si
/// può abusare. Si nasconde quella.
///
/// **Perché `shared_preferences` e non Firestore.** È già una dipendenza
/// dichiarata e motivata (il deviceId delle notifiche), e questo dato è
/// per-dispositivo per definizione. Nessun pacchetto nuovo.
class BlockedUsersStore extends ChangeNotifier {
  BlockedUsersStore({SharedPreferences? prefs}) : _prefsOverride = prefs;

  static const _chiave = 'utenti_bloccati';

  final SharedPreferences? _prefsOverride;
  Set<String> _uid = <String>{};
  bool _caricato = false;

  /// Gli `uid` bloccati. Vuoto finché [carica] non ha finito: un elenco vuoto
  /// mostra tutto, che è il comportamento giusto mentre non si sa ancora.
  Set<String> get uid => Set.unmodifiable(_uid);

  bool get caricato => _caricato;

  int get quanti => _uid.length;

  bool bloccato(String? uid) =>
      uid != null && uid.isNotEmpty && _uid.contains(uid);

  Future<SharedPreferences> get _prefs async =>
      _prefsOverride ?? await SharedPreferences.getInstance();

  Future<void> carica() async {
    try {
      final p = await _prefs;
      _uid = (p.getStringList(_chiave) ?? const <String>[]).toSet();
    } catch (_) {
      // Preferenze illeggibili: si prosegue mostrando tutto. Un blocco che
      // non si riesce a leggere non deve impedire di usare l'app.
      _uid = <String>{};
    }
    _caricato = true;
    notifyListeners();
  }

  Future<void> blocca(String uid) async {
    if (uid.isEmpty || _uid.contains(uid)) return;
    _uid = {..._uid, uid};
    notifyListeners();
    await _salva();
  }

  Future<void> sblocca(String uid) async {
    if (!_uid.contains(uid)) return;
    _uid = {..._uid}..remove(uid);
    notifyListeners();
    await _salva();
  }

  Future<void> _salva() async {
    try {
      final p = await _prefs;
      await p.setStringList(_chiave, _uid.toList());
    } catch (_) {
      // La scrittura può fallire: l'elenco resta valido per questa sessione.
    }
  }
}

/// Espone [BlockedUsersStore] all'albero, sullo stile degli altri scope
/// dell'app: nessun singleton mutabile globale.
class BlockedUsersScope extends InheritedNotifier<BlockedUsersStore> {
  const BlockedUsersScope({
    super.key,
    required BlockedUsersStore store,
    required super.child,
  }) : super(notifier: store);

  /// `null` fuori dallo scope: chiamabile da qualunque widget senza obbligare
  /// ogni test a montare lo scope.
  static BlockedUsersStore? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BlockedUsersScope>()?.notifier;

  static bool isBloccato(BuildContext context, String? uid) =>
      maybeOf(context)?.bloccato(uid) ?? false;
}

/// Etichetta mostrata al posto di un nome scelto dall'utente bloccato.
const String kEtichettaUtenteBloccato = 'Utente bloccato';

/// Il nome da mostrare per [uid]: quello vero, o l'etichetta neutra.
///
/// Una funzione sola, usata ovunque compaia un nome altrui, perché il blocco
/// mascherato in tre schermate su quattro non è un blocco.
String nomeMascherato(BuildContext context, String? uid, String nome) =>
    BlockedUsersScope.isBloccato(context, uid)
    ? kEtichettaUtenteBloccato
    : nome;

/// L'URL dell'immagine da mostrare: vuoto se l'utente è bloccato, così
/// l'avatar ripiega sulle iniziali dell'etichetta neutra.
String urlMascherato(BuildContext context, String? uid, String url) =>
    BlockedUsersScope.isBloccato(context, uid) ? '' : url;
