import 'package:flutter/material.dart';
import '../../core/diagnostics/crash_reporting.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/skeletons.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:firebase_core/firebase_core.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../core/utils/error_messages.dart';
import '../../core/constants/backend.dart';
import '../../core/constants/environment.dart';
import '../../core/services/account_deletion_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/constants/fyp_rules.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/score_format.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/metric_card.dart';
import '../../core/widgets/player_avatar_circle.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/settings_group.dart';
import '../../core/widgets/status_banner.dart';
import '../../core/widgets/support_dialog.dart';
import '../../core/models/user_model.dart';
import '../../core/moderation/blocked_users_store.dart';
import '../../core/services/documenti_service.dart';
import '../notifications/services/notification_permission_service.dart';
import '../notifications/services/notification_preferences_service.dart';
import '../notifications/widgets/notification_bell.dart';
import '../notifications/widgets/notifications_profile_section.dart';
import 'blocked_users_page.dart';
import 'documento_page.dart';
import 'widgets/cambia_password_dialog.dart';
import 'widgets/rapporti_crash_section.dart';
import 'widgets/modifica_profilo_dialog.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    DocumentiService? documenti,
    this.permissionService,
    this.preferencesService,
    this.cancellazioneOverride,
    this.rapportiCrash,
  }) : documentiOverride = documenti;

  /// Servizio della cancellazione account. Serve solo ai test: in produzione
  /// la pagina costruisce il proprio.
  final AccountDeletionService? cancellazioneOverride;

  /// Servizi delle notifiche, inoltrati a [NotificationsProfileSection].
  /// Servono solo ai test: in produzione la sezione costruisce i propri.
  final NotificationPermissionService? permissionService;
  final NotificationPreferencesService? preferencesService;

  /// Controllo dei rapporti di crash, inoltrato a [RapportiCrashSection].
  /// Serve solo ai test: in produzione la sezione usa quello predefinito.
  final ControlloRapportiCrash? rapportiCrash;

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

  late final AccountDeletionService _cancellazione =
      widget.cancellazioneOverride ?? AccountDeletionService();

  /// Giorni di ripensamento mostrati nel dialogo PRIMA di chiamare il server.
  ///
  /// Il numero autorevole e' quello che risponde la callable, ma il dialogo
  /// deve dirlo prima di sapere la risposta — e un dialogo che chiedesse al
  /// server per scrivere una frase avrebbe uno spinner al posto della frase.
  /// Il valore combacia con `ACCOUNT_DELETION_GRACE_DAYS` del sito e con
  /// `GIORNI` di `functions/account_deletion.js`.
  static const int _giorniRipensamento = kGiorniRipensamentoPredefiniti;

  /// Voce di elenco del Profilo, con l'icona nel cerchio colorato.
  ///
  /// Il blocco `ListTile` + `Container` + `BoxDecoration` era ricopiato per
  /// ogni riga: sei copie della stessa struttura, che le voci nuove avrebbero
  /// portato a dieci.
  /// Voce di impostazione: ora e' la riga condivisa [SettingsRow].
  ///
  /// Il sottotitolo diventa il VALORE a destra dell'etichetta. Era una seconda
  /// riga sotto il titolo, e con quindici voci in fila la pagina diventava un
  /// muro di trenta righe: nel design system la riga di impostazione e' alta
  /// una riga sola, e il contesto sta a destra dove si legge di sfuggita.
  Widget _voce({
    required IconData icona,
    required Color colore,
    required String titolo,
    String? sottotitolo,
    VoidCallback? onTap,
    bool danger = false,
  }) {
    return SettingsRow(
      icon: icona,
      label: titolo,
      value: sottotitolo,
      onTap: onTap,
      danger: danger,
    );
  }

  /// Quanti utenti sono nascosti su questo dispositivo.
  int _utentiBloccatiQuanti(BuildContext context) =>
      BlockedUsersScope.maybeOf(context)?.quanti ?? 0;

  void _apriDocumento(TipoDocumento tipo) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => DocumentoPage(tipo: tipo)));
  }

  Future<void> _modificaProfilo(UserModel user) async {
    final salvato = await mostraModificaProfilo(context, user: user);
    if (salvato == true && mounted) {
      showAppSnack(context, 'Profilo aggiornato.', kind: SnackKind.success);
    }
  }

  Future<void> _cambiaPassword() async {
    final ok = await mostraCambiaPassword(context, authService: _authService);
    if (ok == true && mounted) {
      showAppSnack(context, 'Password aggiornata.', kind: SnackKind.success);
    }
  }

  /// Contatto di supporto: il dialogo CONDIVISO.
  ///
  /// Era costruito qui e solo qui, cioe' dentro la schermata che un account
  /// bloccato non puo' aprire. Ora vive in `core/widgets/support_dialog.dart`
  /// e lo usano entrambe le schermate.
  Future<void> _mostraSupporto() =>
      showSupportDialog(context, documenti: _documenti);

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

    final esito = await showDialog<EsitoRichiestaCancellazione>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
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
                    Text(
                      // Il testo NON dice piu' «irreversibile»: da oggi non lo
                      // e' per $_giorniRipensamento giorni, e dirlo avrebbe
                      // scoraggiato l'unica via d'uscita che ora esiste. Dice
                      // invece le due cose che servono a decidere: cosa succede
                      // adesso, e come si torna indietro.
                      //
                      // Non nomina pagamenti, contributi ne' verbali (#56): la
                      // conservazione delle attestazioni contabili e'
                      // dichiarata sul sito, non qui.
                      'La tua rosa, i tuoi punteggi e le tue leghe vengono '
                      'rimossi subito, e le classifiche si aggiornano senza di '
                      'te.\n\n'
                      'Il tuo account verrà eliminato definitivamente tra '
                      '$_giorniRipensamento giorni. Se cambi idea, accedi di '
                      'nuovo prima di quella data: la richiesta viene annullata '
                      'e torna tutto come prima.',
                      style: const TextStyle(fontSize: 14),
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

                      // Il Navigator si cattura PRIMA di ogni await: dopo,
                      // il BuildContext non e' piu' garantito valido.
                      final navigator = Navigator.of(context);
                      try {
                        // 1. Re-autenticazione silenziosa
                        await _authService.reauthenticate(
                          passwordController.text,
                        );

                        // 2. La RICHIESTA. Non piu' un'esecuzione fatale: il
                        // server registra la domanda e apre i giorni di
                        // ripensamento (#61).
                        //
                        // IL DIFETTO CHE RESTA CHIUSO: il dialogo veniva
                        // chiuso QUI SOPRA, prima dell'operazione,
                        // «preventivamente» in vista del cambio di root. Ma se
                        // l'operazione falliva — rete assente, sessione non
                        // piu' recente — il `setState` del catch cadeva su un
                        // dialogo gia' smontato: l'errore non lo vedeva
                        // NESSUNO. L'utente restava con l'account intatto,
                        // senza una riga che glielo dicesse, convinto di
                        // averlo cancellato. L'ordine di qui sotto — prima
                        // l'operazione, poi la chiusura — e' quello che lo
                        // tiene chiuso, e vale identico per la richiesta.
                        //
                        // La rimozione dei dati NON si fa da qui e non si
                        // aspetta: la fa il server dentro la callable, e
                        // deposita in `deletionRestore` cio' che serve a
                        // rimetterli se l'utente cambia idea. Duplicare quella
                        // pulizia significherebbe tentare scritture che le
                        // Security Rules negano comunque.
                        final esito = await _cancellazione
                            .chiediCancellazione();

                        // 3. Il server ha registrato la richiesta e ha REVOCATO
                        // le sessioni aperte. Il logout esplicito serve
                        // comunque: il token d'accesso in memoria resta valido
                        // fino a un'ora, e senza uscire l'utente continuerebbe
                        // a vedere un'app che gioca mentre il suo account e' in
                        // cancellazione. Uscire lo porta alla schermata di
                        // accesso, che e' anche il posto da cui si annulla.
                        await _authService.signOut();

                        // Al cambio di root pensa la guardia del router, che
                        // osserva lo stato di autenticazione.
                        // Il messaggio NON si mostra da qui: il
                        // `context` di questo builder e' quello del dialogo,
                        // che sta per essere smontato, e usarlo dopo un await
                        // e' esattamente cio' che la regola del repository
                        // vieta. L'esito risale, e lo annuncia la pagina.
                        if (navigator.mounted) navigator.pop(esito);
                      } catch (e) {
                        // Il dialogo e' ancora aperto: l'errore si vede.
                        if (context.mounted) {
                          setState(() {
                            isLoading = false;
                            localError = friendlyError(e);
                          });
                        }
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

    // Fuori dal dialogo, con il `context` della PAGINA: qui l'annuncio è
    // legittimo. `esito` è null se l'utente ha chiuso senza confermare.
    //
    // Si guarda `context.mounted`, NON `mounted` dello State: questo metodo
    // riceve un `BuildContext` come parametro, che OSCURA `State.context`.
    // Un `mounted` qui verificherebbe la vita dello State mentre la snackbar
    // usa il contesto del parametro — due oggetti diversi, ed è esattamente
    // la «guardia non correlata» che l'analizzatore segnala.
    if (esito == null) return;
    if (!context.mounted) return;
    showAppSnack(
      context,
      esito.giaRichiesta
          ? 'La richiesta era già registrata: la data di eliminazione non '
                'cambia.'
          : 'Richiesta registrata. Hai ${esito.giorni} giorni per cambiare '
                'idea: accedi di nuovo per annullarla.',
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
        showAppSnack(context, friendlyError(e), kind: SnackKind.error);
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
        showAppSnack(context, friendlyError(e), kind: SnackKind.error);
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
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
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
      // Colori e tipografia dall'AppBarTheme: erano riscritti inline.
      appBar: AppBar(
        title: const Text('Profilo'),
        actions: const [
          NotificationBell(color: AppColors.textPrimary),
          SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: StreamBuilder<UserModel?>(
        stream: _userProfileStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            // Il Profilo e' un elenco di righe sotto una testata: se ne mostra
            // la forma. L'AppBar sta FUORI da questo StreamBuilder e resta al
            // suo posto — e' chrome, non dipende dalla lettura. Il `padding`
            // predefinito di SkeletonList e' lo stesso della ListView vera.
            return const SkeletonList();
          }
          if (snapshot.hasError) {
            // Stato d'errore CONDIVISO: era un `Text` centrato, senza icona e
            // senza uscita.
            return ErrorState(message: friendlyError(snapshot.error!));
          }

          final user = snapshot.data;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (user != null) ...[
                // TESTATA DEL PROFILO: avatar, identita', metriche.
                //
                // Era un avatar centrato con sotto due righe di testo — nome
                // in 24 e squadra in `textDisabled`, il token del controllo
                // DISABILITATO usato come grigio chiaro. Ora l'avatar sta a
                // sinistra e l'identita' accanto, come nel design: si legge in
                // una riga sola invece che in tre centrate.
                Row(
                  children: [
                    GestureDetector(
                      onTap: _isUploadingImage
                          ? null
                          : () =>
                                _showImageOptions(user.profileImageUrl != null),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          PlayerAvatarCircle(
                            avatarUrl: user.profileImageUrl ?? '',
                            name: user.teamName.isEmpty
                                ? user.username
                                : user.teamName,
                            radius: 44,
                          ),
                          if (_isUploadingImage)
                            const CircularProgressIndicator(),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.brandDark,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.background,
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.photo_camera_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            user.teamName.isEmpty
                                ? user.username
                                : user.teamName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.username,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(color: AppColors.textTertiary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // METRICHE. Non c'erano affatto, benche' punteggio e rosa
                // fossero gia' nello stream del profilo: la pagina che parla
                // di te non diceva come stai andando. Restano le DUE che i
                // dati gia' caricati permettono di scrivere: aggiungerne
                // altre vorrebbe dire interrogare altre collezioni, che e'
                // una modifica di comportamento e non di presentazione.
                Row(
                  spacing: AppSpacing.md,
                  children: [
                    Expanded(
                      child: MetricCard(
                        value: formattaPunti(user.punteggioTotale),
                        unit: 'PT',
                        label: 'Totale',
                        sub: 'da inizio stagione',
                        brand: true,
                      ),
                    ),
                    Expanded(
                      child: MetricCard(
                        value: '${user.roster.length}',
                        label: 'In rosa',
                        sub: 'su ${FypRules.totalRosterSize}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Promemoria verifica email (§5.1) — mai bloccante in beta.
              if (!_emailVerified) _buildVerificaEmailBanner(),

              // Le Leghe private NON sono piu' qui: hanno una scheda propria
              // in fondo, al posto del Profilo. La voce e' stata TOLTA, non
              // lasciata come scorciatoia: duplicare una destinazione della
              // barra dentro il Profilo insegna a cercarla nel posto
              // sbagliato, ed e' esattamente l'abitudine da cui si viene.
              //
              // GRUPPI, non un elenco piatto. Le voci erano `ListTile`
              // sciolte sul fondo pagina, separate da `Divider(height: 32)` e
              // da intestazioni in blu peso 700: non si capiva dove finisse
              // una sezione e cominciasse l'altra.
              const SectionHeader(title: 'Il tuo profilo'),
              SettingsGroup(
                children: [
                  if (user != null)
                    _voce(
                      icona: Icons.badge_outlined,
                      colore: AppColors.brandBlue,
                      titolo: 'Modifica profilo',
                      sottotitolo: 'Nome e squadra',
                      onTap: () => _modificaProfilo(user),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              const SectionHeader(title: 'Sicurezza'),

              SettingsGroup(
                children: [
                  // Reimposta via mail e cambio in-app stanno accanto: il
                  // primo obbliga a uscire dall'app e ad avere accesso alla
                  // casella, cioe' proprio cio' che puo' mancare quando si
                  // vuole cambiare una password perche' la si crede
                  // compromessa.
                  _voce(
                    icona: Icons.lock_reset_rounded,
                    colore: AppColors.warning,
                    titolo: 'Reimposta password',
                    sottotitolo: 'Via email',
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        final currentUser = _authService.currentUser;
                        if (currentUser?.email != null) {
                          await _authService.sendPasswordResetEmail(
                            currentUser!.email!,
                          );
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Email di ripristino inviata.'),
                            ),
                          );
                        }
                      } catch (e) {
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Non siamo riusciti a inviare l\'email. Riprova.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  _voce(
                    icona: Icons.password_rounded,
                    colore: AppColors.warning,
                    titolo: 'Cambia password',
                    sottotitolo: 'Password attuale',
                    onTap: _cambiaPassword,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Sezione Notifiche: mostrata solo a utente caricato (serve uid e
              // preferenza). Unico toggle generale, coerente con le altre
              // sezioni; le impostazioni di dettaglio non vivono qui.
              if (user != null) ...[
                const SizedBox(height: AppSpacing.lg),
                NotificationsProfileSection(
                  user: user,
                  permissionService: widget.permissionService,
                  preferencesService: widget.preferencesService,
                ),
              ],

              // Diagnostica: NON dentro `if (user != null)`. La scelta sui
              // rapporti di crash vive sul telefono, non sul profilo, e deve
              // essere raggiungibile anche se il profilo tarda ad arrivare.
              const SizedBox(height: AppSpacing.lg),
              RapportiCrashSection(controllo: widget.rapportiCrash),

              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(title: 'Informazioni e supporto'),
              SettingsGroup(
                children: [
                  // Il regolamento era raggiungibile SOLO dal mercato, e solo
                  // subito dopo la prima creazione della rosa: chi lo chiudeva non
                  // aveva più modo di riaprirlo. Privacy e termini non esistevano
                  // affatto, e sono requisiti di pubblicazione sugli store, non
                  // rifiniture.
                  _voce(
                    icona: Icons.gavel_rounded,
                    colore: AppColors.brandBlue,
                    titolo: 'Regolamento',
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
                  // Un blocco senza un posto dove disfarlo è una porta che si
                  // chiude e basta: chi blocca per sbaglio resterebbe senza
                  // rimedio. Il conteggio a destra dice se c'è qualcosa da
                  // guardare, senza dover entrare.
                  _voce(
                    icona: Icons.visibility_off_outlined,
                    colore: AppColors.textDisabled,
                    titolo: 'Utenti bloccati',
                    sottotitolo: '${_utentiBloccatiQuanti(context)}',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const BlockedUsersPage(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              const SectionHeader(title: 'Account'),
              SettingsGroup(
                children: [
                  // Versione: all'utente la sola versione, pulita. Numero di
                  // build, ambiente, projectId e commit sono diagnostica —
                  // non dicono nulla a chi gioca. Restano pero' raggiungibili
                  // con un tap, e non per scrupolo: senza commit una
                  // segnalazione di un tester non e' collegabile a un codice
                  // preciso (REL-02/DAT-02), ed e' stato proprio uno SHA
                  // discordante a rivelare che le build beta impacchettavano
                  // codice vecchio.
                  FutureBuilder<PackageInfo>(
                    future: PackageInfo.fromPlatform(),
                    builder: (context, snap) {
                      final info = snap.data;
                      return SettingsRow(
                        icon: Icons.info_outline_rounded,
                        label: 'Versione',
                        // Il valore NON ripete la parola del titolo: era
                        // «Versione» sopra e «Versione 1.2.3» sotto.
                        value: info?.version ?? '…',
                        onTap: info == null
                            ? null
                            : () => _mostraDettagliTecnici(context, info),
                      );
                    },
                  ),
                  SettingsRow(
                    icon: Icons.logout_rounded,
                    label: 'Esci',
                    danger: true,
                    onTap: () => _authService.signOut(),
                  ),
                  SettingsRow(
                    icon: Icons.delete_forever_rounded,
                    label: 'Elimina account',
                    danger: true,
                    onTap: () => _showDeleteAccountDialog(context),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.xl),
              // Etichetta TECNICA: micro-dato di sistema, in maiuscoletto con
              // il tracking largo. E' il posto in cui il design system mette
              // l'identita' della build.
              Center(
                child: Text(
                  'FANTAYOUPONG · ${kFypEnv.toUpperCase()}',
                  style: AppTypography.technical.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ),

              // Coda di pagina. Erano 100 px per scavalcare la barra in
              // fondo, che sotto questa pagina non c'e' piu': il Profilo si
              // apre SOPRA la shell e non ha nulla da scavalcare. Restano
              // due spazi di respiro, che servono a non far finire l'ultima
              // riga incollata al bordo.
              const SizedBox(height: AppSpacing.xl),
            ],
          );
        },
      ),
    );
  }
}
