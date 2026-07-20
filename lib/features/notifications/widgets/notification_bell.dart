import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../services/notification_repository.dart';

/// Icona a campanella con badge delle non lette, per le AppBar.
///
/// Il badge:
/// - si aggiorna in tempo reale (stream limitato a 100 documenti, mai l'intero
///   storico);
/// - non compare a zero;
/// - mostra "99+" oltre la soglia;
/// - è accessibile (Semantics con il conteggio) e non copre l'icona.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key, this.repository, this.color});

  final NotificationRepository? repository;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final repo = repository ?? NotificationRepository();
    final icona = color ?? AppColors.brandBlue;

    final bottone = IconButton(
      tooltip: 'Notifiche',
      icon: Icon(Icons.notifications_none_rounded, color: icona),
      onPressed: () => context.push('/notifications'),
    );

    if (uid == null) return bottone;

    return StreamBuilder<int>(
      stream: repo.conteggioNonLette(uid),
      builder: (context, snap) {
        final n = snap.data ?? 0;
        if (n <= 0) return bottone;
        final etichetta = n >= NotificationRepository.unreadCap ? '99+' : '$n';
        return Semantics(
          label: 'Notifiche, $n non lette',
          button: true,
          child: Stack(
            alignment: Alignment.center,
            children: [
              bottone,
              Positioned(
                top: 8,
                right: 6,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    constraints: const BoxConstraints(minWidth: 18),
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.surface, width: 1.5),
                    ),
                    child: Text(
                      etichetta,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
