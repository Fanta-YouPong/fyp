import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/user_model.dart';

/// Il residuo dei crediti lo scrive il server con la rosa: la Home lo mostra
/// nella card «Completa la tua rosa» (audit UI del 15/10/2026, intervento 4).
void main() {
  test('budgetResiduo letto se numerico, altrimenti null', () async {
    final db = FakeFirebaseFirestore();
    final utenti = db.collection('users');
    await utenti.doc('a').set({'username': 'a', 'budgetResiduo': 182});
    await utenti.doc('b').set({'username': 'b', 'budgetResiduo': 12.0});
    await utenti.doc('c').set({'username': 'c'});
    await utenti.doc('d').set({'username': 'd', 'budgetResiduo': 'molti'});

    Future<int?> residuo(String id) async =>
        UserModel.fromFirestore(await utenti.doc(id).get()).budgetResiduo;

    expect(await residuo('a'), 182);
    expect(await residuo('b'), 12);
    expect(await residuo('c'), isNull);
    expect(await residuo('d'), isNull);
  });
}
