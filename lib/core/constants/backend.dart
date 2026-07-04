/// Costanti dell'infrastruttura backend.
///
/// La regione DEVE combaciare con `REGION` in functions/index.js: le callable
/// v2 non hanno fallback cross-region, una regione sbagliata dà NOT_FOUND.
const String kFunctionsRegion = 'us-east1';
