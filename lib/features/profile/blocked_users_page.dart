import 'package:flutter/material.dart';

import '../../core/widgets/local_block_action.dart';
import '../../core/layout/responsive.dart';
import '../../core/moderation/blocked_users_store.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/status_banner.dart';

/// Gli utenti nascosti su questo dispositivo, con il modo di riammetterli.
///
/// **Perché serve una pagina e non basta il gesto di blocco.** Un blocco senza
/// un elenco è una porta che si chiude e basta: chi blocca per sbaglio, o
/// cambia idea, non ha nessun modo di tornare indietro — e un blocco
/// irreversibile è peggio del problema che risolve.
///
/// Si mostrano gli `uid` e non i nomi: il nome è esattamente la cosa che si è
/// scelto di non vedere più, e ripescarlo qui vanificherebbe il blocco. Chi
/// vuole rivederlo lo sblocca.
class BlockedUsersPage extends StatelessWidget {
  const BlockedUsersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BlockedUsersScope.maybeOf(context);
    final uid = (store?.uid ?? const <String>{}).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Utenti bloccati')),
      body: SafeArea(
        child: ContentWidth(
          child: uid.isEmpty
              ? const EmptyState(
                  icon: Icons.visibility_off_outlined,
                  title: 'Nessun utente bloccato',
                  message:
                      'Quando nascondi qualcuno dalla classifica o da una '
                      'lega, lo ritrovi qui e puoi rimetterlo visibile.',
                )
              : ListView(
                  padding: const EdgeInsets.all(AppLayout.pagePadding),
                  children: [
                    // Il limite si dichiara, non si lascia intuire: un utente
                    // che crede di aver bloccato qualcuno «ovunque» si fida di
                    // una protezione che non c'è.
                    const StatusBanner(
                      kind: StatusKind.info,
                      message:
                          'Il blocco vale solo su questo dispositivo: nasconde '
                          'nome e immagine a te, non rimuove nulla per gli '
                          'altri e non impedisce a quella persona di vedere il '
                          'tuo profilo.',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    for (final u in uid)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.person_off_outlined,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        title: const Text(kEtichettaUtenteBloccato),
                        subtitle: Text(
                          u,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        trailing: TextButton(
                          onPressed: () {
                            if (store != null) {
                              setLocalBlockWithUndo(
                                context,
                                store,
                                u,
                                blocked: false,
                              );
                            }
                          },
                          child: const Text('Sblocca'),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
