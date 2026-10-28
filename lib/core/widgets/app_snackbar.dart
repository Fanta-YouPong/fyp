import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum SnackKind { success, error, info }

/// Snackbar standard dell'app: colore semantico, icona, testo leggibile.
/// Unico punto di stile per i feedback transienti.
void showAppSnack(
  BuildContext context,
  String message, {
  SnackKind kind = SnackKind.info,
  VoidCallback? onUndo,
}) {
  final (color, icon) = switch (kind) {
    SnackKind.success => (AppColors.successInk, Icons.check_circle_rounded),
    SnackKind.error => (AppColors.error, Icons.error_outline_rounded),
    SnackKind.info => (AppColors.brandDark, Icons.info_outline_rounded),
  };

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: color,
        duration: Duration(seconds: onUndo == null ? 4 : 8),
        action: onUndo == null
            ? null
            : SnackBarAction(label: 'Annulla', onPressed: onUndo),
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}
