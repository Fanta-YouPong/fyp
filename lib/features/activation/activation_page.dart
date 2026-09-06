import 'package:flutter/material.dart';

import '../../core/models/activation_errors.dart';
import '../../core/router/auth_notifier.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/status_banner.dart';
import '../../core/widgets/support_dialog.dart';
import '../auth/widgets/auth_scaffold.dart';
import 'paid_activation_service.dart';

/// Attivazione di chi ha pagato sul sito.
///
/// ── DOVE SI ARRIVA, E DA DOVE ───────────────────────────────────────────────
///
/// Solo dalla guardia del router, quando l'utente è autenticato e
/// `users/{uid}` NON esiste. Non c'è nessun collegamento a questa pagina, e
/// non deve essercene: non è una schermata che si sceglie, è la risposta a uno
/// stato.
///
/// ── LA SEQUENZA, E PERCHÉ È IN QUEST'ORDINE ────────────────────────────────
///
///   1. SONDA — `claimPaidActivation({})`. Chiede «ho un acquisto da
///      attivare? cosa ti serve?» senza mandare niente e senza consumare
///      niente. Serve a non chiedere nome allenatore e nome squadra a chi poi
///      si sentirà rispondere che non c'è nulla da attivare;
///   2. MODULO — solo se la sonda risponde `needs_profile`;
///   3. ATTIVAZIONE — `claimPaidActivation({username, teamName})`;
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
  const ActivationPage({super.key, PaidActivationApi? service})
    : _service = service;

  /// Iniettabile per i test: in produzione se ne costruisce una a sé.
  final PaidActivationApi? _service;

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

    try {
      final esito = await _service.attiva(
        username: username,
        teamName: teamName,
      );
      if (!mounted) return;
      if (esito.profiloCreato) {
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
      _Fase.sonda => _attesa('Stiamo verificando il tuo acquisto.'),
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
      title: 'Il tuo acquisto è confermato',
      subtitle:
          'Manca solo il nome con cui giocherai. Puoi cambiarlo più avanti '
          'dal profilo.',
      formChildren: [
        if (_messaggio != null) AuthErrorBanner(message: _messaggio!),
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
        const SizedBox(height: AppSpacing.xl),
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
    return AuthScaffold(
      title: 'Non possiamo attivarti',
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
            'Hai pagato con un altro indirizzo? Esci e accedi con quello.',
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
              'Se hai appena pagato sul sito, usa lo stesso indirizzo email '
              'con cui hai completato l\'acquisto.',
        ),
      ],
      footer: TextButton(
        onPressed: _esci,
        child: const Text('Esci e usa un altro account'),
      ),
    );
  }
}
