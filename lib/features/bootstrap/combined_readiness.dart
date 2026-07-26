import 'package:flutter/foundation.dart';

import '../../core/router/auth_notifier.dart';

/// Unisce più sorgenti di prontezza in una sola per il gate di avvio.
///
/// Serve perché l'autenticazione e il precaricamento dei dati partono in
/// parallelo e devono essere entrambi conclusi prima di scoprire l'app: il
/// tempo totale è il maggiore dei due, non la loro somma.
class CombinedReadiness extends ChangeNotifier implements AppReadiness {
  CombinedReadiness(this.parts) {
    for (final part in parts) {
      part.addListener(notifyListeners);
    }
  }

  final List<AppReadiness> parts;

  @override
  bool get initialized => parts.every((part) => part.initialized);

  @override
  Future<void> retryResolution() =>
      Future.wait(parts.map((part) => part.retryResolution()));

  @override
  void dispose() {
    for (final part in parts) {
      part.removeListener(notifyListeners);
    }
    super.dispose();
  }
}
