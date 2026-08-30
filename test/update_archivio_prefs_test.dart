import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/app_mode/update_gate_notifier.dart';
import 'package:fyp/core/app_mode/update_requirement.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// La memoria su disco VERA.
///
/// Tutti gli altri test del muro iniettano un archivio finto, quindi questa
/// classe non veniva eseguita da nulla — proprio quella su cui poggia la
/// promessa del muro da sloggati.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ArchivioRequisitoPrefs> archivio() async =>
      ArchivioRequisitoPrefs(prefs: await SharedPreferences.getInstance());

  const requisito = UpdateRequirement(
    minVersion: '1.4.0',
    minBuild: 12,
    titolo: 'Aggiorna',
    iosUrl: 'https://apps.apple.com/app/id1',
  );

  test('scritto e riletto è lo stesso requisito', () async {
    final a = await archivio();
    await a.scrivi(requisito);

    expect(await a.leggi(), requisito);
  });

  test('scrivere null cancella tutto, data compresa', () async {
    final prefs = await SharedPreferences.getInstance();
    final a = ArchivioRequisitoPrefs(prefs: prefs);
    await a.scrivi(requisito);
    await a.scrivi(null);

    expect(await a.leggi(), isNull);
    expect(prefs.getString(ArchivioRequisitoPrefs.chiave), isNull);
    expect(prefs.getInt(ArchivioRequisitoPrefs.chiaveData), isNull);
  });

  test('una copia corrotta non blocca l\'app', () async {
    SharedPreferences.setMockInitialValues({
      ArchivioRequisitoPrefs.chiave: 'non è json',
      ArchivioRequisitoPrefs.chiaveData: DateTime.now().millisecondsSinceEpoch,
    });

    expect(await (await archivio()).leggi(), isNull);
  });

  test('una copia scaduta decade: il blocco non è per sempre', () async {
    // È la valvola di sicurezza del fail open. Il muro copre anche /login e
    // `config/appMode` si legge solo da autenticati: senza scadenza, una
    // soglia pubblicata per sbaglio resterebbe addosso a chi perde la sessione
    // e non potrebbe più essere ritirata da nessuno.
    final vecchia = DateTime.now().subtract(
      ArchivioRequisitoPrefs.scadenza + const Duration(hours: 1),
    );
    SharedPreferences.setMockInitialValues({
      ArchivioRequisitoPrefs.chiave: jsonEncode(requisito.toJson()),
      ArchivioRequisitoPrefs.chiaveData: vecchia.millisecondsSinceEpoch,
    });

    expect(await (await archivio()).leggi(), isNull);
  });

  test('una copia ancora fresca vale', () async {
    final ieri = DateTime.now().subtract(const Duration(days: 1));
    SharedPreferences.setMockInitialValues({
      ArchivioRequisitoPrefs.chiave: jsonEncode(requisito.toJson()),
      ArchivioRequisitoPrefs.chiaveData: ieri.millisecondsSinceEpoch,
    });

    expect(await (await archivio()).leggi(), requisito);
  });

  test('una copia senza data non si usa', () async {
    SharedPreferences.setMockInitialValues({
      ArchivioRequisitoPrefs.chiave: jsonEncode(requisito.toJson()),
    });

    expect(await (await archivio()).leggi(), isNull);
  });

  test('una data nel futuro scarta la copia', () async {
    // L'orologio del telefono non è attendibile, e nel dubbio si lascia
    // l'app aperta.
    final domani = DateTime.now().add(const Duration(days: 2));
    SharedPreferences.setMockInitialValues({
      ArchivioRequisitoPrefs.chiave: jsonEncode(requisito.toJson()),
      ArchivioRequisitoPrefs.chiaveData: domani.millisecondsSinceEpoch,
    });

    expect(await (await archivio()).leggi(), isNull);
  });
}
