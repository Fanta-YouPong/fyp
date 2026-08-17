import 'dart:convert';

import 'package:flutter/foundation.dart';

enum MarketTracePhase {
  auth,
  entitlement,
  query,
  indices,
  mapping,
  bloc,
  rendering,
}

enum MarketTraceOperation {
  route,
  session,
  gate,
  appMode,
  loadMarketDraft,
  userRoster,
  catalog,
  rosterCompleted,
  firestoreUser,
  firestoreRosterPlayers,
  firestoreCatalog,
  rosterIdSelection,
  playerDeserialization,
  catalogDeserialization,
  rosterCompletedMapping,
  blocTransition,
  pageEntry,
  meaningfulRender,
}

enum MarketTraceEvent { start, end, error, snapshot }

enum MarketTraceTemperature { cold, warm }

enum MarketTraceSource { cache, server }

enum MarketTraceState {
  authenticated,
  notAuthenticated,
  notPresentInPath,
  normal,
  readOnly,
  maintenance,
  emergencyLock,
  unknown,
  notExposedByClientSdk,
  loading,
  initial,
  alreadyCompleted,
  error,

  /// Esito terminale del CARICAMENTO fallito (`MarketStatus.loadError`).
  /// Distinto da [error], che copre il fallimento di un'azione a rosa gia'
  /// a schermo: i due hanno rimedi diversi e vanno contati separatamente.
  loadError,
}

enum MarketTraceErrorCategory {
  unknown,

  /// Il tetto sull'intero caricamento e' scaduto: nessuna eccezione dal
  /// backend, semplicemente non e' arrivata risposta. Categoria propria e non
  /// `unknown`, perche' e' il caso che FYP-CORE-B02 ha isolato e che va
  /// contato a parte in aggregazione.
  timeout,
  unavailable,
  permissionDenied,
  unauthenticated,
  cancelled,
  invalidArgument,
  deadlineExceeded,
  notFound,
  alreadyExists,
  resourceExhausted,
  failedPrecondition,
  aborted,
  outOfRange,
  unimplemented,
  internal,
  dataLoss,
}

/// A local, opt-in trace of a single Market load.
///
/// Its payload is deliberately limited to the closed enums and aggregate
/// numeric values in this file. There is no arbitrary metadata or exception
/// object/message input.
abstract class MarketLoadTrace {
  const MarketLoadTrace._();

  static const schemaVersion = 1;

  static const MarketLoadTrace disabled = _DisabledMarketLoadTrace();

  /// Builds the production trace using the only runtime activation switch.
  static MarketLoadTrace fromEnvironment() {
    const isEnabled = bool.fromEnvironment('FYP_MARKET_TRACE');
    if (!isEnabled) return disabled;

    return _EnabledMarketLoadTrace(
      runId: _newRunId(),
      nowMicros: _monotonicNowMicros(),
      writeLine: debugPrint,
    );
  }

  @visibleForTesting
  static MarketLoadTrace enabledForTest({
    required String runId,
    required int Function() nowMicros,
    required void Function(String) writeLine,
  }) {
    return _EnabledMarketLoadTrace(
      runId: runId,
      nowMicros: nowMicros,
      writeLine: writeLine,
    );
  }

  /// Null when tracing is disabled; the disabled path never generates one.
  String? get runId;

  MarketTraceSpan start(MarketTracePhase phase, MarketTraceOperation operation);

  void snapshot(
    MarketTracePhase phase,
    MarketTraceOperation operation, {
    int? documentCount,
    int? athleteCount,
    MarketTraceTemperature? temperature,
    MarketTraceSource? source,
    MarketTraceState? state,
    bool includeTotalElapsed = false,
  });
}

abstract class MarketTraceSpan {
  const MarketTraceSpan._();

  void end({
    int? documentCount,
    int? athleteCount,
    MarketTraceTemperature? temperature,
    MarketTraceSource? source,
    MarketTraceState? state,
  });

  void error(
    MarketTraceErrorCategory category, {
    int? documentCount,
    int? athleteCount,
    MarketTraceTemperature? temperature,
    MarketTraceSource? source,
    MarketTraceState? state,
  });
}

class _DisabledMarketLoadTrace extends MarketLoadTrace {
  const _DisabledMarketLoadTrace() : super._();

  @override
  String? get runId => null;

  @override
  MarketTraceSpan start(
    MarketTracePhase phase,
    MarketTraceOperation operation,
  ) => const _DisabledMarketTraceSpan();

  @override
  void snapshot(
    MarketTracePhase phase,
    MarketTraceOperation operation, {
    int? documentCount,
    int? athleteCount,
    MarketTraceTemperature? temperature,
    MarketTraceSource? source,
    MarketTraceState? state,
    bool includeTotalElapsed = false,
  }) {}
}

class _EnabledMarketLoadTrace extends MarketLoadTrace {
  _EnabledMarketLoadTrace({
    required String runId,
    required int Function() nowMicros,
    required void Function(String) writeLine,
  }) : _runId = runId,
       _nowMicros = nowMicros,
       _writeLine = writeLine,
       _startedAtMicros = nowMicros(),
       super._();

  final String _runId;
  final int Function() _nowMicros;
  final void Function(String) _writeLine;
  final int _startedAtMicros;
  var _sequence = 0;
  var _lastElapsedMs = 0;

  @override
  String get runId => _runId;

  @override
  MarketTraceSpan start(
    MarketTracePhase phase,
    MarketTraceOperation operation,
  ) {
    final elapsedMs = _emit(
      phase: phase,
      operation: operation,
      event: MarketTraceEvent.start,
    );
    return _EnabledMarketTraceSpan(
      trace: this,
      phase: phase,
      operation: operation,
      startedAtMs: elapsedMs,
    );
  }

  @override
  void snapshot(
    MarketTracePhase phase,
    MarketTraceOperation operation, {
    int? documentCount,
    int? athleteCount,
    MarketTraceTemperature? temperature,
    MarketTraceSource? source,
    MarketTraceState? state,
    bool includeTotalElapsed = false,
  }) {
    _emit(
      phase: phase,
      operation: operation,
      event: MarketTraceEvent.snapshot,
      documentCount: documentCount,
      athleteCount: athleteCount,
      temperature: temperature,
      source: source,
      state: state,
      includeTotalElapsed: includeTotalElapsed,
    );
  }

  int _emit({
    required MarketTracePhase phase,
    required MarketTraceOperation operation,
    required MarketTraceEvent event,
    int? durationMs,
    int? documentCount,
    int? athleteCount,
    MarketTraceTemperature? temperature,
    MarketTraceSource? source,
    MarketTraceState? state,
    MarketTraceErrorCategory? errorCategory,
    bool includeTotalElapsed = false,
  }) {
    // Il tracing e' OSSERVATIVO: non partecipa al risultato del caricamento.
    // Un sink non scrivibile (log chiuso, output rediretto) non deve poter
    // propagare nel percorso del mercato. Se lo facesse la prima chiamata di
    // trace, che in `_onLoadMarketDraft` sta fuori dal `try`, l'eccezione
    // uscirebbe dall'handler e lo stato resterebbe `loading`: il failure mode
    // di FYP-CORE-B02 ricreato dall'osservazione stessa.
    //
    // Il fallback resta l'ultimo tempo noto, che e' monotono: uno span aperto
    // con questo valore riporta durata 0, mai negativa.
    var elapsedMs = _lastElapsedMs;
    try {
      elapsedMs = _elapsedMs();
      final record = <String, Object>{
        'schemaVersion': MarketLoadTrace.schemaVersion,
        'runId': _runId,
        'sequence': ++_sequence,
        'phase': phase.name,
        'operation': operation.name,
        'event': event.name,
        'elapsedMs': elapsedMs,
      };
      if (durationMs != null) record['durationMs'] = durationMs;
      if (includeTotalElapsed) record['totalElapsedMs'] = elapsedMs;
      if (documentCount != null) record['documentCount'] = documentCount;
      if (athleteCount != null) record['athleteCount'] = athleteCount;
      if (temperature != null) record['temperature'] = temperature.name;
      if (source != null) record['source'] = source.name;
      if (state != null) record['state'] = state.name;
      if (errorCategory != null) {
        record['errorCategory'] = errorCategory.name;
      }
      _writeLine('[market-trace] ${jsonEncode(record)}');
    } catch (_) {
      // Silenzioso di proposito: segnalare il guasto richiederebbe a sua
      // volta di scrivere da qualche parte. Una traccia mancante si vede
      // dall'aggregazione (record incompleti), un caricamento rotto no.
    }
    return elapsedMs;
  }

  int _elapsedMs() {
    final candidate = (_nowMicros() - _startedAtMicros) ~/ 1000;
    final elapsedMs = candidate < 0 ? 0 : candidate;
    if (elapsedMs > _lastElapsedMs) _lastElapsedMs = elapsedMs;
    return _lastElapsedMs;
  }
}

class _EnabledMarketTraceSpan extends MarketTraceSpan {
  _EnabledMarketTraceSpan({
    required _EnabledMarketLoadTrace trace,
    required MarketTracePhase phase,
    required MarketTraceOperation operation,
    required int startedAtMs,
  }) : _trace = trace,
       _phase = phase,
       _operation = operation,
       _startedAtMs = startedAtMs,
       super._();

  final _EnabledMarketLoadTrace _trace;
  final MarketTracePhase _phase;
  final MarketTraceOperation _operation;
  final int _startedAtMs;
  var _isClosed = false;

  @override
  void end({
    int? documentCount,
    int? athleteCount,
    MarketTraceTemperature? temperature,
    MarketTraceSource? source,
    MarketTraceState? state,
  }) {
    if (_isClosed) return;
    _isClosed = true;
    _trace._emit(
      phase: _phase,
      operation: _operation,
      event: MarketTraceEvent.end,
      durationMs: _durationMs(),
      documentCount: documentCount,
      athleteCount: athleteCount,
      temperature: temperature,
      source: source,
      state: state,
    );
  }

  @override
  void error(
    MarketTraceErrorCategory category, {
    int? documentCount,
    int? athleteCount,
    MarketTraceTemperature? temperature,
    MarketTraceSource? source,
    MarketTraceState? state,
  }) {
    if (_isClosed) return;
    _isClosed = true;
    _trace._emit(
      phase: _phase,
      operation: _operation,
      event: MarketTraceEvent.error,
      durationMs: _durationMs(),
      documentCount: documentCount,
      athleteCount: athleteCount,
      temperature: temperature,
      source: source,
      state: state,
      errorCategory: category,
    );
  }

  int _durationMs() => _trace._elapsedMs() - _startedAtMs;
}

class _DisabledMarketTraceSpan extends MarketTraceSpan {
  const _DisabledMarketTraceSpan() : super._();

  @override
  void end({
    int? documentCount,
    int? athleteCount,
    MarketTraceTemperature? temperature,
    MarketTraceSource? source,
    MarketTraceState? state,
  }) {}

  @override
  void error(
    MarketTraceErrorCategory category, {
    int? documentCount,
    int? athleteCount,
    MarketTraceTemperature? temperature,
    MarketTraceSource? source,
    MarketTraceState? state,
  }) {}
}

String _newRunId() => 'market-${DateTime.now().microsecondsSinceEpoch}';

int Function() _monotonicNowMicros() {
  final stopwatch = Stopwatch()..start();
  return () => stopwatch.elapsedMicroseconds;
}
