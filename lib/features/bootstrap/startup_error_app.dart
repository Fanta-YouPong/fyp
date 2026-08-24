import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

import 'bootstrap_error_view.dart';
import 'startup.dart';

/// Radice alternativa mostrata quando Firebase non riesce a inizializzarsi.
///
/// A quel punto l'app vera non può esistere, quindi serve una radice propria:
/// senza di essa `runApp` non veniva mai chiamato e il dispositivo restava
/// bloccato sullo splash nativo.
class FypStartupErrorApp extends StatefulWidget {
  const FypStartupErrorApp({
    super.key,
    required this.failure,
    required this.onRetry,
  });

  final BootstrapFailure failure;

  /// Rilancia l'intera sequenza di avvio. In caso di successo sostituisce la
  /// radice con l'app vera, quindi questo widget viene smontato.
  final Future<void> Function() onRetry;

  @override
  State<FypStartupErrorApp> createState() => _FypStartupErrorAppState();
}

class _FypStartupErrorAppState extends State<FypStartupErrorApp> {
  bool _retrying = false;

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    await widget.onRetry();
    if (mounted) setState(() => _retrying = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FantaYouPong',
      debugShowCheckedModeBanner: false,
      // IL TEMA DELL'APP, non quello di serie di Flutter. Questa radice esiste
      // proprio quando l'app vera non può esistere, ed è facile dimenticarsene:
      // senza, la prima schermata che l'utente vede quando qualcosa non va è
      // l'unica scritta in Roboto invece che in Manrope, con i bottoni del
      // Material di default.
      theme: buildAppTheme(),
      // Scaffold e non la vista nuda: è la superficie Material della radice, e
      // porta con sé MediaQuery, aree sicure e ScaffoldMessenger. Il suo fondo
      // resta invisibile sotto il gradiente opaco della vista.
      home: Scaffold(
        body: BootstrapErrorView(
          failure: widget.failure,
          onRetry: _retry,
          retrying: _retrying,
        ),
      ),
    );
  }
}
