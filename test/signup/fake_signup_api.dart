import 'dart:async';

import 'package:fyp/core/router/auth_notifier.dart';
import 'package:fyp/features/signup/signup_service.dart';

/// Servizio finto: registra COSA è stato chiesto, in che ordine, e lascia al
/// test decidere l'esito di ogni passo.
class FakeSignupApi implements SignupApi {
  final List<String> richieste = [];
  final List<(String, String)> verifiche = [];
  final List<String> token = [];
  final List<String> password = [];
  int uscite = 0;

  /// Diario di TUTTE le chiamate, per verificare l'ordine con il tracker.
  final List<String> diario = [];

  Object? erroreRichiesta;
  Object? erroreVerifica;
  Object? erroreToken;
  Object? errorePassword;

  /// Se valorizzato, la richiesta resta appesa finché il test non lo
  /// completa: è l'unico modo deterministico di osservare l'attesa.
  Completer<void>? cancelloRichiesta;
  Completer<void>? cancelloVerifica;

  @override
  Future<void> richiediCodice(String email) async {
    richieste.add(email);
    diario.add('richiedi');
    if (cancelloRichiesta != null) await cancelloRichiesta!.future;
    if (erroreRichiesta != null) throw erroreRichiesta!;
  }

  @override
  Future<String> verificaCodice({
    required String email,
    required String code,
  }) async {
    verifiche.add((email, code));
    diario.add('verifica');
    if (cancelloVerifica != null) await cancelloVerifica!.future;
    if (erroreVerifica != null) throw erroreVerifica!;
    return 'token-$code';
  }

  @override
  Future<void> accediConToken(String t) async {
    token.add(t);
    diario.add('token');
    if (erroreToken != null) throw erroreToken!;
  }

  @override
  Future<void> impostaPassword(String p) async {
    password.add(p);
    diario.add('password');
    if (errorePassword != null) throw errorePassword!;
  }

  @override
  Future<void> esci() async {
    uscite++;
    diario.add('esci');
  }
}

/// Tracker finto: annota le dichiarazioni nello stesso diario dell'API, così
/// una prova può verificare che «inizia» preceda il token.
class FakeTracker implements PasswordSetupTracker {
  FakeTracker([this.diario]);

  final List<String>? diario;
  int inizi = 0;
  int conclusioni = 0;
  bool get pendente => inizi > conclusioni;

  @override
  void iniziaImpostazionePassword() {
    inizi++;
    diario?.add('inizia');
  }

  @override
  void concludiImpostazionePassword() {
    conclusioni++;
    diario?.add('concludi');
  }
}
