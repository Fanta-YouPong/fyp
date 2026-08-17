import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:firebase_core/firebase_core.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:go_router/go_router.dart';
import '../../core/utils/error_messages.dart';
import '../../core/constants/backend.dart';
import '../../core/constants/environment.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/status_banner.dart';
import '../../core/models/user_model.dart';
import '../../core/services/documenti_service.dart';
import '../notifications/services/notification_permission_service.dart';
import '../notifications/services/notification_preferences_service.dart';
import '../notifications/widgets/notification_bell.dart';
import '../notifications/widgets/notifications_profile_section.dart';
import 'documento_page.dart';
import 'widgets/cambia_password_dialog.dart';
import 'widgets/modifica_profilo_dialog.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    DocumentiService? documenti,
    this.permissionService,
    this.preferencesService,
  }) : documentiOverride = documenti;

  /// Servizi delle notifiche, inoltrati a [NotificationsProfileSection].
  /// Servono solo ai test: in produzione la sezione costruisce i propri.
  final NotificationPermissionService? permissionService;
  final NotificationPreferencesService? preferencesService;

  /// Servizio dei testi informativi, iniettabile.
  ///
  /// Senza, la pagina lo costruiva da sé e le voci Regolamento / Privacy /
  /// Termini / Supporto non erano verificabili: sono le quattro aggiunte più
  /// recenti, e sono anche quelle che dipendono da dati pubblicati su
  /// Firestore invece che dal codice.
  final DocumentiService? documentiOverride;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final AuthService _authService;
  late final Stream<UserModel?> _userProfileStream;
  bool _didInitDeps = false;
  final ImagePicker _picker = ImagePicker();
  bool _isUploadingImage = false;

  /// Stato verifica email (§5.1, non bloccante in beta): true di default per
  /// non far lampeggiare il banner prima del reload.
  bool _emailVerified = true;
  bool _sendingVerifica = false;

  late final DocumentiService _documenti =
      widget.documentiOverride ?? DocumentiService();

  /// Voce di elenco del Profilo, con l'icona nel cerchio colorato.
  ///
  /// Il blocco `ListTile` + `Container` + `BoxDecoration` era ricopiato per
  /// ogni riga: sei copie della stessa struttura, che le voci nuove avrebbero
  /// portato a dieci.
  Widget _voce({
    required IconData icona,
    required Color colore,
    required String titolo,
    String? sottotitolo,
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: colore.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icona, color: colore),
      ),
      title: Text(titolo, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: sottotitolo == null ? null : Text(sottotitolo),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textDisabled,
      ),
      onTap: onTap,
    );
  }

  void _apriDocumento(TipoDocumento tipo) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => DocumentoPage(tipo: tipo)));
  }

  Future<void> _modificaProfilo(UserModel user) async {
    final salvato = await mostraModificaProfilo(context, user: user);
    if (salvato == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profilo aggiornato.')));
    }
  }

  Future<void> _cambiaPassword() async {
    final ok = await mostraCambiaPassword(context, authService: _authService);
    if (ok == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Password aggiornata.')));
    }
  }

  /// Contatto di supporto.
  ///
  /// L'indirizzo si mostra e si copia invece di aprire il client di posta:
  /// aggiungere `url_launcher` solo per un mailto significherebbe una
  /// dipendenza e la configurazione delle query di intent su Android, e su web
  /// il risultato dipende comunque da come è configurato il browser. Un
  /// indirizzo copiabile funziona ovunque allo stesso modo.
  Future<void> _mostraSupporto() async {
    final email = await _documenti.emailSupporto();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supporto'),
        content: email.isEmpty
            ? const Text(
                'Il contatto di supporto non è ancora stato pubblicato.',
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Per segnalare un problema scrivi a:'),
                  const SizedBox(height: 8),
                  SelectableText(
                    email,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
        actions: [
          if (email.isNotEmpty)
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: email));
                Navigator.of(context).pop();
              },
              child: const Text('Copia indirizzo'),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Lo stream va creato una sola volta (non in build): altrimenti StreamBuilder
    // si ri-iscriverebbe a ogni rebuild generando il loop infinito.
    if (!_didInitDeps) {
      _authService = AuthServiceScope.of(context);
      _userProfileStream = _authService.getUserProfile();
      _didInitDeps = true;
      // Il flag emailVerified è cache-ato nel token: reload per averlo fresco.
      _authService.reloadEmailVerified().then((v) {
        if (mounted) setState(() => _emailVerified = v);
      });
    }
  }

  Future<void> _reinviaVerifica() async {
    if (_sendingVerifica) return;
    setState(() => _sendingVerifica = true);
    try {
      await _authService.sendEmailVerification();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Email di verifica inviata: controlla la casella '
              '(anche lo spam).',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Invio non riuscito. Riprova tra qualche minuto."),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingVerifica = false);
    }
  }

  Future<void> _ricontrollaVerifica() async {
    final v = await _authService.reloadEmailVerified();
    if (!mounted) return;
    setState(() => _emailVerified = v);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          v
              ? 'Email verificata, grazie!'
              : 'Risulta ancora non verificata: apri il link nella mail.',
        ),
      ),
    );
  }

  /// Banner promemoria verifica email: NON blocca nessuna funzione (beta).
  Widget _buildVerificaEmailBanner() {
    // Era un Container con shade50/300/800/900 da un MaterialColor: la forma
    // e' quella di StatusBanner, icona + titolo + messaggio + azioni.
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: StatusBanner(
        kind: StatusKind.warning,
        icon: Icons.mark_email_unread_rounded,
        title: 'Email non ancora verificata',
        message:
            'Ti abbiamo inviato un link di verifica alla registrazione. '
            'Verificala per partecipare alla stagione ufficiale.',
        action: Row(
          children: [
            TextButton.icon(
              onPressed: _sendingVerifica ? null : _reinviaVerifica,
              icon: const Icon(Icons.send_rounded, size: 16),
              label: Text(_sendingVerifica ? 'Invio…' : 'Reinvia email'),
            ),
            const SizedBox(width: AppSpacing.xs),
            TextButton.icon(
              onPressed: _ricontrollaVerifica,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Ho verificato'),
            ),
          ],
        ),
      ),
    );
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
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.error,
                    size: 28,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Elimina Account',
                    style: TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                // FIX: Previene l'overflow all'apertura della tastiera
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Attenzione: questa operazione è irreversibile.\n\n'
                      'Tutti i tuoi dati, la tua rosa e i tuoi punteggi verranno eliminati definitivamente. '
                      'Scomparirai immediatamente dalle classifiche di Fanta YouPong.', // Applicato naming corretto
                      style: TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Inserisci la password per confermare:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: InputDecoration(
                        hintText: 'La tua password',
                        errorText: localError,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                if (isLoading)
                  const Padding(
                    padding: EdgeInsets.only(right: 16.0),
                    child: CircularProgressIndicator(),
                  )
                else ...[
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Annulla',
                      style: TextStyle(
                        color: AppColors.textDisabled,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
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

                        // 2. Chiusura preventiva del Dialog prima del cambio di root
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }

                        // 3. Esecuzione fatale
                        await _authService.deleteAccount();
                      } catch (e) {
                        setState(() {
                          isLoading = false;
                          localError = friendlyError(e);
                        });
                      }
                    },
                    child: const Text(
                      'Elimina',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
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
              toolbarTitle: 'Ritaglia Profilo',
              toolbarColor: AppColors.brandBlue,
              toolbarWidgetColor: Colors.white,
              initAspectRatio: CropAspectRatioPreset.square,
              lockAspectRatio: true,
            ),
            IOSUiSettings(
              title: 'Ritaglia Profilo',
              aspectRatioLockEnabled: true,
            ),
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  // NUOVO: Gestione della rimozione
  Future<void> _removeImage() async {
    Navigator.pop(context); // Chiude il BottomSheet
    setState(() => _isUploadingImage = true);
    try {
      await _authService.deleteProfileImage();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  /// Dettagli tecnici della build, per le segnalazioni dei tester.
  ///
  /// [projectId] è quello REALE letto da Firebase, non l'ambiente dichiarato:
  /// in caso di build incoerente (BLK-02) il define diceva "prod" mentre l'app
  /// girava sul package `.beta`, cioè l'opposto di ciò che serve per fidarsi
  /// di un report.
  ///
  /// Il pulsante di copia non è un vezzo: uno SHA trascritto a mano da uno
  /// schermo è il modo più semplice per rendere inutile l'informazione.
  void _mostraDettagliTecnici(BuildContext context, PackageInfo info) {
    final projectId = Firebase.app().options.projectId;
    final dettagli =
        'Versione ${info.version} (build ${info.buildNumber})\n'
        'Ambiente: $kFypEnv\n'
        'Progetto: $projectId\n'
        'Commit: $gitShaLabel';

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Dettagli tecnici'),
        content: SelectableText(
          dettagli,
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Chiudi'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandBlue,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: dettagli));
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(content: Text('Dettagli copiati.')),
                );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copia'),
          ),
        ],
      ),
    );
  }

  // NUOVO: BottomSheet per le scelte
  void _showImageOptions(bool hasExistingImage) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Scatta Foto'),
              onTap: () => _updateImage(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Scegli da Galleria'),
              onTap: () => _updateImage(ImageSource.gallery),
            ),
            if (hasExistingImage)
              ListTile(
                leading: const Icon(
                  Icons.delete_rounded,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Rimuovi Foto',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: _removeImage,
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Profilo',
          style: TextStyle(
            color: AppColors.brandBlue,
            fontWeight: FontWeight.w900,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: const [NotificationBell(), SizedBox(width: 4)],
      ),
      body: StreamBuilder<UserModel?>(
        stream: _userProfileStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.brandBlue),
            );
          }
          if (snapshot.hasError) {
            return Center(child: Text(friendlyError(snapshot.error!)));
          }

          final user = snapshot.data;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (user != null) ...[
                // MODIFICA: Avatar Dinamico e Interattivo
                Center(
                  child: GestureDetector(
                    onTap: _isUploadingImage
                        ? null
                        : () => _showImageOptions(user.profileImageUrl != null),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        ClipOval(
                          child: Container(
                            width: 100,
                            height: 100,
                            color: AppColors.brandBlue.withValues(alpha: 0.1),
                            child:
                                (user.profileImageUrl != null &&
                                    user.profileImageUrl!.isNotEmpty)
                                ? Image.network(
                                    user.profileImageUrl!,
                                    fit: BoxFit.cover,
                                    loadingBuilder:
                                        (context, child, loadingProgress) {
                                          if (loadingProgress == null) {
                                            return child;
                                          }
                                          return const Center(
                                            child: SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                color: AppColors.brandBlue,
                                                strokeWidth: 2,
                                              ),
                                            ),
                                          );
                                        },
                                    errorBuilder: (context, error, stackTrace) {
                                      // Se l'immagine fallisce (es. blocco CORS su Web), mostriamo l'icona
                                      return const Icon(
                                        Icons.person,
                                        size: 50,
                                        color: AppColors.brandBlue,
                                      );
                                    },
                                  )
                                : const Icon(
                                    Icons.person,
                                    size: 50,
                                    color: AppColors.brandBlue,
                                  ),
                          ),
                        ),
                        if (_isUploadingImage)
                          const CircularProgressIndicator(
                            color: AppColors.gold,
                          ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white,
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
                const SizedBox(height: 16),
                Text(
                  user.username,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  user.teamName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.textDisabled,
                  ),
                ),
                const SizedBox(height: 32),
              ],

              // Promemoria verifica email (§5.1) — mai bloccante in beta.
              if (!_emailVerified) _buildVerificaEmailBanner(),

              // Leghe private. Qui e non in una sesta scheda in fondo: la barra
              // ne ha gia' cinque, e una in piu' restringerebbe le altre per
              // una funzione che non si usa a ogni sessione. Il Profilo e' gia'
              // il posto delle cose che riguardano "me": la mia squadra, i miei
              // dati, e ora le mie leghe.
              const Text(
                'Leghe',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.brandBlue,
                ),
              ),
              const SizedBox(height: 8),
              _voce(
                icona: Icons.shield_outlined,
                colore: AppColors.brandBlue,
                titolo: 'Leghe private',
                sottotitolo: 'Sfida i tuoi amici nelle leghe su invito',
                onTap: () => context.push('/leghe'),
              ),
              const Divider(height: 32),

              if (user != null) ...[
                const Text(
                  'Profilo',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.brandBlue,
                  ),
                ),
                const SizedBox(height: 8),
                _voce(
                  icona: Icons.badge_outlined,
                  colore: AppColors.brandBlue,
                  titolo: 'Modifica profilo',
                  sottotitolo: 'Nome utente e nome squadra',
                  onTap: () => _modificaProfilo(user),
                ),
                const Divider(height: 32),
              ],

              const Text(
                'Sicurezza',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.brandBlue,
                ),
              ),
              const SizedBox(height: 8),

              // Tasto Reimposta Password
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.lock_reset_rounded,
                    color: AppColors.warning,
                  ),
                ),
                title: const Text(
                  'Reimposta Password',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text('Invia una mail di ripristino'),
                onTap: () async {
                  try {
                    final currentUser = _authService.currentUser;
                    if (currentUser?.email != null) {
                      await _authService.sendPasswordResetEmail(
                        currentUser!.email!,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Email di ripristino inviata con successo.',
                            ),
                          ),
                        );
                      }
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Errore durante l\'invio. Riprova.'),
                        ),
                      );
                    }
                  }
                },
              ),

              // Cambio password IN-APP, accanto al ripristino via mail: quello
              // obbliga a uscire dall'app e ad avere accesso alla casella,
              // cioè proprio ciò che può mancare quando si vuole cambiare una
              // password perché la si crede compromessa.
              _voce(
                icona: Icons.password_rounded,
                colore: AppColors.warning,
                titolo: 'Cambia password',
                sottotitolo: 'Serve la password attuale',
                onTap: _cambiaPassword,
              ),

              // Sezione Notifiche: mostrata solo a utente caricato (serve uid e
              // preferenza). Unico toggle generale, coerente con le altre
              // sezioni; le impostazioni di dettaglio non vivono qui.
              if (user != null) ...[
                const Divider(height: 32),
                NotificationsProfileSection(
                  user: user,
                  permissionService: widget.permissionService,
                  preferencesService: widget.preferencesService,
                ),
              ],

              const Divider(height: 32),
              const Text(
                'Informazioni e supporto',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.brandBlue,
                ),
              ),
              const SizedBox(height: 8),

              // Il regolamento era raggiungibile SOLO dal mercato, e solo
              // subito dopo la prima creazione della rosa: chi lo chiudeva non
              // aveva più modo di riaprirlo. Privacy e termini non esistevano
              // affatto, e sono requisiti di pubblicazione sugli store, non
              // rifiniture.
              _voce(
                icona: Icons.gavel_rounded,
                colore: AppColors.brandBlue,
                titolo: 'Regolamento',
                sottotitolo: 'Le regole del gioco',
                onTap: () => _apriDocumento(TipoDocumento.regolamento),
              ),
              _voce(
                icona: Icons.privacy_tip_outlined,
                colore: AppColors.textDisabled,
                titolo: 'Informativa privacy',
                onTap: () => _apriDocumento(TipoDocumento.privacy),
              ),
              _voce(
                icona: Icons.description_outlined,
                colore: AppColors.textDisabled,
                titolo: 'Termini di servizio',
                onTap: () => _apriDocumento(TipoDocumento.termini),
              ),
              _voce(
                icona: Icons.support_agent_rounded,
                colore: AppColors.textDisabled,
                titolo: 'Supporto',
                sottotitolo: 'Segnala un problema',
                onTap: _mostraSupporto,
              ),

              const Divider(height: 32),
              const Text(
                'Account',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.brandBlue,
                ),
              ),
              const SizedBox(height: 8),

              // Versione: all'utente la sola versione, pulita. Numero di build,
              // ambiente, projectId e commit sono diagnostica — non dicono
              // nulla a chi gioca e rendevano la riga un blocco tecnico di due
              // righe.
              //
              // Restano però raggiungibili con un tap, e non per scrupolo:
              // senza commit una segnalazione di un tester non è collegabile a
              // un codice preciso (REL-02/DAT-02), ed è stato proprio uno SHA
              // discordante a rivelare che le build beta impacchettavano
              // codice vecchio. Toglierlo del tutto avrebbe spento l'unico
              // segnale che quel difetto emetteva.
              FutureBuilder<PackageInfo>(
                future: PackageInfo.fromPlatform(),
                builder: (context, snap) {
                  final info = snap.data;
                  final versione = info == null ? '…' : info.version;
                  return ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceDim,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.info_outline_rounded,
                        color: AppColors.textDisabled,
                      ),
                    ),
                    title: const Text(
                      'Versione',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('Versione $versione'),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textDisabled,
                    ),
                    onTap: info == null
                        ? null
                        : () => _mostraDettagliTecnici(context, info),
                  );
                },
              ),

              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceDim,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.logout_rounded,
                    color: AppColors.textDisabled,
                  ),
                ),
                title: const Text(
                  'Logout',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onTap: () => _authService.signOut(),
              ),

              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.delete_forever_rounded,
                    color: AppColors.error,
                  ),
                ),
                title: const Text(
                  'Elimina Account',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.error,
                  ),
                ),
                onTap: () => _showDeleteAccountDialog(context),
              ),

              const SizedBox(
                height: 100,
              ), // Spazio per scavalcare la bottom navbar
            ],
          );
        },
      ),
    );
  }
}
