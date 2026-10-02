import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/models/activation_errors.dart';
import '../../core/router/auth_notifier.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/status_banner.dart';
import '../../core/widgets/support_dialog.dart';
import '../auth/widgets/auth_scaffold.dart';
import 'foto_profilo.dart';
import 'paid_activation_service.dart';
import '../../core/widgets/legal_links.dart';

/// Attivazione di chi si è iscritto sul sito.
///
/// ── DOVE SI ARRIVA, E DA DOVE ───────────────────────────────────────────────
///
/// Solo dalla guardia del router, quando l'utente è autenticato e
/// `users/{uid}` NON esiste, oppure esiste ma l'iscrizione non è attiva
/// (fyp#121). Non c'è nessun collegamento a questa pagina, e non deve
/// essercene: non è una schermata che si sceglie, è la risposta a uno stato.
///
/// Con il profilo già presente la sequenza è la stessa e si ferma prima: il
/// server risponde `needs_profile` solo a documento assente, quindi la sonda
/// ripara l'iscrizione (`activated`) oppure rifiuta, e il modulo dei nomi non
/// compare mai. Cambia solo il titolo del rifiuto.
///
/// ── LA SEQUENZA, E PERCHÉ È IN QUEST'ORDINE ────────────────────────────────
///
///   1. SONDA — `claimPaidActivation({})`. Chiede «ho un'iscrizione da
///      attivare? cosa ti serve?» senza mandare niente e senza consumare
///      niente. Serve a non chiedere nome allenatore e nome squadra a chi poi
///      si sentirà rispondere che non c'è nulla da attivare;
///   2. MODULO — solo se la sonda risponde `needs_profile`: foto facoltativa,
///      nome allenatore, nome squadra;
///   3. ATTIVAZIONE — `claimPaidActivation({username, teamName})`. La foto
///      NON viaggia nella callable: si carica DOPO, con `updateProfileImage`,
///      su un `users/{uid}` che a quel punto esiste. È best-effort — una foto
///      che non si carica non blocca un'attivazione riuscita, si rimette dal
///      profilo;
///   4. RILETTURA — si rilegge `users/{uid}` dall'archivio e si lascia
///      decidere alla guardia. La pagina non naviga MAI da sé.
///
/// ── PERCHÉ NON NAVIGA DA SÉ ────────────────────────────────────────────────
///
/// Perché la destinazione dipende da `needsOnboarding`, cioè da uno stato che
/// vive nel profilo appena creato: navigare su una convinzione locale
/// significherebbe che pagina e guardia possono credere due cose diverse, e la
/// guardia vincerebbe comunque un istante dopo. Qui si aggiorna lo stato
/// autorevole e si lascia che il redirect faccia il suo mestiere.
class ActivationPage extends StatefulWidget {
  const ActivationPage({
    super.key,
    PaidActivationApi? service,
    ProfileImageUploader? uploader,
    FotoPicker? fotoPicker,
    this.apri = apriIndirizzo,
  }) : _service = service,
       _uploader = uploader,
       _fotoPicker = fotoPicker;

  /// Come si apre l'indirizzo pubblico dei documenti legali. Iniettabile: i
  /// widget test non aprono browser.
  final ApriIndirizzo apri;

  /// Iniettabile per i test: in produzione se ne costruisce una a sé.
  final PaidActivationApi? _service;

  /// Iniettabili per i test: in produzione l'`AuthService` dell'albero e la
  /// galleria di sistema.
  final ProfileImageUploader? _uploader;
  final FotoPicker? _fotoPicker;

  @override
  State<ActivationPage> createState() => _ActivationPageState();
}

/// Le schermate possibili, che sono anche tutti gli stati in cui questa
/// pagina può trovarsi.
enum _Fase {
  /// La sonda è in volo.
  sonda,

  /// Servono i nomi di gioco.
  modulo,

  /// L'attivazione è in volo.
  invio,

  /// Attivazione riuscita: si rilegge il profilo e si attende la guardia.
  rilettura,

  /// Il profilo non è ancora comparso dopo la rilettura. Uscita MANUALE, di
  /// proposito: un riprova automatico senza fine sarebbe un anello.
  profiloNonComparso,

  /// Rifiuto o guasto: il testo e le uscite dipendono dal codice.
  errore,
}

class _ActivationPageState extends State<ActivationPage> {
  late final PaidActivationApi _service;
  final _usernameController = TextEditingController();
  final _teamNameController = TextEditingController();

  _Fase _fase = _Fase.sonda;
  String? _messaggio;
  ActivationException? _errore;
  Uint8List? _foto;

  @override
  void initState() {
    super.initState();
    _service = widget._service ?? PaidActivationService();
    _avviaSonda();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _teamNameController.dispose();
    super.dispose();
  }

  /* --- passo 1: la sonda ------------------------------------------------- */

  Future<void> _avviaSonda() async {
    setState(() {
      _fase = _Fase.sonda;
      _messaggio = null;
      _errore = null;
    });
    try {
      final esito = await _service.sonda();
      if (!mounted) return;
      if (esito.stato == StatoAttivazione.serveProfilo) {
        setState(() => _fase = _Fase.modulo);
        return;
      }
      if (esito.profiloCreato) {
        await _rileggiProfilo();
        return;
      }
      // Stato non riconosciuto: si tratta come un guasto, non si indovina.
      _mostraErrore(
        const ActivationException('Attivazione non riuscita. Riprova.'),
      );
    } on ActivationException catch (e) {
      _mostraErrore(e);
    } catch (_) {
      _mostraErrore(
        const ActivationException(
          'Server non raggiungibile. Controlla la connessione e riprova.',
        ),
      );
    }
  }

  /* --- passo 3: l'attivazione -------------------------------------------- */

  Future<void> _attiva() async {
    final username = _usernameController.text.trim();
    final teamName = _teamNameController.text.trim();

    // Stesso controllo della registrazione normale: campi compilati. La
    // LUNGHEZZA la decide il server (`NOME_MAX`), e il suo rifiuto torna qui
    // come NAME_INVALID: duplicare quel numero come regola client sarebbe il
    // modo di farlo divergere il giorno in cui cambia.
    if (username.isEmpty || teamName.isEmpty) {
      setState(() => _messaggio = 'Compila tutti i campi obbligatori.');
      return;
    }

    setState(() {
      _fase = _Fase.invio;
      _messaggio = null;
    });

    // Catturato PRIMA del gap async, e solo se servirà: senza foto non si
    // tocca l'albero.
    final foto = _foto;
    final uploader = foto == null
        ? null
        : (widget._uploader ?? AuthServiceScope.of(context));

    try {
      final esito = await _service.attiva(
        username: username,
        teamName: teamName,
      );
      if (!mounted) return;
      if (esito.profiloCreato) {
        if (foto != null && uploader != null) {
          await _caricaFoto(uploader, foto);
          if (!mounted) return;
        }
        await _rileggiProfilo();
        return;
      }
      // `needs_profile` a valle di un invio con i nomi non è previsto dal
      // contratto: si torna al modulo invece di restare in attesa.
      setState(() {
        _fase = _Fase.modulo;
        _messaggio = 'Attivazione non riuscita. Riprova.';
      });
    } on ActivationException catch (e) {
      if (!mounted) return;
      if (e.nomiDaCorreggere) {
        // I valori scritti restano nei campi: chi deve correggere un nome non
        // deve riscrivere anche l'altro.
        setState(() {
          _fase = _Fase.modulo;
          _messaggio = e.messaggio;
        });
        return;
      }
      _mostraErrore(e);
    } catch (_) {
      _mostraErrore(
        const ActivationException(
          'Server non raggiungibile. Controlla la connessione e riprova.',
        ),
      );
    }
  }

  /// La foto, DOPO il profilo e senza bloccare niente.
  ///
  /// `users/{uid}` esiste da un istante: l'aggiornamento di `profileImageUrl`
  /// è la stessa scrittura che fa il Profilo. Se fallisce, l'attivazione è
  /// comunque riuscita e la persona lo sa: la foto si rimette dal profilo.
  Future<void> _caricaFoto(
    ProfileImageUploader uploader,
    Uint8List foto,
  ) async {
    try {
      await uploader.updateProfileImage(foto);
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Foto non caricata: puoi aggiungerla più tardi dal profilo.',
        kind: SnackKind.error,
      );
    }
  }

  Future<void> _scegliFoto() async {
    final picker = widget._fotoPicker ?? scegliFotoProfilo;
    try {
      final bytes = await picker(context);
      if (!mounted || bytes == null) return;
      setState(() => _foto = bytes);
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Errore durante la selezione o il ritaglio dell\'immagine.',
        kind: SnackKind.error,
      );
    }
  }

  /* --- passo 4: la rilettura autorevole ---------------------------------- */

  Future<void> _rileggiProfilo() async {
    // BuildContext catturato PRIMA del gap async.
    final auth = AuthScope.of(context);
    setState(() {
      _fase = _Fase.rilettura;
      _messaggio = null;
      _errore = null;
    });

    final presente = await auth.attendiProfiloPresente();
    if (!mounted) return;
    if (presente) {
      // Non si naviga: `attendiProfiloPresente` ha già notificato, e la
      // guardia porta a /onboarding o in home a seconda dello stato vero.
      return;
    }
    setState(() => _fase = _Fase.profiloNonComparso);
  }

  void _mostraErrore(ActivationException e) {
    if (!mounted) return;
    setState(() {
      _fase = _Fase.errore;
      _errore = e;
      _messaggio = e.messaggio;
    });
  }

  Future<void> _esci() async {
    final service = AuthServiceScope.of(context);
    await service.signOut();
    // Nessuna navigazione: il cambio di stato di autenticazione fa ripartire
    // la guardia, che porta al login.
  }

  /* --- costruzione -------------------------------------------------------- */

  @override
  Widget build(BuildContext context) {
    return switch (_fase) {
      _Fase.sonda => _attesa('Stiamo verificando la tua iscrizione.'),
      _Fase.invio => _attesa('Stiamo attivando il tuo account.'),
      _Fase.rilettura => _attesa('Ci siamo quasi.'),
      _Fase.modulo => _modulo(),
      _Fase.profiloNonComparso => _profiloNonComparso(),
      _Fase.errore => _errorePagina(),
    };
  }

  Widget _attesa(String testo) => AuthScaffold(
    title: 'Un istante',
    subtitle: testo,
    formChildren: const [
      Center(child: CircularProgressIndicator()),
      SizedBox(height: AppSpacing.xl),
    ],
  );

  Widget _modulo() {
    final inCorso = _fase == _Fase.invio;
    return AuthScaffold(
      title: 'Iscrizione confermata',
      subtitle:
          'Scegli come ti chiamerai in gioco. Potrai cambiare nome e foto '
          'più avanti dal profilo.',
      formChildren: [
        if (_messaggio != null) AuthErrorBanner(message: _messaggio!),
        Center(
          child: FotoProfiloAvatar(
            bytes: _foto,
            onTap: inCorso ? null : _scegliFoto,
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
          helperText: 'Fino a $kActivationNomeMaxCaratteri caratteri',
        ),
        const SizedBox(height: AppSpacing.lg),
        CustomTextField(
          controller: _teamNameController,
          label: 'Nome squadra',
          icon: Icons.shield_outlined,
          helperText: 'Fino a $kActivationNomeMaxCaratteri caratteri',
          textInputAction: TextInputAction.done,
          onSubmitted: inCorso ? null : _attiva,
        ),
        const SizedBox(height: AppSpacing.lg),
        // IL RICHIAMO AL CONSENSO (#54). Sta PRIMA del pulsante, non dopo:
        // dopo sarebbe una nota a pie' di pagina su una cosa gia' fatta.
        // Chi arriva qui ha accettato Termini e Privacy sul sito, al momento
        // dell'iscrizione — questa non e' una seconda accettazione, e' la
        // frase che dice cosa ha accettato e dove lo puo' rileggere.
        RichiamoConsenso(apri: widget.apri),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: inCorso ? null : _attiva,
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
          ),
          child: const Text('Attiva il mio account'),
        ),
      ],
      footer: TextButton(
        onPressed: _esci,
        child: const Text('Esci e usa un altro account'),
      ),
    );
  }

  Widget _profiloNonComparso() => AuthScaffold(
    title: 'Attivazione registrata',
    subtitle:
        'Il tuo account è attivo, ma non siamo ancora riusciti a caricarlo. '
        'Non devi rifare niente: ricarica fra un istante.',
    formChildren: [
      FilledButton(
        onPressed: _rileggiProfilo,
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, 52),
        ),
        child: const Text('Ricarica'),
      ),
    ],
    footer: TextButton(onPressed: _esci, child: const Text('Esci')),
  );

  Widget _errorePagina() {
    final errore = _errore;
    final senzaRitentativo = errore?.senzaRitentativo ?? false;
    // Chi ha già il profilo non sta attivando un account nuovo: gli si dice
    // cosa manca, cioè l'iscrizione.
    final conProfilo = AuthScope.of(context).iscrizioneNonAttiva;
    return AuthScaffold(
      title: conProfilo
          ? 'La tua iscrizione non risulta attiva'
          : 'Non possiamo attivarti',
      subtitle: _messaggio ?? 'Attivazione non riuscita.',
      formChildren: [
        // Il messaggio è già nel sottotitolo: qui restano le uscite. Un
        // riquadro che ripete la stessa frase non aggiunge niente.
        if (!senzaRitentativo)
          FilledButton(
            onPressed: _avviaSonda,
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
            ),
            child: const Text('Riprova'),
          ),
        if (senzaRitentativo) ...[
          // NON si propone di «provare un'altra email»: sarebbe un invito a
          // sondare indirizzi altrui, ed è esattamente ciò che l'ambiguità di
          // NO_PAID_CLAIM esiste per impedire. Le due uscite oneste sono
          // entrare con l'account giusto e parlare con una persona.
          OutlinedButton(
            onPressed: () => showSupportDialog(context),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
            ),
            child: const Text('Contatta il supporto'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Ti sei iscritto con un altro indirizzo? Esci e accedi con quello.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        StatusBanner(
          kind: StatusKind.info,
          message:
              'Usa lo stesso indirizzo email con cui hai completato '
              'l\'iscrizione sul sito.',
        ),
      ],
      footer: TextButton(
        onPressed: _esci,
        child: const Text('Esci e usa un altro account'),
      ),
    );
  }
}
