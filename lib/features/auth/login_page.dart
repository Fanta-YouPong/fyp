import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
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
        const SizedBox(height: AppSpacing.lg),
        // L'INGRESSO DI CHI HA COMPRATO SUL SITO.
        //
        // Sul sito si entra con un link via email e non si sceglie nessuna
        // password: chi ha pagato ha un account Firebase valido, con l'email
        // già verificata, e nessuna credenziale utilizzabile qui. Senza questa
        // riga trova due porte chiuse — «Credenziali non valide» e «Email già
        // registrata» — e nessuna delle due gli dice cosa fare. È già successo
        // su un pagamento vero.
        //
        // Porta alla STESSA pagina di «Password dimenticata?», e non è
        // pigrizia: il meccanismo Firebase è identico, e due schermate che
        // fanno la stessa cosa divergerebbero sul testo dell'esito — che è
        // proprio la parte che non deve mai rivelare se l'indirizzo esiste.
        Center(
          child: TextButton(
            onPressed: () => context.push('/forgot-password'),
            child: const Text('Hai acquistato sul sito? Imposta la password'),
          ),
        ),
      ],
      footer: TextButton(
        onPressed: () => context.push('/register'),
        child: Text.rich(
          TextSpan(
            text: 'Non hai una squadra? ',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
              fontWeight: FontWeight.w400,
            ),
            children: const [
              TextSpan(
                text: 'Registrati',
                style: TextStyle(
                  color: AppColors.brandBlue,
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
