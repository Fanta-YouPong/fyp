import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/services/account_deletion_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/custom_text_field.dart';
import 'widgets/auth_scaffold.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.cancellazioneOverride});

  /// Servizio della cancellazione account. Serve solo ai test: in produzione
  /// la pagina costruisce il proprio.
  final AccountDeletionService? cancellazioneOverride;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  late final AuthService _authService;
  late final AccountDeletionService _cancellazione =
      widget.cancellazioneOverride ?? AccountDeletionService();
  bool _didInitDeps = false;

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitDeps) {
      _authService = AuthServiceScope.of(context);
      _didInitDeps = true;
    }
  }

  Future<void> _login() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      setState(() => _errorMessage = 'Compila email e password.');
      return;
    }
    if (!Validators.isValidEmail(_emailController.text)) {
      setState(() => _errorMessage = 'Inserisci un\'email valida.');
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await _authService.signInWithEmailAndPassword(
        _emailController.text.trim(),
        _passwordController.text,
      );
      await _annullaCancellazionePendente();
    } catch (e) {
      if (mounted) setState(() => _errorMessage = friendlyError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// ANNULLA LA CANCELLAZIONE, se ce n'è una in corso (#61).
  ///
  /// La pagina pubblica `/elimina-account` promette — e lo promette oggi, in
  /// produzione — che «per 30 giorni dalla richiesta basta **accedere di
  /// nuovo** all'app con lo stesso indirizzo: la richiesta viene annullata e
  /// l'account resta tuo». Non «accedi e poi confermi»: accedi. Perché quella
  /// frase sia vera, la chiamata deve stare QUI, sul login riuscito, e non
  /// dietro un pulsante che l'utente potrebbe non toccare mai.
  ///
  /// È sicura da chiamare sempre: senza richiesta pendente la callable
  /// risponde `annullata: false` e non solleva, quindi il caso normale — la
  /// grande maggioranza degli accessi — non cambia di una virgola.
  ///
  /// Annullare per sbaglio è difficile, e non per caso: quando la richiesta
  /// viene registrata il backend REVOCA le sessioni aperte senza disabilitare
  /// l'account Auth. Il prossimo accesso non è quindi un'app riaperta in
  /// tasca, è una password ridigitata.
  ///
  /// UN GUASTO QUI NON DEVE ROMPERE L'ACCESSO. L'utente è già autenticato: se
  /// la rete cade fra il login e questa chiamata, mandarlo alla schermata
  /// d'errore significherebbe togliergli l'accesso che ha appena ottenuto, e
  /// per un'operazione che riuscirà al prossimo tentativo. Si tace e si
  /// riprova al prossimo accesso, che è la stessa politica del ritentativo del
  /// profilo.
  Future<void> _annullaCancellazionePendente() async {
    bool annullata;
    try {
      annullata = await _cancellazione.annullaCancellazione();
    } catch (_) {
      return;
    }
    if (!annullata || !mounted) return;
    showAppSnack(
      context,
      'Bentornato: la richiesta di eliminazione è stata annullata e il tuo '
      'account resta tuo.',
      kind: SnackKind.success,
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final testo = tema.textTheme;
    final colori = tema.colorScheme;
    return AuthScaffold(
      title: 'Bentornato',
      showPublicSupport: true,
      subtitle: 'Accedi a FantaYouPong e gestisci la tua squadra.',
      formChildren: [
        if (_errorMessage != null) AuthErrorBanner(message: _errorMessage!),
        CustomTextField(
          controller: _emailController,
          label: 'Email',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: AppSpacing.lg),
        CustomTextField(
          controller: _passwordController,
          label: 'Password',
          icon: Icons.lock_outline,
          isPassword: true,
          // Ultimo campo: "Fatto" chiude la tastiera e accede, invece di
          // lasciare l'utente davanti a un form apparentemente inerte.
          textInputAction: TextInputAction.done,
          onSubmitted: _isLoading ? null : _login,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => context.push('/forgot-password'),
            child: const Text('Password dimenticata?'),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        FilledButton(
          onPressed: _isLoading ? null : _login,
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text('Accedi'),
        ),
      ],
      // L'UNICO altro ingresso: l'iscrizione con il codice via email.
      //
      // Non esiste una registrazione pubblica: chi non ha ancora una password
      // si è iscritto sul sito, e qui verifica di possedere quella casella
      // prima di sceglierla. Le due frasi sotto sono le sole che questa
      // schermata dice a chi non riesce a entrare.
      footer: TextButton(
        onPressed: () => context.push(kSignupPath),
        child: Text.rich(
          TextSpan(
            text: 'Prima volta nell\'app? ',
            style: testo.bodyLarge?.copyWith(color: colori.onSurfaceVariant),
            children: [
              TextSpan(
                text: 'Iscriviti',
                style: testo.bodyLarge?.copyWith(
                  color: colori.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
