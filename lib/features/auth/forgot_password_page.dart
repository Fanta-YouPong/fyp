import 'package:flutter/material.dart';

import '../../core/services/auth_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/status_banner.dart';
import 'widgets/auth_scaffold.dart';

/// L'esito mostrato dopo la richiesta, SEMPRE lo stesso.
///
/// Condizionale di proposito — «se esiste un account» — perché questa
/// schermata non deve poter rispondere alla domanda «questo indirizzo è
/// iscritto?». Un esito che cambia a seconda dell'esistenza dell'account la
/// trasforma in un elenco interrogabile di chi è registrato e, siccome il sito
/// vende prima che l'app esista, di chi ha pagato.
///
/// La metà server della stessa difesa è in `AuthService.sendPasswordResetEmail`,
/// che assorbe `user-not-found`: senza quella, questo testo sarebbe una
/// promessa smentita dal ramo d'errore appena sotto.
const String kEsitoLinkPasswordGenerico =
    'Se esiste un account con questo indirizzo, riceverai le istruzioni per '
    'impostare la password. Controlla anche lo spam.';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, PasswordResetSender? service})
    : _service = service;

  /// Iniettabile per i test: in produzione arriva da [AuthServiceScope].
  final PasswordResetSender? _service;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailController = TextEditingController();
  late final PasswordResetSender _authService;
  bool _didInitDeps = false;

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitDeps) {
      _authService = widget._service ?? AuthServiceScope.of(context);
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
      setState(() => _successMessage = kEsitoLinkPasswordGenerico);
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
      // Il titolo copre le DUE persone che arrivano qui: chi la password l'ha
      // dimenticata, e chi non ne ha mai avuta una perché ha comprato sul
      // sito, dove si entra con un link via email. «Recupera la password» era
      // falso per la seconda, e proprio quella è la persona che rischia di
      // concludere di non avere un account.
      title: 'Imposta la password',
      subtitle:
          'Scrivi l\'email del tuo account: ti mandiamo il link per '
          'sceglierla. Vale sia se l\'hai dimenticata, sia se hai acquistato '
          'sul sito e non l\'hai mai impostata.',
      showBack: true,
      formChildren: [
        if (_errorMessage != null) AuthErrorBanner(message: _errorMessage!),
        if (_successMessage != null) ...[
          StatusBanner(
            // «Controlla la posta», non «Email inviata»: il secondo
            // affermerebbe un invio che qui non possiamo confermare senza
            // dire, con ciò stesso, che l'indirizzo è registrato.
            kind: StatusKind.success,
            title: 'Controlla la posta',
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
              : const Text('Invia il link'),
        ),
      ],
    );
  }
}
