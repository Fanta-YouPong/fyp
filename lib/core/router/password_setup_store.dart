import 'package:shared_preferences/shared_preferences.dart';

/// Il marcatore DUREVOLE dell'iscrizione che ha aperto la sessione e non ha
/// ancora scelto una password.
///
/// ── PERCHE' NON BASTAVA LA MEMORIA ──────────────────────────────────────────
///
/// Il contenimento sull'iscrizione nasceva da due sorgenti: una dichiarata dal
/// flusso (un campo di [AuthNotifier]) e una letta dai `providerData`
/// dell'utente. La prima muore con il processo — l'indietro sulla schermata
/// dell'iscrizione chiude l'activity, e al rientro Android riavvia l'app da
/// `main()` con il campo di nuovo a `false`. La seconda chiedeva:
///
///     user.providerData.any((p) => p.providerId == 'password')
///
/// che NON e' la domanda giusta. Firebase elenca il provider `password` per
/// qualunque account con un'email, anche creato dall'Admin SDK con
/// `createUser({email})` e nessuna password: verificato in produzione su un
/// account di collaudo, `providerData: ["password"]` e `passwordHash` assente.
/// Quella sorgente rispondeva quindi «la password c'e'» proprio per le persone
/// per cui esiste — tutti gli account creati lato server.
///
/// Morte entrambe, la guardia si apriva e si finiva dentro l'app con un
/// account senza credenziali: non ci si rientra piu' se non dal ripristino
/// password, e il cambio password dal profilo chiede quella attuale, che non
/// c'e'.
///
/// ── COSA SI SCRIVE, E QUANDO ────────────────────────────────────────────────
///
/// L'uid, e solo quando e' noto: prima del custom token non esiste sessione, e
/// quindi non c'e' niente da contenere. Legare il marcatore all'uid evita che
/// un'iscrizione interrotta contenga la persona diversa che si autentica dopo
/// sullo stesso dispositivo.
///
/// Iniettabile come [ProfileStateReader] e per lo stesso motivo: le prove
/// devono poter esercitare la politica senza `shared_preferences`.
abstract interface class PasswordSetupStore {
  /// Registra che [uid] ha una sessione senza password.
  Future<void> segna(String uid);

  /// `true` se [uid] e' quello registrato.
  Future<bool> inSospesoPer(String uid);

  /// La password c'e', oppure la sessione e' finita: il marcatore sparisce.
  Future<void> pulisci();
}

/// L'implementazione vera, su `shared_preferences`.
class SharedPrefsPasswordSetupStore implements PasswordSetupStore {
  const SharedPrefsPasswordSetupStore();

  /// Chiave unica. Il valore e' l'uid, mai un booleano: un `true` orfano non
  /// saprebbe dire A CHI si riferisce.
  static const String chiave = 'iscrizione.password_in_sospeso.uid';

  @override
  Future<void> segna(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chiave, uid);
  }

  @override
  Future<bool> inSospesoPer(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(chiave) == uid;
  }

  @override
  Future<void> pulisci() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(chiave);
  }
}
