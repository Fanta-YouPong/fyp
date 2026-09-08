import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/custom_text_field.dart';
import 'widgets/auth_scaffold.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  late final AuthService _authService;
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
        _passwordController.text.trim(),
      );
    } catch (e) {
      setState(() => _errorMessage = friendlyError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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
