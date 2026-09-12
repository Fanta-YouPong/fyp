// IL MARCATORE DUREVOLE, sull'implementazione vera.
//
// Le altre prove usano un finto in memoria e verificano la POLITICA. Qui si
// verifica che il pezzo che scrive davvero su `shared_preferences` faccia
// quello che la politica presume: che il valore sia l'uid, e che sparisca.

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/router/password_setup_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  const store = SharedPrefsPasswordSetupStore();

  test('senza marcatore non e’ in sospeso per nessuno', () async {
    expect(await store.inSospesoPer('chiunque'), isFalse);
  });

  test('segnato un uid, e’ in sospeso SOLO per quello', () async {
    await store.segna('mezzo-iscritto');
    expect(await store.inSospesoPer('mezzo-iscritto'), isTrue);
    expect(
      await store.inSospesoPer('qualcun-altro'),
      isFalse,
      reason: 'il marcatore porta l’uid, non un booleano',
    );
  });

  test('sopravvive a una nuova istanza: e’ il punto di tutto', () async {
    await store.segna('mezzo-iscritto');
    // Un'altra istanza e' quello che trova l'app al riavvio.
    const altra = SharedPrefsPasswordSetupStore();
    expect(await altra.inSospesoPer('mezzo-iscritto'), isTrue);
  });

  test('pulito, non e’ piu’ in sospeso', () async {
    await store.segna('mezzo-iscritto');
    await store.pulisci();
    expect(await store.inSospesoPer('mezzo-iscritto'), isFalse);
  });

  test('un secondo segna sostituisce il primo', () async {
    await store.segna('primo');
    await store.segna('secondo');
    expect(await store.inSospesoPer('primo'), isFalse);
    expect(await store.inSospesoPer('secondo'), isTrue);
  });
}
