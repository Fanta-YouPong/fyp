import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Fornisce un identificatore stabile del dispositivo per la registrazione FCM.
///
/// Il `deviceId` è un UUID v4 casuale generato UNA volta e persistito con
/// SharedPreferences. Deliberatamente NON deriva da:
/// - token FCM (cambia nel tempo);
/// - modello del telefono / Android ID / identificatori hardware (privacy,
///   e non distinguono due installazioni sullo stesso device);
/// - dati dell'utente (lo stesso device può essere usato da più account).
///
/// Conseguenza voluta: reinstallando l'app SharedPreferences è vuoto e nasce un
/// nuovo `deviceId`. Il vecchio documento dispositivo resta orfano finché il
/// backend non lo invalida (token non più registrato ⇒ pulizia periodica).
class DeviceIdProvider {
  DeviceIdProvider({SharedPreferences? prefs, Random? random})
    : _prefsOverride = prefs,
      _random = random ?? Random.secure();

  static const _key = 'fyp.notifications.deviceId';

  final SharedPreferences? _prefsOverride;
  final Random _random;
  String? _cached;

  Future<String> get() async {
    if (_cached != null) return _cached!;
    final prefs = _prefsOverride ?? await SharedPreferences.getInstance();
    final existing = prefs.getString(_key);
    if (existing != null && existing.isNotEmpty) {
      return _cached = existing;
    }
    final generated = _uuidV4();
    await prefs.setString(_key, generated);
    return _cached = generated;
  }

  /// UUID v4 senza dipendenze esterne (16 byte casuali, versione/variante fissate).
  String _uuidV4() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // versione 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variante RFC 4122
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
