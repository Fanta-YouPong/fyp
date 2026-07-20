/// Sonda di raggiungibilità per le piattaforme senza `dart:io` (web).
///
/// Sul web non esiste una risoluzione DNS accessibile da Dart, e le richieste
/// di rete sono soggette a CORS: una sonda darebbe falsi negativi. Lì ci si
/// ferma a ciò che dice `connectivity_plus`, che è comunque il segnale
/// principale.
Future<bool> raggiungeInternet() async => true;
