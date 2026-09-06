import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/router/auth_notifier.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/custom_text_field.dart';
import 'widgets/auth_scaffold.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _usernameController = TextEditingController();
  final _teamNameController = TextEditingController();
  late final AuthService _authService;
  bool _didInitDeps = false;
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = false;
  String? _errorMessage;
  Uint8List? _profileImageBytes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitDeps) {
      _authService = AuthServiceScope.of(context);
      _didInitDeps = true;
    }
  }

  Future<void> _register() async {
    if (_emailController.text.isEmpty ||
        _passwordController.text.isEmpty ||
        _confirmPasswordController.text.isEmpty ||
        _usernameController.text.isEmpty ||
        _teamNameController.text.isEmpty) {
      setState(() => _errorMessage = 'Compila tutti i campi obbligatori.');
      return;
    }

    if (!Validators.isValidEmail(_emailController.text)) {
      setState(() => _errorMessage = 'Inserisci un\'email valida.');
      return;
    }

    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _errorMessage = 'Le password non coincidono.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // Catturato PRIMA del gap async, e dichiarato PRIMA di creare l'account:
    // `createUserWithEmailAndPassword` fa emettere subito il nuovo uid, e da
    // quell'istante fino alla scrittura di `users/{uid}` l'utente è
    // «autenticato senza profilo». Senza questa dichiarazione la guardia lo
    // manderebbe su /attivazione — a farsi dire che non ha comprato niente —
    // oppure su /onboarding, dove l'unico pulsante scriverebbe su un documento
    // che non esiste ancora. Si resta qui, con questo indicatore, finché il
    // profilo non c'è davvero.
    final auth = AuthScope.of(context);
    auth.iniziaCreazioneProfilo();

    try {
      await _authService.registerWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
        username: _usernameController.text.trim(),
        teamName: _teamNameController.text.trim(),
        profileImage: _profileImageBytes,
      );
      // Il profilo ora esiste: si rilegge lo stato AUTOREVOLE e solo dopo si
      // esce dallo stato di creazione. Nessuna navigazione manuale — è il
      // redirect del router a lasciare questa pagina verso /onboarding.
      await auth.concludiCreazioneProfilo();
    } catch (e) {
      auth.annullaCreazioneProfilo();
      if (mounted) setState(() => _errorMessage = friendlyError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
      );

      if (pickedFile != null) {
        // La pagina è ancora attiva dopo l'await?
        if (!mounted) return;

        final CroppedFile? croppedFile = await ImageCropper().cropImage(
          sourcePath: pickedFile.path,
          aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
          uiSettings: [
            AndroidUiSettings(
              toolbarTitle: 'Ritaglia foto',
              toolbarColor: AppColors.brandDark,
              toolbarWidgetColor: Colors.white,
              initAspectRatio: CropAspectRatioPreset.square,
              lockAspectRatio: true,
            ),
            IOSUiSettings(title: 'Ritaglia foto', aspectRatioLockEnabled: true),
            WebUiSettings(context: context, presentStyle: WebPresentStyle.page),
          ],
        );

        if (croppedFile != null) {
          final bytes = await croppedFile.readAsBytes();
          setState(() => _profileImageBytes = bytes);
        }
      }
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Errore durante la selezione o il ritaglio dell\'immagine.',
        kind: SnackKind.error,
      );
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _usernameController.dispose();
    _teamNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Fonda il tuo club',
      subtitle: 'Compila i dati e preparati al mercato.',
      showBack: true,
      formChildren: [
        if (_errorMessage != null) AuthErrorBanner(message: _errorMessage!),
        Center(
          child: Semantics(
            button: true,
            label: 'Aggiungi foto profilo (facoltativa)',
            child: GestureDetector(
              onTap: _pickImage,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: AppColors.brandBlueSoft,
                    backgroundImage: _profileImageBytes != null
                        ? MemoryImage(_profileImageBytes!)
                        : null,
                    child: _profileImageBytes == null
                        ? const Icon(
                            Icons.add_a_photo_rounded,
                            size: 30,
                            color: AppColors.brandDark,
                          )
                        : null,
                  ),
                  if (_profileImageBytes != null)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.brandBlue,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.edit,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Center(
          child: Text(
            'Foto profilo (facoltativa)',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        CustomTextField(
          controller: _usernameController,
          label: 'Nome allenatore',
          icon: Icons.person_outline,
        ),
        const SizedBox(height: AppSpacing.lg),
        CustomTextField(
          controller: _teamNameController,
          label: 'Nome squadra',
          icon: Icons.shield_outlined,
        ),
        const SizedBox(height: AppSpacing.lg),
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
          // La regola vera, dalla stessa costante che traduce il rifiuto del
          // server: prometteva 6 caratteri mentre il progetto ne pretende 8
          // con una maiuscola e una cifra, e la registrazione falliva DOPO
          // aver fatto compilare tutto il modulo.
          helperText: kRequisitiPasswordTesto,
        ),
        const SizedBox(height: AppSpacing.lg),
        CustomTextField(
          controller: _confirmPasswordController,
          label: 'Conferma password',
          icon: Icons.lock_outline,
          isPassword: true,
          // Ultimo campo del form: "Fatto" chiude la tastiera e registra.
          textInputAction: TextInputAction.done,
          onSubmitted: _isLoading ? null : _register,
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton(
          onPressed: _isLoading ? null : _register,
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
              : const Text('Registrati'),
        ),
      ],
    );
  }
}
