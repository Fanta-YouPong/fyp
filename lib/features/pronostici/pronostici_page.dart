import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/fantagiornata_model.dart';
import '../../core/models/pronostici_errors.dart';
import '../../core/models/pronostici_models.dart';
import '../../core/models/schieramento_window.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/pronostici_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/date_format_it.dart';
import '../../core/utils/error_messages.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/finestra_builder.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/status_banner.dart';

/// LA SCHEDA DEI 10 PRONOSTICI — FYP-CONTRACT-TP-001.
///
/// Nelle Fantagiornate Torneo non si schiera la formazione: la giornata si
/// gioca rispondendo a dieci domande (3 Standard da 1 punto, 4 Intermedi da
/// 3, 3 Premium da 5). Una scheda valida entro la deadline parte da 60 e
/// arriva al massimo a 90; senza scheda valida il punteggio è 44 d'ufficio.
///
/// LA DEADLINE È QUELLA DEL CALENDARIO, e arriva da [FinestraBuilder] come
/// per la formazione: CF-001 §2 dice che la deadline esplicita del dataset è
/// la fonte runtime e che il client non deve ricostruirne una diversa. Qui
/// non se ne calcola nessuna — si mostra quella, e il salvataggio è comunque
/// riverificato dal server, che è l'unico a poterlo rifiutare per davvero.
class PronosticiPage extends StatelessWidget {
  const PronosticiPage({
    super.key,
    this.uid,
    this.service,
    this.finestra,
    this.giornateStream,
    this.now = DateTime.now,
  });

  /// Utente di cui si compila la scheda. Se assente si legge dalla sessione.
  final String? uid;

  final PronosticiService? service;

  /// Finestra già calcolata: la iniettano i test, che non hanno un
  /// calendario Firestore da cui derivarla.
  final FinestraSchieramento? finestra;

  final Stream<List<FantagiornataModel>>? giornateStream;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pronostici')),
      body: SafeArea(
        child: finestra != null
            ? _perFinestra(context, finestra!)
            : FinestraBuilder(
                giornateStream: giornateStream,
                now: now,
                builder: _perFinestra,
              ),
      ),
    );
  }

  Widget _perFinestra(BuildContext context, FinestraSchieramento window) {
    final giornata = window.giornataTarget;
    if (giornata == null) {
      return const EmptyState(
        icon: Icons.event_busy_rounded,
        title: 'Nessuna giornata in programma.',
        message:
            'Appena il calendario avrà una Fantagiornata Torneo troverai qui '
            'la scheda dei pronostici.',
      );
    }
    // Chi arriva qui da un collegamento vecchio, o da una giornata che nel
    // frattempo è cambiata, merita di sapere dove deve andare invece di
    // trovare una scheda vuota.
    if (!window.aPronostici) {
      return const EmptyState(
        icon: Icons.groups_rounded,
        title: 'Questa giornata si gioca con la formazione.',
        message:
            'I pronostici valgono solo nelle Fantagiornate Torneo. Per questa '
            'giornata schiera la tua squadra dalla scheda Squadra.',
      );
    }

    final utente = uid ?? AuthServiceScope.of(context).currentUser?.uid;
    if (utente == null || utente.isEmpty) {
      return const ErrorState(
        message:
            'Non riusciamo a riconoscere il tuo accesso. Esci e rientra per '
            'continuare.',
      );
    }

    return _SchedaView(
      key: ValueKey('scheda-${giornata.id}'),
      uid: utente,
      giornata: giornata,
      finestra: window,
      service: service,
      now: now,
    );
  }
}

class _SchedaView extends StatefulWidget {
  const _SchedaView({
    super.key,
    required this.uid,
    required this.giornata,
    required this.finestra,
    required this.now,
    this.service,
  });

  final String uid;
  final FantagiornataModel giornata;
  final FinestraSchieramento finestra;
  final PronosticiService? service;
  final DateTime Function() now;

  @override
  State<_SchedaView> createState() => _SchedaViewState();
}

class _SchedaViewState extends State<_SchedaView> {
  late final PronosticiService _service = widget.service ?? PronosticiService();

  StreamSubscription<List<DomandaPronostico>>? _domandeSub;
  StreamSubscription<SchedaPronostici?>? _schedaSub;

  List<DomandaPronostico>? _domande;
  SchedaPronostici? _scheda;
  Object? _errore;

  /// Bozza locale: `questionId` → opzione scelta.
  Map<String, String> _risposte = {};

  /// Le risposte come stavano all'ultimo salvataggio riuscito (o all'apertura
  /// della pagina). Serve a dire se c'è qualcosa da salvare, invece di
  /// tenere un bottone sempre acceso.
  Map<String, String> _salvate = {};

  /// La bozza è stata seminata dalla scheda salvata. Una sola volta: se
  /// arrivasse un secondo snapshot mentre l'utente sta scegliendo, riscrivere
  /// la bozza gli cancellerebbe il lavoro sotto le dita.
  bool _seminata = false;

  /// Guardia del DOPPIO TOCCO. Il salvataggio non è idempotente lato server —
  /// ogni chiamata aggiunge una versione — e due tocchi ravvicinati
  /// manderebbero due richieste identiche prima che il bottone si spenga.
  bool _salvando = false;

  /// Deadline superata mentre la pagina era aperta, oppure rifiuto del server
  /// con `deadlineSuperata`: la scheda passa in sola lettura senza attendere
  /// il prossimo giro di calendario.
  bool _bloccataDalServer = false;

  @override
  void initState() {
    super.initState();
    // Stream creati UNA volta, mai in build.
    _domandeSub = _service
        .domandeStream(widget.giornata.id)
        .listen(
          (domande) {
            if (!mounted) return;
            setState(() {
              _domande = domande;
              _errore = null;
            });
          },
          onError: (Object e) {
            if (mounted) setState(() => _errore = e);
          },
        );
    _schedaSub = _service.schedaStream(widget.uid, widget.giornata.id).listen(
      (scheda) {
        if (!mounted) return;
        setState(() {
          _scheda = scheda;
          if (!_seminata) {
            _seminata = true;
            _risposte = {...?scheda?.risposte};
            _salvate = {..._risposte};
          }
        });
      },
      // La scheda assente non è un errore: è il caso di chi non ha
      // ancora risposto. Un guasto in lettura non deve però impedire la
      // compilazione, che il server accetterà comunque.
      onError: (Object _) {},
    );
  }

  @override
  void dispose() {
    _domandeSub?.cancel();
    _schedaSub?.cancel();
    super.dispose();
  }

  /// La scheda è modificabile?
  ///
  /// Tre condizioni, tutte necessarie: la finestra del calendario è aperta,
  /// il termine non è passato mentre la pagina era a schermo, e il server non
  /// ha già rifiutato per deadline. La terza è quella che conta davvero: le
  /// prime due sono l'orologio del telefono, che non è attendibile.
  bool get _modificabile {
    if (_bloccataDalServer) return false;
    if (!widget.finestra.pronosticiAperti) return false;
    final termine = widget.finestra.termine;
    return termine == null || widget.now().isBefore(termine);
  }

  bool get _daSalvare {
    if (_risposte.length != _salvate.length) return true;
    for (final e in _risposte.entries) {
      if (_salvate[e.key] != e.value) return true;
    }
    return false;
  }

  void _scegli(String questionId, String opzione) {
    if (!_modificabile) return;
    setState(() {
      // Ritoccare la stessa opzione la toglie: senza, una risposta data per
      // sbaglio resterebbe impossibile da ritirare, e la domanda in bianco è
      // una scelta legittima (TP-001 §3).
      if (_risposte[questionId] == opzione) {
        _risposte.remove(questionId);
      } else {
        _risposte[questionId] = opzione;
      }
    });
  }

  Future<void> _salva() async {
    if (_salvando || !_modificabile) return;
    setState(() => _salvando = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _service.salvaScheda(
        giornataId: widget.giornata.id,
        risposte: _risposte,
      );
      if (!mounted) return;
      setState(() {
        _salvate = {..._risposte};
        _salvando = false;
      });
      showAppSnack(context, 'Pronostici salvati.', kind: SnackKind.success);
    } on PronosticiException catch (e) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        if (e.bloccata) _bloccataDalServer = true;
      });
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.messaggio)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _salvando = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final errore = _errore;
    if (errore != null) {
      return ErrorState(
        message: friendlyError(errore),
        // Lo stream Firestore si riaggancia da solo; il tocco serve a
        // ritentare la lettura senza uscire dalla pagina.
        onRetry: () => setState(() => _errore = null),
      );
    }
    final domande = _domande;
    if (domande == null) {
      return const SkeletonList(count: 6);
    }
    if (domande.isEmpty) {
      return EmptyState(
        icon: Icons.help_outline_rounded,
        title: 'Le domande non sono ancora pubblicate.',
        message:
            'La scheda della ${widget.giornata.numero}ª Giornata arriverà '
            'prima della scadenza. Torna a controllare.',
      );
    }

    // Le bozze non si mostrano: sono materiale redazionale non ancora
    // pubblicato, e una domanda vista prima del tempo è peggio di nessuna.
    final visibili = [
      for (final d in domande)
        if (d.stato != StatoDomanda.draft) d,
    ];
    if (visibili.isEmpty) {
      return EmptyState(
        icon: Icons.help_outline_rounded,
        title: 'Le domande non sono ancora pubblicate.',
        message:
            'La scheda della ${widget.giornata.numero}ª Giornata arriverà '
            'prima della scadenza. Torna a controllare.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _corpo(context, visibili)),
        if (_modificabile) _barraSalvataggio(context, visibili.length),
      ],
    );
  }

  Widget _corpo(BuildContext context, List<DomandaPronostico> domande) {
    final risposte = _risposte.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.lg,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      children: [
        ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              _intestazione(context),
              if (!_modificabile)
                StatusBanner(
                  key: const ValueKey('pronostici-bloccati'),
                  kind: StatusKind.warning,
                  icon: Icons.lock_rounded,
                  title: 'Scheda bloccata',
                  message: _messaggioBlocco(),
                ),
              SectionHeader(
                title: 'Le tue risposte',
                count: '$risposte/${domande.length}',
                complete: risposte == domande.length,
              ),
              for (var i = 0; i < domande.length; i++)
                _DomandaCard(
                  key: ValueKey('domanda-${domande[i].questionId}'),
                  numero: i + 1,
                  domanda: domande[i],
                  scelta: _risposte[domande[i].questionId],
                  modificabile: _modificabile && domande[i].accettaRisposte,
                  onScegli: (opzione) =>
                      _scegli(domande[i].questionId, opzione),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _messaggioBlocco() {
    final messaggio = widget.finestra.messaggio;
    if (_bloccataDalServer || messaggio.isEmpty) {
      return 'Vale l\'ultima scheda salvata entro la scadenza. Le risposte '
          'qui sotto non si possono più cambiare.';
    }
    return messaggio;
  }

  Widget _intestazione(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final colori = Theme.of(context).colorScheme;
    final termine = widget.finestra.termine;
    final scheda = _scheda;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xs,
      children: [
        Text(
          '${widget.giornata.numero}ª Giornata · Torneo',
          style: testo.titleMedium,
        ),
        Text(
          'Dieci pronostici al posto della formazione: parti da '
          '${PronosticiRules.base} punti e arrivi fino a '
          '${PronosticiRules.massimo}. Senza una scheda salvata entro la '
          'scadenza la giornata vale ${PronosticiRules.ufficio} punti '
          'd\'ufficio.',
          style: testo.bodySmall?.copyWith(color: colori.onSurfaceVariant),
        ),
        if (termine != null)
          Text(
            _modificabile
                ? 'Puoi modificare le risposte fino al '
                      '${formatScadenzaIt(termine)}.'
                : 'Scadenza: ${formatScadenzaIt(termine)}.',
            style: testo.bodySmall?.copyWith(color: colori.onSurfaceVariant),
          ),
        if (scheda != null && scheda.esiste && scheda.savedAt != null)
          Text(
            'Ultima scheda salvata: ${formatScadenzaIt(scheda.savedAt!)}.',
            style: testo.bodySmall?.copyWith(color: colori.onSurfaceVariant),
          ),
      ],
    );
  }

  /// Barra d'azione in fondo: **una delle tre fasce fisse** dell'app, come la
  /// barra del totale nelle Pagelle e quella di salvataggio della formazione.
  Widget _barraSalvataggio(BuildContext context, int totale) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colori.surface,
        border: Border(top: BorderSide(color: colori.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppLayout.pagePadding,
            AppSpacing.md,
            AppLayout.pagePadding,
            AppSpacing.md,
          ),
          child: ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.sm,
              children: [
                // Il conto NON è un divieto: una scheda incompleta è valida e
                // vale 60 più quello che ha preso. Dirlo evita che chi ne
                // lascia una in bianco creda di aver perso la giornata.
                Text(
                  _risposte.length == totale
                      ? 'Hai risposto a tutte le domande.'
                      : 'Hai risposto a ${_risposte.length} domande su '
                            '$totale: le altre valgono zero, non annullano '
                            'la scheda.',
                  style: testo.bodySmall?.copyWith(
                    color: colori.onSurfaceVariant,
                  ),
                ),
                FilledButton(
                  key: const ValueKey('pronostici-salva'),
                  onPressed: (_salvando || !_daSalvare) ? null : _salva,
                  child: _salvando
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Salva i pronostici'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Una domanda con la sua tipologia, il suo valore e le opzioni.
class _DomandaCard extends StatelessWidget {
  const _DomandaCard({
    super.key,
    required this.numero,
    required this.domanda,
    required this.scelta,
    required this.modificabile,
    required this.onScegli,
  });

  final int numero;
  final DomandaPronostico domanda;
  final String? scelta;
  final bool modificabile;
  final ValueChanged<String> onScegli;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final annullata = domanda.stato == StatoDomanda.annulled;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colori.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colori.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Domanda $numero',
                  style: testo.labelSmall?.copyWith(
                    color: colori.onSurfaceVariant,
                  ),
                ),
              ),
              // Tipologia e valore SEMPRE visibili: sono ciò che distingue una
              // domanda da 1 punto da una da 5, e senza il giocatore non ha
              // modo di decidere dove concentrarsi.
              _Pastiglia(
                testo:
                    '${domanda.tier?.etichetta ?? 'Domanda'} · '
                    '${domanda.points} ${domanda.points == 1 ? 'punto' : 'punti'}',
              ),
            ],
          ),
          Text(domanda.testo, style: testo.titleSmall),
          if (annullata)
            Text(
              'Domanda annullata: il valore pieno vale per chi ha una scheda '
              'valida.',
              style: testo.bodySmall?.copyWith(color: colori.onSurfaceVariant),
            )
          else if (domanda.opzioni.isEmpty)
            Text(
              'Nessuna risposta disponibile per questa domanda.',
              style: testo.bodySmall?.copyWith(color: colori.onSurfaceVariant),
            )
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final opzione in domanda.opzioni)
                  _Opzione(
                    key: ValueKey('opzione-${domanda.questionId}-$opzione'),
                    etichetta: opzione,
                    selezionata: scelta == opzione,
                    abilitata: modificabile,
                    onTap: () => onScegli(opzione),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Pastiglia extends StatelessWidget {
  const _Pastiglia({required this.testo});

  final String testo;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colori.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        testo,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: colori.secondary),
      ),
    );
  }
}

class _Opzione extends StatelessWidget {
  const _Opzione({
    super.key,
    required this.etichetta,
    required this.selezionata,
    required this.abilitata,
    required this.onTap,
  });

  final String etichetta;
  final bool selezionata;
  final bool abilitata;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    return Semantics(
      selected: selezionata,
      button: abilitata,
      child: Material(
        color: selezionata ? colori.primary : colori.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: abilitata ? onTap : null,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppLayout.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selezionata ? colori.primary : colori.outline,
              ),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.xs,
              children: [
                // Lo stato non è affidato al solo colore: c'è anche il segno
                // di spunta, requisito di accessibilità già applicato altrove.
                if (selezionata)
                  Icon(Icons.check_rounded, size: 18, color: colori.onPrimary),
                Text(
                  etichetta,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: selezionata ? colori.onPrimary : colori.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
