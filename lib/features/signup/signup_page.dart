import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/auth_notifier.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/requisiti_password.dart';
import '../../core/widgets/status_banner.dart';
import '../auth/widgets/auth_scaffold.dart';
import 'signup_cubit.dart';
import 'signup_service.dart';
import 'signup_state.dart';

/// Iscrizione con codice via email: tre schermate, un solo stato.
///
/// ── DA DOVE SI ARRIVA ───────────────────────────────────────────────────────
///
/// Da «Iscriviti» nella pagina di accesso, oppure dalla guardia del router:
/// chi ha ottenuto la sessione con il codice e ha chiuso l'app prima di
/// scegliere la password ritrova, al riavvio, direttamente il passo della
/// password. In quel caso l'email non è in memoria e non serve: la sessione
/// c'è già.
///
/// ── COSA NON FA ─────────────────────────────────────────────────────────────
///
/// Non naviga mai da sé. Alla fine del terzo passo il cubit dichiara al router
/// che la password esiste, e la guardia porta all'attivazione, dove si
/// scelgono foto, nome squadra e nome allenatore.
class SignupPage extends StatefulWidget {
  const SignupPage({
    super.key,
    SignupApi? api,
    PasswordSetupTracker? tracker,
    bool? riprendiDallaPassword,
  }) : _api = api,
       _tracker = tracker,
       _riprendiDallaPassword = riprendiDallaPassword;

  /// Iniettabili per i test: in produzione il servizio si costruisce qui e il
  /// tracker è l'[AuthNotifier] di [AuthScope].
  final SignupApi? _api;
  final PasswordSetupTracker? _tracker;

  /// Se `null`, si legge da [AuthNotifier.passwordDaImpostare].
  final bool? _riprendiDallaPassword;

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  SignupCubit? _cubit;

  final _emailController = TextEditingController();
  final _codiceController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confermaController = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cubit != null) return;
    // Il tracker viene dall'albero, quindi si costruisce qui e non in
    // initState. Una volta sola: il cubit sopravvive ai rebuild.
    final auth = widget._tracker == null ? AuthScope.of(context) : null;
    final tracker = widget._tracker ?? auth!;
    final riprendi =
        widget._riprendiDallaPassword ??
        (auth != null && auth.isLoggedIn && auth.passwordDaImpostare);
    final cubit = SignupCubit(
      api: widget._api ?? SignupService(),
      tracker: tracker,
    );
    if (riprendi) cubit.riprendiDallaPassword();
    _cubit = cubit;
  }

  @override
  void dispose() {
    _cubit?.close();
    _emailController.dispose();
    _codiceController.dispose();
    _passwordController.dispose();
    _confermaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SignupCubit, SignupState>(
      bloc: _cubit,
      builder: (context, state) => switch (state.passo) {
        PassoIscrizione.email => _PassoEmail(
          state: state,
          controller: _emailController,
          onInvia: () => _cubit!.richiediCodice(_emailController.text),
        ),
        PassoIscrizione.codice => _PassoCodice(
          state: state,
          controller: _codiceController,
          onVerifica: () => _cubit!.verificaCodice(_codiceController.text),
          onReinvia: _cubit!.reinviaCodice,
          onCambiaEmail: () {
            _codiceController.clear();
            _cubit!.cambiaEmail();
          },
        ),
        PassoIscrizione.password => _PassoPassword(
          state: state,
          password: _passwordController,
          conferma: _confermaController,
          onSalva: () => _cubit!.impostaPassword(
            _passwordController.text,
            _confermaController.text,
          ),
          onRicomincia: _cubit!.ricomincia,
        ),
        PassoIscrizione.conclusa => const _PassoConcluso(),
      },
    );
  }
}

/* --- schermata 1: l'email ---------------------------------------------- */

class _PassoEmail extends StatelessWidget {
  const _PassoEmail({
    required this.state,
    required this.controller,
    required this.onInvia,
  });

  final SignupState state;
  final TextEditingController controller;
  final VoidCallback onInvia;

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Iscriviti',
      showPublicSupport: true,
      subtitle:
          'Inserisci l\'email con cui ti sei iscritto sul sito: ti mandiamo '
          'un codice a 6 cifre.',
      showBack: true,
      formChildren: [
        if (state.errore != null) AuthErrorBanner(message: state.errore!),
        CustomTextField(
          controller: controller,
          label: 'Email',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          // Campo unico del form: "Fatto" invia direttamente.
          textInputAction: TextInputAction.done,
          onSubmitted: state.inCorso ? null : onInvia,
        ),
        const SizedBox(height: AppSpacing.xl),
        _PulsanteInvio(
          etichetta: 'Invia il codice',
          inCorso: state.inCorso,
          onPressed: onInvia,
        ),
      ],
      footer: TextButton(
        onPressed: () => context.go('/login'),
        child: const Text('Hai già una password? Accedi'),
      ),
    );
  }
}

/* --- schermata 2: il codice -------------------------------------------- */

class _PassoCodice extends StatelessWidget {
  const _PassoCodice({
    required this.state,
    required this.controller,
    required this.onVerifica,
    required this.onReinvia,
    required this.onCambiaEmail,
  });

  final SignupState state;
  final TextEditingController controller;
  final VoidCallback onVerifica;
  final VoidCallback onReinvia;
  final VoidCallback onCambiaEmail;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final reinvioAttivo = state.reinvioDisponibile;
    final etichettaReinvio = state.reinvioFra > 0
        ? 'Invia di nuovo il codice (${state.reinvioFra} s)'
        : 'Invia di nuovo il codice';

    return AuthScaffold(
      title: 'Codice di verifica',
      showPublicSupport: true,
      subtitle: 'Scrivi qui il codice a 6 cifre per ${state.email}.',
      formChildren: [
        if (state.errore != null) AuthErrorBanner(message: state.errore!),
        if (state.avviso != null) ...[
          // «Controlla la posta», non «Codice inviato»: il secondo
          // affermerebbe un invio che qui non possiamo confermare senza dire,
          // con ciò stesso, che l'indirizzo è iscritto.
          StatusBanner(
            kind: StatusKind.info,
            title: 'Controlla la posta',
            message: state.avviso,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          style: testo.headlineMedium?.copyWith(letterSpacing: 8),
          decoration: const InputDecoration(
            labelText: 'Codice a 6 cifre',
            counterText: '',
          ),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            if (!state.inCorso) onVerifica();
          },
        ),
        const SizedBox(height: AppSpacing.xl),
        _PulsanteInvio(
          etichetta: 'Verifica',
          inCorso: state.inCorso,
          onPressed: onVerifica,
        ),
        const SizedBox(height: AppSpacing.sm),
        // Quando il codice non serve più (scaduto, troppi tentativi) il
        // reinvio diventa l'azione principale e si veste da tale.
        if (state.serveNuovoCodice)
          FilledButton.tonal(
            onPressed: reinvioAttivo ? onReinvia : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
            ),
            child: Text(etichettaReinvio),
          )
        else
          TextButton(
            onPressed: reinvioAttivo ? onReinvia : null,
            child: Text(etichettaReinvio),
          ),
      ],
      footer: TextButton(
        onPressed: state.inCorso ? null : onCambiaEmail,
        child: const Text('Cambia email'),
      ),
    );
  }
}

/* --- schermata 3: la password ------------------------------------------ */

class _PassoPassword extends StatelessWidget {
  const _PassoPassword({
    required this.state,
    required this.password,
    required this.conferma,
    required this.onSalva,
    required this.onRicomincia,
  });

  final SignupState state;
  final TextEditingController password;
  final TextEditingController conferma;
  final VoidCallback onSalva;
  final VoidCallback onRicomincia;

  @override
  Widget build(BuildContext context) {
    final serveNuovoAccesso = state.serveNuovoAccesso;
    return AuthScaffold(
      title: 'Scegli la password',
      showPublicSupport: true,
      subtitle: state.ripresa
          ? 'Bentornato: manca solo la password per completare '
                'l\'iscrizione. La userai per accedere le prossime volte.'
          : 'La userai per accedere le prossime volte, insieme alla tua email.',
      formChildren: [
        if (state.errore != null) AuthErrorBanner(message: state.errore!),
        if (!serveNuovoAccesso) ...[
          CustomTextField(
            controller: password,
            label: 'Password',
            icon: Icons.lock_outline,
            isPassword: true,
            // Niente `helperText`: le regole stanno sotto, una per riga, e si
            // spuntano mentre si digita. Ripeterle anche qui vorrebbe dire
            // dirle due volte nello stesso schermo.
          ),
          const SizedBox(height: AppSpacing.sm),
          RequisitiPassword(controller: password),
          const SizedBox(height: AppSpacing.lg),
          CustomTextField(
            controller: conferma,
            label: 'Conferma password',
            icon: Icons.lock_outline,
            isPassword: true,
            // Ultimo campo del form: "Fatto" chiude la tastiera e salva.
            textInputAction: TextInputAction.done,
            onSubmitted: state.inCorso ? null : onSalva,
          ),
          const SizedBox(height: AppSpacing.xl),
          _PulsanteInvio(
            etichetta: 'Salva la password',
            inCorso: state.inCorso,
            onPressed: onSalva,
          ),
        ] else
          // La sessione non basta più: l'unica uscita onesta è un nuovo
          // codice, e si presenta come azione principale.
          _PulsanteInvio(
            etichetta: 'Richiedi un nuovo codice',
            inCorso: state.inCorso,
            onPressed: onRicomincia,
          ),
      ],
      footer: TextButton(
        onPressed: state.inCorso ? null : onRicomincia,
        child: const Text('Esci e ricomincia dall\'email'),
      ),
    );
  }
}

/* --- schermata 4: attesa della guardia --------------------------------- */

class _PassoConcluso extends StatelessWidget {
  const _PassoConcluso();

  @override
  Widget build(BuildContext context) => const AuthScaffold(
    title: 'Un istante',
    subtitle: 'Password salvata. Ti portiamo al passo successivo.',
    formChildren: [
      Center(child: CircularProgressIndicator()),
      SizedBox(height: AppSpacing.xl),
    ],
  );
}

/* --- condiviso ---------------------------------------------------------- */

/// Il pulsante principale delle tre schermate: pieno, a tutta larghezza,
/// con l'indicatore al posto dell'etichetta mentre la richiesta è in volo.
class _PulsanteInvio extends StatelessWidget {
  const _PulsanteInvio({
    required this.etichetta,
    required this.inCorso,
    required this.onPressed,
  });

  final String etichetta;
  final bool inCorso;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: inCorso ? null : onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, 52),
      ),
      child: inCorso
          ? SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                color: Theme.of(context).colorScheme.onPrimary,
                strokeWidth: 2,
              ),
            )
          : Text(etichetta),
    );
  }
}
