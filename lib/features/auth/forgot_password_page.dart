import 'package:flutter/material.dart';

import '../../core/services/auth_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/status_banner.dart';
import 'widgets/auth_scaffold.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailController = TextEditingController();
  late final AuthService _authService;
  bool _didInitDeps = false;

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitDeps) {
      _authService = AuthServiceScope.of(context);
      _didInitDeps = true;
    }
  }

  Future<void> _resetPassword() async {
    if (_emailController.text.isEmpty) {
      setState(() => _errorMessage = 'Inserisci il tuo indirizzo email.');
      return;
    }
    if (!Validators.isValidEmail(_emailController.text)) {
      setState(() => _errorMessage = 'Inserisci un\'email valida.');
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      await _authService.sendPasswordResetEmail(_emailController.text.trim());
      setState(() => _successMessage = 'Controlla la posta (e lo spam).');
    } catch (e) {
      setState(() => _errorMessage = friendlyError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Recupera la password',
      subtitle:
          'Inserisci l\'email associata al tuo account per ricevere un link '
          'di ripristino.',
      showBack: true,
      formChildren: [
        if (_errorMessage != null) AuthErrorBanner(message: _errorMessage!),
        if (_successMessage != null) ...[
          StatusBanner(
            kind: StatusKind.success,
            title: 'Email inviata',
            message: _successMessage,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        CustomTextField(
          controller: _emailController,
          label: 'Email',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          // Campo unico del form: "Fatto" invia direttamente.
          textInputAction: TextInputAction.done,
          onSubmitted: _isLoading ? null : _resetPassword,
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton(
          onPressed: _isLoading ? null : _resetPassword,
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
              : const Text('Invia link di ripristino'),
        ),
      ],
    );
  }
}
