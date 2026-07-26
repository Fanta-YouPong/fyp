import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../theme/app_colors.dart';
import 'fyp_loader_spec.dart';
import 'fyp_paddle_flip.dart';

/// Il progetto non ha un'infrastruttura di logging: in release resta silenzioso.
///
/// Attivo anche in profile mode, perché è lì che si misurano i tempi reali:
/// una build debug è troppo lenta per essere rappresentativa.
void logLoader(String message) {
  if (!kReleaseMode) debugPrint('[loader] $message');
}

/// Animazione di caricamento di FantaYouPong, ricostruita a runtime alla
/// frequenza del display con un solo [AnimationController].
///
/// Il componente si occupa **soltanto** dell'animazione: non conosce Firebase,
/// non conosce le rotte, non naviga. Il chiamante gli dice se il caricamento
/// reale è concluso tramite [ready] e viene richiamato con
/// [onExitPointReached] quando l'animazione ha raggiunto una posa in cui è
/// visivamente pulito uscire.
///
/// Il ciclo di vita è: animazione principale (1.400 ms) → se il chiamante non è
/// ancora pronto, ciclo di attesa leggero sullo stesso controller → uscita.
class FypLoaderAnimation extends StatefulWidget {
  const FypLoaderAnimation({
    super.key,
    required this.ready,
    required this.onExitPointReached,
    this.paddleCanvas = FypLoaderSpec.paddleCanvas,
    this.reduceMotion,
    this.precacheAssets = true,
  });

  /// Chiavi dei livelli della scena, così i test possono verificare quale
  /// faccia è a schermo senza ispezionare i pixel.
  static const Key frontKey = Key('fyp-loader-front');
  static const Key edgeKey = Key('fyp-loader-edge');
  static const Key backKey = Key('fyp-loader-back');
  static const Key ballKey = Key('fyp-loader-ball');
  static const Key impactKey = Key('fyp-loader-impact');
  static const Key logoKey = Key('fyp-loader-logo');
  static const Key fallbackKey = Key('fyp-loader-fallback');

  /// `true` quando il caricamento reale è concluso. Il widget non sa e non deve
  /// sapere che cosa sia stato caricato.
  final bool ready;

  /// Invocato **una sola volta**, quando [ready] è vero e l'animazione ha
  /// raggiunto un punto di uscita sicuro.
  final VoidCallback onExitPointReached;

  /// Lato del canvas racchetta in px logici (intervallo utile 180–240).
  final double paddleCanvas;

  /// Forza la modalità movimento ridotto. Se `null` si legge l'impostazione di
  /// accessibilità del sistema. Serve ai test.
  final bool? reduceMotion;

  /// Il precaching richiede `runAsync` nel binding di test e renderebbe non
  /// deterministica la guida del controller: i widget test lo disattivano.
  final bool precacheAssets;

  @override
  State<FypLoaderAnimation> createState() => _FypLoaderAnimationState();
}

class _FypLoaderAnimationState extends State<FypLoaderAnimation>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  bool _reduceMotion = false;
  bool _resolvedDependencies = false;
  bool _assetsReady = false;
  bool _exitNotified = false;
  bool _fallbackVisible = false;
  bool _accelerated = false;

  /// Istante dell'animazione, in ms, in cui [FypLoaderAnimation.ready] è
  /// diventato vero: decide quale punto di uscita usare.
  double? _readyAtMs;

  /// In movimento ridotto non c'è un controller da interrogare: la durata
  /// minima del fallback è scandita da un timer, non dall'orologio di sistema,
  /// così resta coerente con lo scheduler anche sotto test.
  bool _minimumElapsed = false;
  Timer? _reduceMotionTimer;

  // Widget immagine costruiti una volta sola: passarli identici a ogni frame
  // evita di ricreare gli ImageProvider e di far ripartire la decodifica.
  Widget? _front;
  Widget? _edge;
  Widget? _back;
  Widget? _ball;
  Widget? _impact;
  Widget? _logo;

  double get _impactHeight =>
      widget.paddleCanvas /
      FypLoaderSpec.paddleCanvas *
      FypLoaderSpec.impactCanvas *
      96 /
      128;

  double get _scale => widget.paddleCanvas / FypLoaderSpec.paddleCanvas;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resolvedDependencies) return;
    _resolvedDependencies = true;

    _reduceMotion =
        widget.reduceMotion ?? MediaQuery.disableAnimationsOf(context);

    // Se il chiamante è già pronto al momento del mount non arriverà nessun
    // didUpdateWidget: la prima valutazione va comunque programmata.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _evaluateExit();
    });

    if (_reduceMotion) {
      _reduceMotionTimer = Timer(FypLoaderSpec.reduceMotionMinimum, () {
        if (!mounted) return;
        _minimumElapsed = true;
        _evaluateExit();
      });
      if (widget.precacheAssets) {
        _prepareFallback();
      } else {
        _assetsReady = true;
        _fallbackVisible = true;
      }
      return;
    }

    _controller = AnimationController(
      vsync: this,
      duration: FypLoaderSpec.totalDuration,
    )..addListener(_evaluateExit);

    _buildLayers();

    if (widget.precacheAssets) {
      _precacheAll();
    } else {
      // Siamo ancora prima del build: assegnare direttamente evita un
      // setState fuori tempo.
      _assetsReady = true;
      _runMainPhase();
    }
  }

  @override
  void didUpdateWidget(FypLoaderAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready && !oldWidget.ready) _evaluateExit();
  }

  @override
  void dispose() {
    _reduceMotionTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Asset
  // ------------------------------------------------------------------

  /// Ridimensiona in fase di decodifica: il logo sorgente è 1024×1024 e senza
  /// `cacheWidth` occuperebbe 4 MB di bitmap per essere disegnato a 92 px.
  ImageProvider _provider(String asset, double displayPx, double dpr) =>
      ResizeImage(
        AssetImage(asset),
        width: (displayPx * dpr).round(),
        allowUpscaling: false,
      );

  void _buildLayers() {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final canvas = widget.paddleCanvas;
    final ballSize = FypLoaderSpec.ballCanvas * _scale;
    final impactWidth = FypLoaderSpec.impactCanvas * _scale;
    final logoSize = FypLoaderSpec.logoSize * _scale;

    Widget layer(Key key, String asset, double w, double h) => Image(
      key: key,
      image: _provider(asset, w, dpr),
      width: w,
      height: h,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      // Un asset mancante non deve mai far crollare la schermata di avvio.
      errorBuilder: (_, _, _) => SizedBox(width: w, height: h),
    );

    _front = layer(
      FypLoaderAnimation.frontKey,
      FypLoaderSpec.paddleFront,
      canvas,
      canvas,
    );
    _edge = layer(
      FypLoaderAnimation.edgeKey,
      FypLoaderSpec.paddleEdge,
      canvas,
      canvas,
    );
    _back = layer(
      FypLoaderAnimation.backKey,
      FypLoaderSpec.paddleBack,
      canvas,
      canvas,
    );
    _ball = layer(
      FypLoaderAnimation.ballKey,
      FypLoaderSpec.ball,
      ballSize,
      ballSize,
    );
    _impact = layer(
      FypLoaderAnimation.impactKey,
      FypLoaderSpec.impactLines,
      impactWidth,
      _impactHeight,
    );
    _logo = layer(
      FypLoaderAnimation.logoKey,
      FypLoaderSpec.logo,
      logoSize,
      logoSize,
    );
  }

  /// Senza precaching Image decodifica in modo asincrono e i primi frame
  /// sarebbero vuoti: la racchetta comparirebbe in ritardo sull'ingresso.
  Future<void> _precacheAll() async {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final canvas = widget.paddleCanvas;
    final ballSize = FypLoaderSpec.ballCanvas * _scale;
    final impactWidth = FypLoaderSpec.impactCanvas * _scale;
    final logoSize = FypLoaderSpec.logoSize * _scale;

    try {
      await Future.wait([
        _precache(FypLoaderSpec.paddleFront, canvas, dpr),
        _precache(FypLoaderSpec.paddleEdge, canvas, dpr),
        _precache(FypLoaderSpec.paddleBack, canvas, dpr),
        _precache(FypLoaderSpec.ball, ballSize, dpr),
        _precache(FypLoaderSpec.impactLines, impactWidth, dpr),
        _precache(FypLoaderSpec.logo, logoSize, dpr),
      ]).timeout(FypLoaderSpec.precacheBudget);
    } on TimeoutException {
      // Una decodifica lenta o bloccata non deve congelare l'avvio: partiamo
      // comunque e i livelli compariranno appena pronti.
      logLoader('Precaching oltre il tempo previsto: parto senza attendere');
    }

    if (!mounted) return;
    setState(() => _assetsReady = true);
    _runMainPhase();
  }

  Future<void> _precache(String asset, double displayPx, double dpr) async {
    if (!mounted) return;
    try {
      await precacheImage(_provider(asset, displayPx, dpr), context);
    } catch (_) {
      // Un asset non caricabile è già gestito dall'errorBuilder del layer:
      // l'animazione prosegue senza quel livello invece di bloccare l'avvio.
    }
  }

  Future<void> _prepareFallback() async {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final scene = FypLoaderSpec.sceneSize(widget.paddleCanvas);
    await _precache(FypLoaderSpec.fallback, scene, dpr);
    if (!mounted) return;
    setState(() {
      _assetsReady = true;
      _fallbackVisible = true;
    });
    _evaluateExit();
  }

  // ------------------------------------------------------------------
  // Fasi e punti di uscita
  // ------------------------------------------------------------------

  void _runMainPhase({Duration? duration}) {
    final c = _controller;
    if (c == null) return;
    c
        .animateTo(
          FypLoaderSpec.mainEnd,
          duration: duration ?? const Duration(milliseconds: 1400),
        )
        .whenCompleteOrCancel(() {
          if (!mounted || _exitNotified) return;
          // Interrotta per accelerare: non è la fine della fase principale.
          if (c.value < FypLoaderSpec.mainEnd - 0.001) return;
          // Caricamento prolungato: niente ripetizione del giro né del fade del
          // logo. Resta la posa finale, con la sola pallina che deriva piano.
          c.repeat(
            min: FypLoaderSpec.mainEnd,
            max: 1.0,
            reverse: true,
            period: const Duration(milliseconds: 1600),
          );
        });
  }

  /// Comprime il tempo della scena restante quando il bootstrap si è già
  /// concluso: la coreografia resta intera — logo compreso — ma scorre più in
  /// fretta, invece di far attendere l'utente a vuoto.
  void _accelerate() {
    final c = _controller;
    if (c == null || _accelerated) return;
    _accelerated = true;

    final remaining = FypLoaderSpec.mainMs - c.value * FypLoaderSpec.totalMs;
    if (remaining <= 0) return;

    final wall = (remaining / FypLoaderSpec.speedUpFactor).round();
    logLoader(
      'accelero i ${remaining.round()} ms restanti di scena in $wall ms',
    );
    _runMainPhase(duration: Duration(milliseconds: wall));
  }

  void _evaluateExit() {
    if (_exitNotified || !widget.ready || !_assetsReady) return;

    if (_reduceMotion) {
      if (_minimumElapsed) _notifyExit();
      return;
    }

    final c = _controller;
    if (c == null) return;
    final t = c.value * FypLoaderSpec.totalMs;

    if (_readyAtMs == null) {
      _readyAtMs = t;
      // Se siamo pronti prima che il ribaltamento inizi, la scena può scorrere
      // più in fretta: il cambio di tempo cade mentre la pallina risale, non su
      // una rotazione a metà.
      if (t < FypLoaderSpec.accelerationDeadlineMs) _accelerate();
    }

    // La scena si conclude sempre: non ci sono uscite a metà ribaltamento.
    if (t >= FypLoaderSpec.exitSceneMs) _notifyExit();
  }

  void _notifyExit() {
    if (_exitNotified) return;
    _exitNotified = true;
    // Serve a tarare la soglia dell'uscita breve su dispositivi reali: dice
    // quanto ha impiegato davvero il bootstrap e quale punto è stato scelto.
    logLoader(
      _reduceMotion
          ? 'uscita in movimento ridotto'
          : 'uscita a ${(_controller!.value * FypLoaderSpec.totalMs).round()} ms '
                '(pronto a ${_readyAtMs?.round()} ms)',
    );
    _controller?.stop();
    widget.onExitPointReached();
  }

  // ------------------------------------------------------------------
  // Composizione
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Caricamento di FantaYouPong',
      liveRegion: true,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            radius: 0.9,
            colors: [AppColors.loaderBgCenter, AppColors.loaderBgEdge],
          ),
        ),
        child: Center(child: _buildContent()),
      ),
    );
  }

  Widget _buildContent() {
    final scene = FypLoaderSpec.sceneSize(widget.paddleCanvas);

    if (_reduceMotion) {
      return AnimatedOpacity(
        opacity: _fallbackVisible ? 1 : 0,
        duration: const Duration(milliseconds: 120),
        child: SizedBox(
          width: scene,
          height: scene,
          child: _assetsReady
              ? Image(
                  key: FypLoaderAnimation.fallbackKey,
                  image: _provider(
                    FypLoaderSpec.fallback,
                    scene,
                    MediaQuery.devicePixelRatioOf(context),
                  ),
                  width: scene,
                  height: scene,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                )
              : null,
        ),
      );
    }

    if (!_assetsReady || _controller == null) {
      return SizedBox(width: scene, height: scene);
    }

    return RepaintBoundary(
      child: SizedBox(
        width: scene,
        height: scene,
        child: AnimatedBuilder(
          animation: _controller!,
          builder: (context, _) =>
              _buildScene(_controller!.value * FypLoaderSpec.totalMs),
        ),
      ),
    );
  }

  Widget _buildScene(double t) {
    final canvas = widget.paddleCanvas;
    final centerDy = FypLoaderSpec.paddleCenterDy(canvas);

    return Opacity(
      opacity: FypLoaderSpec.globalOpacity(t),
      child: Stack(
        alignment: Alignment.center,
        children: [
          _buildPaddle(t, canvas, centerDy),
          _buildBall(t, canvas, centerDy),
          _buildImpactLines(t, canvas, centerDy),
          _buildLogo(t, canvas, centerDy),
        ],
      ),
    );
  }

  Widget _buildPaddle(double t, double canvas, double centerDy) {
    final theta = FypLoaderSpec.flipAngle(t);
    final front = FypLoaderSpec.frontOpacity(theta);
    final edge = FypLoaderSpec.edgeOpacity(theta);
    final back = FypLoaderSpec.backOpacity(theta);

    return Transform.translate(
      offset: Offset(0, centerDy + FypLoaderSpec.paddleDy(t) * _scale),
      child: Transform.rotate(
        angle: FypLoaderSpec.paddleTilt(t) * math.pi / 180,
        child: Transform(
          transform: FypPaddleFlip.matrix(theta),
          alignment: Alignment.center,
          child: SizedBox(
            width: canvas,
            height: canvas,
            child: Stack(
              children: [
                // Gli strati spenti sono rimossi, non solo trasparenti: evita
                // di comporre tre livelli per tutta la durata.
                if (front > 0) Opacity(opacity: front, child: _front),
                if (edge > 0) Opacity(opacity: edge, child: _edge),
                if (back > 0) Opacity(opacity: back, child: _back),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBall(double t, double canvas, double centerDy) {
    final dx = (FypLoaderSpec.ballX(t) - 0.5) * canvas;
    final dy =
        centerDy +
        (FypLoaderSpec.ballY(t) - 0.5) * canvas +
        FypLoaderSpec.idleBallDy(t) * _scale;

    return Transform.translate(
      offset: Offset(dx, dy),
      child: Transform.scale(
        scaleX: FypLoaderSpec.ballScaleX(t),
        scaleY: FypLoaderSpec.ballScaleY(t),
        child: _ball,
      ),
    );
  }

  Widget _buildImpactLines(double t, double canvas, double centerDy) {
    final opacity = FypLoaderSpec.impactOpacity(t);
    if (opacity <= 0) return const SizedBox.shrink();

    // L'ancora dell'immagine (0,5, 0,83) deve cadere sul punto di contatto.
    final dx = (FypLoaderSpec.contactPoint.dx - 0.5) * canvas;
    final dy =
        centerDy +
        (FypLoaderSpec.contactPoint.dy - 0.5) * canvas +
        (0.5 - FypLoaderSpec.impactAnchor.dy) * _impactHeight;

    return Transform.translate(
      offset: Offset(dx, dy),
      child: Opacity(opacity: opacity, child: _impact),
    );
  }

  Widget _buildLogo(double t, double canvas, double centerDy) {
    final opacity = FypLoaderSpec.logoOpacity(t);
    if (opacity <= 0) return const SizedBox.shrink();

    final dy =
        centerDy +
        FypLoaderSpec.logoBelowPaddle * canvas +
        FypLoaderSpec.logoDy(t) * _scale;

    return Transform.translate(
      offset: Offset(0, dy),
      // Nessun glow, blur o filtro: il logo ufficiale resta nitido e nelle
      // proporzioni originali.
      child: Opacity(opacity: opacity, child: _logo),
    );
  }
}
