import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/models/user_model.dart';
import '../../../core/utils/error_messages.dart';

/// Lunghezze ammesse da `userProfiloValido` nelle Security Rules.
///
/// SPECCHIO di firestore.rules (repo gestfyp): là il vincolo è autoritativo,
/// qui evita solo che l'utente scopra il limite tramite un permission-denied,
/// che l'app può tradurre solo in "Riprova".
const int kNomeMinLunghezza = 1;
const int kNomeMaxLunghezza = 40;

/// Modifica di username e nome squadra.
///
/// Erano gli unici dati del profilo che l'utente vedeva e non poteva
/// correggere: un refuso nel nome squadra restava lì per tutta la stagione, e
/// compare in classifica accanto al punteggio.
///
/// L'email NON è qui: le rules la rendono immutabile sul documento utente
/// (`userCampiImmutabili`), quindi cambiarla solo in Firebase Auth lascerebbe
/// i due valori divergenti — quello mostrato in app e quello con cui si
/// accede. Serve una callable lato server, che vive nell'altra repo.
Future<bool?> mostraModificaProfilo(
  BuildContext context, {
  required UserModel user,
  FirebaseFirestore? firestore,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => _ModificaProfiloDialog(user: user, firestore: firestore),
  );
}

class _ModificaProfiloDialog extends StatefulWidget {
  const _ModificaProfiloDialog({required this.user, this.firestore});

  final UserModel user;
  final FirebaseFirestore? firestore;

  @override
  State<_ModificaProfiloDialog> createState() => _ModificaProfiloDialogState();
}

class _ModificaProfiloDialogState extends State<_ModificaProfiloDialog> {
  late final TextEditingController _username = TextEditingController(
    text: widget.user.username,
  );
  late final TextEditingController _teamName = TextEditingController(
    text: widget.user.teamName,
  );
  bool _salvando = false;
  String? _errore;

  @override
  void dispose() {
    _username.dispose();
    _teamName.dispose();
    super.dispose();
  }

  bool _valido(String v) {
    final t = v.trim();
    return t.length >= kNomeMinLunghezza && t.length <= kNomeMaxLunghezza;
  }

  bool get _puoSalvare =>
      _valido(_username.text) &&
      _valido(_teamName.text) &&
      (_username.text.trim() != widget.user.username ||
          _teamName.text.trim() != widget.user.teamName);

  Future<void> _salva() async {
    setState(() {
      _salvando = true;
      _errore = null;
    });
    try {
      final db = widget.firestore ?? FirebaseFirestore.instance;
      await db.collection('users').doc(widget.user.id).update({
        'username': _username.text.trim(),
        'teamName': _teamName.text.trim(),
        // Le rules accettano `updatedAt` solo se vale esattamente
        // request.time: dev'essere il timestamp del server, non l'orologio
        // del telefono.
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _errore = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Modifica profilo'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _username,
            autofocus: true,
            maxLength: kNomeMaxLunghezza,
            decoration: const InputDecoration(
              labelText: 'Nome utente',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _teamName,
            maxLength: kNomeMaxLunghezza,
            decoration: const InputDecoration(
              labelText: 'Nome squadra',
              helperText: 'Compare in classifica',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_errore != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _errore!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.of(context).pop(),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: (_puoSalvare && !_salvando) ? _salva : null,
          child: Text(_salvando ? 'Salvataggio…' : 'Salva'),
        ),
      ],
    );
  }
}
