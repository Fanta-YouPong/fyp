import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/user_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeletons.dart';
import '../market/market_regulation_page.dart';

/// Profilo: identità in alto, poi sezioni piatte (niente card per ogni voce):
/// Sicurezza, Informazioni, Account. Le azioni distruttive sono in fondo,
/// visivamente separate.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final AuthService _authService;
  late final Stream<UserModel?> _userProfileStream;
  bool _didInitDeps = false;
  final ImagePicker _picker = ImagePicker();
  bool _isUploadingImage = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Lo stream va creato una sola volta (non in build): altrimenti
    // StreamBuilder si ri-iscriverebbe a ogni rebuild.
    if (!_didInitDeps) {
      _authService = AuthServiceScope.of(context);
      _userProfileStream = _authService.getUserProfile();
      _didInitDeps = true;
    }
  }

  Future<void> _showDeleteAccountDialog(BuildContext context) async {
    final TextEditingController passwordController = TextEditingController();
    bool isLoading = false;
    String? localError;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Eliminare l\'account?'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Questa operazione è irreversibile: rosa, punteggi e '
                      'posizione in classifica verranno eliminati '
                      'definitivamente.',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const Text(
                      'Inserisci la password per confermare:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: InputDecoration(
                        hintText: 'La tua password',
                        errorText: localError,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                if (isLoading)
                  const Padding(
                    padding: EdgeInsets.only(right: AppSpacing.lg),
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else ...[
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Annulla'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.error,
                    ),
                    onPressed: () async {
                      if (passwordController.text.isEmpty) {
                        setState(() => localError = 'Inserisci la password');
                        return;
                      }

                      setState(() {
                        isLoading = true;
                        localError = null;
                      });

                      try {
                        // 1. Re-autenticazione silenziosa
                        await _authService.reauthenticate(
                          passwordController.text,
                        );

                        // 2. Chiusura preventiva del dialog prima del cambio
                        //    di root
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }

                        // 3. Esecuzione definitiva
                        await _authService.deleteAccount();
                      } catch (e) {
                        setState(() {
                          isLoading = false;
                          localError = friendlyError(e);
                        });
                      }
                    },
                    child: const Text('Elimina definitivamente'),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _updateImage(ImageSource source) async {
    Navigator.pop(context); // Chiude il BottomSheet
    try {
      final pickedFile = await _picker.pickImage(source: source);

      if (pickedFile != null) {
        // Controllo asincrono
        if (!mounted) return;

        // Fase di ritaglio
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

        // Se l'utente non ha annullato il ritaglio
        if (croppedFile != null) {
          if (!mounted) return;
          setState(() => _isUploadingImage = true);
          final bytes = await croppedFile.readAsBytes();

          // Chiama il servizio Auth usando i byte ritagliati
          await _authService.updateProfileImage(bytes);
        }
      }
    } catch (e) {
      if (mounted) {
        showAppSnack(context, friendlyError(e), kind: SnackKind.error);
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  Future<void> _removeImage() async {
    Navigator.pop(context); // Chiude il BottomSheet
    setState(() => _isUploadingImage = true);
    try {
      await _authService.deleteProfileImage();
    } catch (e) {
      if (mounted) {
        showAppSnack(context, friendlyError(e), kind: SnackKind.error);
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  void _showImageOptions(bool hasExistingImage) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Scatta una foto'),
              onTap: () => _updateImage(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Scegli dalla galleria'),
              onTap: () => _updateImage(ImageSource.gallery),
            ),
            if (hasExistingImage)
              ListTile(
                leading: const Icon(
                  Icons.delete_rounded,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Rimuovi foto',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: _removeImage,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendPasswordReset() async {
    final email = _authService.currentUser?.email;
    if (email == null) return;
    final conferma = await showConfirmDialog(
      context,
      title: 'Reimpostare la password?',
      message: 'Invieremo un link di ripristino a $email.',
      confirmLabel: 'Invia email',
    );
    if (!conferma || !mounted) return;
    try {
      await _authService.sendPasswordResetEmail(email);
      if (mounted) {
        showAppSnack(
          context,
          'Email di ripristino inviata a $email.',
          kind: SnackKind.success,
        );
      }
    } catch (e) {
      if (mounted) {
        showAppSnack(
          context,
          'Invio non riuscito. Riprova.',
          kind: SnackKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profilo')),
      body: StreamBuilder<UserModel?>(
        stream: _userProfileStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const ContentWidth(child: SkeletonList(count: 5));
          }
          if (snapshot.hasError) {
            return const ErrorState(
              message:
                  'Impossibile caricare il profilo. Controlla la connessione.',
            );
          }

          final user = snapshot.data;

          return ContentWidth(
            maxWidth: 560,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                if (user != null) ...[
                  _buildIdentity(user),
                  const SizedBox(height: AppSpacing.xl),
                ],
                _sectionLabel('Sicurezza'),
                ListTile(
                  leading: const Icon(Icons.lock_reset_rounded),
                  title: const Text('Reimposta password'),
                  subtitle: const Text('Ricevi una email di ripristino'),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textDisabled,
                  ),
                  onTap: _sendPasswordReset,
                ),
                const Divider(height: AppSpacing.xl),
                _sectionLabel('Informazioni'),
                ListTile(
                  leading: const Icon(Icons.menu_book_rounded),
                  title: const Text('Regolamento'),
                  subtitle: const Text('Le regole base del gioco'),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textDisabled,
                  ),
                  onTap: () {
                    Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const MarketRegulationPage(fromMarketFlow: false),
                      ),
                    );
                  },
                ),
                const Divider(height: AppSpacing.xl),
                _sectionLabel('Account'),
                ListTile(
                  leading: const Icon(Icons.logout_rounded),
                  title: const Text('Esci'),
                  onTap: () async {
                    final conferma = await showConfirmDialog(
                      context,
                      title: 'Uscire dall\'account?',
                      message: 'Potrai accedere di nuovo in qualsiasi momento.',
                      confirmLabel: 'Esci',
                    );
                    if (conferma) await _authService.signOut();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_rounded,
                    color: AppColors.error,
                  ),
                  title: const Text(
                    'Elimina account',
                    style: TextStyle(color: AppColors.error),
                  ),
                  subtitle: const Text('Operazione irreversibile'),
                  onTap: () => _showDeleteAccountDialog(context),
                ),
                const SizedBox(height: AppSpacing.xxl),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.lg,
        bottom: AppSpacing.xs,
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelMedium),
    );
  }

  Widget _buildIdentity(UserModel user) {
    return Column(
      children: [
        Center(
          child: Semantics(
            button: true,
            label: 'Modifica foto profilo',
            child: GestureDetector(
              onTap: _isUploadingImage
                  ? null
                  : () => _showImageOptions(user.profileImageUrl != null),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ClipOval(
                    child: Container(
                      width: 96,
                      height: 96,
                      color: AppColors.brandBlueSoft,
                      child:
                          (user.profileImageUrl != null &&
                              user.profileImageUrl!.isNotEmpty)
                          ? Image.network(
                              user.profileImageUrl!,
                              fit: BoxFit.cover,
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
                                return const Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                );
                              },
                              errorBuilder: (context, error, stackTrace) {
                                // Se l'immagine fallisce (es. blocco CORS su
                                // web), mostriamo l'icona.
                                return const Icon(
                                  Icons.person,
                                  size: 48,
                                  color: AppColors.brandDark,
                                );
                              },
                            )
                          : const Icon(
                              Icons.person,
                              size: 48,
                              color: AppColors.brandDark,
                            ),
                    ),
                  ),
                  if (_isUploadingImage) const CircularProgressIndicator(),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Icon(
                        Icons.edit_rounded,
                        size: 16,
                        color: AppColors.brandBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          user.username,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        if (user.teamName.isNotEmpty)
          Text(
            user.teamName,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}
