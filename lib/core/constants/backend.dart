/// Costanti dell'infrastruttura backend.
///
/// La regione DEVE combaciare con `REGION` in functions/index.js: le callable
/// v2 non hanno fallback cross-region, una regione sbagliata dà NOT_FOUND.
const String kFunctionsRegion = 'us-east1';

/// Ambiente dell'app: 'prod' (default) o 'beta' (piano v3 B2). La beta chiusa
/// si builda con `--flavor beta --dart-define=FYP_ENV=beta` e punta al
/// progetto Firebase separato con suffisso -beta; il Profilo mostra
/// l'ambiente accanto alla versione.
const String kFypEnv = String.fromEnvironment('FYP_ENV', defaultValue: 'prod');
