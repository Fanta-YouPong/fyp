import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/notifications/services/device_id_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('genera un id una volta e lo riusa (stabile tra chiamate)', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final provider = DeviceIdProvider(prefs: prefs, random: Random(1));

    final a = await provider.get();
    final b = await provider.get();
    expect(a, isNotEmpty);
    expect(a, b, reason: 'stesso id nella stessa installazione');
    // Formato UUID v4.
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(a),
      isTrue,
    );
  });

  test(
    'persiste: un secondo provider sugli stessi prefs legge lo stesso id',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final id1 = await DeviceIdProvider(prefs: prefs, random: Random(2)).get();
      final id2 = await DeviceIdProvider(prefs: prefs, random: Random(3)).get();
      expect(id1, id2);
    },
  );

  test('reinstallazione (prefs vuoti) ⇒ id nuovo', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs1 = await SharedPreferences.getInstance();
    final vecchio = await DeviceIdProvider(
      prefs: prefs1,
      random: Random(4),
    ).get();

    // Simula reinstallazione: storage azzerato.
    SharedPreferences.setMockInitialValues({});
    final prefs2 = await SharedPreferences.getInstance();
    final nuovo = await DeviceIdProvider(
      prefs: prefs2,
      random: Random(5),
    ).get();

    expect(nuovo, isNot(vecchio));
  });
}
