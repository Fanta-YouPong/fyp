import 'package:flutter/material.dart';

import '../../../core/services/auth_service.dart';
import '../../../core/utils/error_messages.dart';

/// Lunghezza minima della password, come alla registrazione.
const int kPasswordMinLunghezza = 6;

/// Cambio password IN-APP.
///
/// C'era solo "Reimposta password", che invia una mail: funziona, ma obbliga a
/// uscire dall'app e ad avere accesso alla casella — cioè proprio ciò che può
/// mancare nel momento in cui si vuole cambiare una password perché la si
/// crede compromessa.
///
/// Restituisce true se il cambio è andato a buon fine.
Future<bool?> mostraCambiaPassword(
  BuildContext context, {
  required AuthService authService,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => _CambiaPasswordDialog(authService: authService),
  );
}

class _CambiaPasswordDialog extends StatefulWidget {
  const _CambiaPasswordDialog({required this.authService});

  final AuthService authService;

  @override
  State<_CambiaPasswordDialog> createState() => _CambiaPasswordDialogState();
}

class _CambiaPasswordDialogState extends State<_CambiaPasswordDialog> {
  final _attuale = TextEditingController();
  final _nuova = TextEditingController();
  final _conferma = TextEditingController();
  bool _inCorso = false;
  String? _errore;

  @override
  void dispose() {
    _attuale.dispose();
    _nuova.dispose();
    _conferma.dispose();
    super.dispose();
  }

  bool get _puoConfermare =>
      _attuale.text.isNotEmpty &&
      _nuova.text.length >= kPasswordMinLunghezza &&
      _nuova.text == _conferma.text &&
      // Cambiare password con la stessa password non è un cambio: il server
      // accetterebbe senza dire niente, e l'utente resterebbe convinto di
      // averla cambiata.
      _nuova.text != _attuale.text;

  Future<void> _conferma_() async {
    setState(() {
      _inCorso = true;
      _errore = null;
    });
    try {
      await widget.authService.updatePassword(
        passwordAttuale: _attuale.text,
        nuovaPassword: _nuova.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _inCorso = false;
        _errore = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cambia password'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _attuale,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Password attuale',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nuova,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Nuova password',
                helperText: 'Almeno $kPasswordMinLunghezza caratteri',
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _conferma,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Ripeti la nuova password',
                errorText:
                    _conferma.text.isNotEmpty && _conferma.text != _nuova.text
                    ? 'Le due password non coincidono'
                    : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (_errore != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _errore!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _inCorso ? null : () => Navigator.of(context).pop(),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: (_puoConfermare && !_inCorso) ? _conferma_ : null,
          child: Text(_inCorso ? 'Attendi…' : 'Cambia'),
        ),
      ],
    );
  }
}
