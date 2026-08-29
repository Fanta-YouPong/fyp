import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'player_avatar_circle.dart';

/// L'avatar dell'utente come **varco verso il Profilo**.
///
/// **Perché esiste.** Il Profilo ha lasciato la barra in fondo: quel quinto
/// posto ora è delle Leghe private, che sono una destinazione da visitare, non
/// una pagina di impostazioni. Ma un Profilo raggiungibile da un solo punto è
/// un Profilo che si cerca; e la testata è dove l'avatar viene cercato, in
/// qualunque app.
///
/// **Perché legge da sé.** Ogni schermata principale ha già la propria fonte
/// di dati e nessuna passa l'utente alle altre: chiedere a ciascuna di
/// procurarsi nome e foto per disegnare un avatar significherebbe cinque
/// percorsi diversi per lo stesso pixel. Qui c'è UNA lettura, di UN documento,
/// e degrada a iniziali se non c'è niente da mostrare.
///
/// **Perché `push` e non `go`.** Il Profilo è fuori dalla shell: con `go` la
/// shell verrebbe smontata e con lei la barra, il `PopScope` e il dialogo
/// d'uscita. Con `push` il Profilo si apre sopra, con la sua freccia indietro,
/// e la scheda da cui si è partiti resta dov'era.
class ProfileAvatarButton extends StatefulWidget {
  const ProfileAvatarButton({super.key, this.radius = 18, this.uidOverride});

  final double radius;

  /// Solo per i test: evita di dover montare Firebase Auth.
  final String? uidOverride;

  @override
  State<ProfileAvatarButton> createState() => _ProfileAvatarButtonState();
}

class _ProfileAvatarButtonState extends State<ProfileAvatarButton> {
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _stream;

  @override
  void initState() {
    super.initState();
    // Stream creato UNA volta: in `build` verrebbe ricreato a ogni frame.
    //
    // In try/catch perché questo widget vive nella testata di CINQUE
    // schermate: se l'accesso a Firebase lancia — e lancia in ogni widget
    // test che non lo inizializza, oltre che nei primissimi istanti
    // dell'avvio — la conseguenza sarebbe che l'intera schermata non si
    // disegna. Un avatar è un ornamento con una funzione: se non sa chi
    // ritrarre disegna il ripiego, non tira giù la pagina con sé.
    try {
      final uid = widget.uidOverride ?? FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        _stream = FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .snapshots();
      }
    } catch (_) {
      _stream = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Profilo',
      child: Padding(
        // 48dp di bersaglio attorno a un avatar da 36: il minimo tattile non
        // si ottiene ingrandendo il disegno, si ottiene allargando l'area.
        padding: const EdgeInsets.all(6),
        child: InkWell(
          key: const ValueKey('profile-avatar-button'),
          onTap: () => context.push('/profile'),
          customBorder: const CircleBorder(),
          child: _avatar(),
        ),
      ),
    );
  }

  Widget _avatar() {
    final stream = _stream;
    if (stream == null) return _disegna('', '');
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snap) {
        final dati = snap.data?.data();
        return _disegna(
          dati?['profileImageUrl']?.toString() ?? '',
          (dati?['teamName']?.toString().isNotEmpty ?? false)
              ? dati!['teamName'].toString()
              : dati?['username']?.toString() ?? '',
        );
      },
    );
  }

  Widget _disegna(String url, String nome) =>
      PlayerAvatarCircle(avatarUrl: url, name: nome, radius: widget.radius);
}
