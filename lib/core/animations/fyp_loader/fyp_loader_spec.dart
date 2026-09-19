import 'package:flutter/animation.dart';

/// Costanti dell'animazione di caricamento, trasferite una volta per tutte dai
/// JSON del pacchetto (`docs/loader/fyp_loader_timeline.json` e
/// `fyp_loader_geometry.json`). I valori sono definitivi: tenerli come costanti
/// Dart tipizzate evita di spedire i JSON nel bundle e di riparsarli a ogni
/// avvio.
///
/// Ogni canale è esposto come funzione pura del tempo in millisecondi, così è
/// verificabile in unit test senza montare widget.
class FypLoaderSpec {
  FypLoaderSpec._();

  // --------------------------------------------------------------------
  // Durate
  // --------------------------------------------------------------------

  /// Durata dell'animazione principale (`total_duration_ms` del JSON).
  static const double mainMs = 1400;

  /// Durata del ciclo di attesa che segue l'animazione principale quando il
  /// bootstrap è ancora in corso. Non fa parte del pacchetto: è la nostra
  /// politica di caricamento prolungato.
  static const double idleMs = 1600;

  /// Durata totale dell'unico AnimationController: principale + attesa.
  static const double totalMs = mainMs + idleMs;

  static const Duration totalDuration = Duration(milliseconds: 3000);

  /// Frazione del controller in cui termina l'animazione principale.
  static const double mainEnd = mainMs / totalMs;

  // --------------------------------------------------------------------
  // Geometria (fyp_loader_geometry.json)
  // --------------------------------------------------------------------

  /// Lato del canvas racchetta in px logici. Intervallo utilizzabile 180–240.
  static const double paddleCanvas = 220;

  /// Rapporto fra canvas racchetta e lato della scena quadrata, ricavato
  /// misurando `fyp_loader_fallback.png` e verificato sulle posizioni della
  /// pallina nel WebP di riferimento (errore < 0,8%).
  static const double paddleToScene = 0.653;

  /// Posizione verticale del centro del canvas racchetta dentro la scena.
  static const double paddleCenterInScene = 0.5333;

  static const double ballCanvas = 48;
  static const double impactCanvas = 62;
  static const double logoSize = 92;

  /// Asse principale della racchetta, in gradi orari sullo schermo.
  static const double axisDegrees = 22.5;

  /// Voce prospettica della Matrix4. Con 0 la trasformazione degenera
  /// esattamente nel modello ortografico documentato nel README del pacchetto
  /// (`scale perpendicolare = |cos theta|`).
  static const double perspective = 0.0015;

  /// A theta = 90° la scala perpendicolare vale 0 e la racchetta sparirebbe per
  /// un frame: il pacchetto impone questo minimo.
  static const double minPerpendicularScale = 0.035;

  /// Punto di contatto pallina/racchetta, normalizzato sul canvas racchetta.
  static const Offset contactPoint = Offset(0.41921, 0.43039);

  /// Ancora delle linee d'impatto dentro il proprio canvas.
  static const Offset impactAnchor = Offset(0.5, 0.83);

  /// Distanza del centro del logo sotto il centro del canvas racchetta,
  /// espressa in frazioni del canvas racchetta. Ricavata dal fallback.
  static const double logoBelowPaddle = 0.434;

  /// Lato della scena quadrata per un dato canvas racchetta.
  static double sceneSize(double canvas) => canvas / paddleToScene;

  /// Scostamento verticale del centro racchetta rispetto al centro scena.
  static double paddleCenterDy(double canvas) =>
      (paddleCenterInScene - 0.5) * sceneSize(canvas);

  // --------------------------------------------------------------------
  // Asset
  // --------------------------------------------------------------------

  static const String _dir = 'assets/animations/fyp_loader';

  static const String paddleFront = '$_dir/fyp_paddle_front_red.png';
  static const String paddleEdge = '$_dir/fyp_paddle_edge.png';
  static const String paddleBack = '$_dir/fyp_paddle_back_black.png';
  static const String ball = '$_dir/fyp_ball.png';
  static const String impactLines = '$_dir/fyp_impact_lines.png';
  static const String fallback = '$_dir/fyp_loader_fallback.png';

  /// Il logo ufficiale è già nel repository ed è risultato pixel-identico a
  /// `fyp_logo.png` del pacchetto: riusarlo evita 353 KiB di duplicato.
  static const String logo = 'assets/logo.png';

  /// Tutti gli asset dell'animazione, per il precaching.
  static const List<String> animatedAssets = [
    paddleFront,
    paddleEdge,
    paddleBack,
    ball,
    impactLines,
    logo,
  ];

  // --------------------------------------------------------------------
  // Punti di uscita
  // --------------------------------------------------------------------

  /// La scena si conclude sempre qui: retro nero fermo, pallina alta, logo
  /// pienamente visibile. Non esistono pose stabili intermedie, quindi non ci
  /// sono uscite anticipate: quando il bootstrap è rapido si accorcia il
  /// *tempo*, non la scena.
  static const double exitSceneMs = mainMs;

  /// Entro questo istante il ribaltamento non è ancora iniziato: accelerare qui
  /// non fa cadere il cambio di tempo su una rotazione in corso.
  ///
  /// Coincide con l'inizio del `paddle_flip` nel JSON.
  static const double accelerationDeadlineMs = 560;

  /// Quanto più in fretta scorre la scena restante quando il bootstrap si è
  /// già concluso. Misurato su un OnePlus Nord: il bootstrap chiude fra 340 e
  /// 492 ms, quindi la scena finisce attorno al secondo invece che a 1,4 s,
  /// mostrando comunque il logo.
  static const double speedUpFactor = 1.6;

  /// Durata minima del fallback statico in modalità movimento ridotto.
  static const Duration reduceMotionMinimum = Duration(milliseconds: 300);

  /// Dissolvenza dal loader all'app.
  static const Duration handoffFade = Duration(milliseconds: 200);

  /// Tempo minimo in cui la schermata d'avvio resta a schermo.
  ///
  /// Richiesta del titolare del 18/09/2026 (issue #117): su iPhone con rete
  /// veloce il bootstrap si chiude in poche centinaia di millisecondi, la
  /// copertura compariva e spariva, e il risultato si percepiva come uno
  /// sfarfallio invece che come un avvio.
  ///
  /// È un MINIMO, non un massimo: quando l'avvio dura di più, questo tempo è
  /// già trascorso e non si somma a nulla. Si conta dal momento in cui la
  /// schermata Flutter compare — lo splash NATIVO non è nostro, la sua durata
  /// la decide il sistema.
  ///
  /// Unica soglia dichiarata: chi la cambia la cambia qui.
  static const Duration durataMinimaSchermataAvvio = Duration(
    milliseconds: 2500,
  );

  /// Oltre questo limite il loader smette di attendere e mostra l'errore.
  static const Duration hardTimeout = Duration(seconds: 12);

  /// Tempo massimo concesso al precaching prima di far partire comunque
  /// l'animazione: una decodifica bloccata non deve congelare l'avvio.
  static const Duration precacheBudget = Duration(seconds: 1);

  // --------------------------------------------------------------------
  // Canali animati
  // --------------------------------------------------------------------

  /// Progresso di un segmento [startMs, endMs] con la curva indicata.
  static double segment(double t, double startMs, double endMs, Curve curve) {
    if (endMs <= startMs) return t >= endMs ? 1 : 0;
    final u = ((t - startMs) / (endMs - startMs)).clamp(0.0, 1.0);
    return curve.transform(u);
  }

  /// Dissolvenza d'ingresso dell'intera scena: 0,18 → 1,0 su 0–150 ms.
  static double globalOpacity(double t) =>
      0.18 + 0.82 * segment(t, 0, 150, Curves.easeOutCubic);

  /// Angolo di ribaltamento in gradi.
  ///
  /// I nove keyframe del JSON (0/30/60/80/90/100/120/150/180) sono campioni
  /// **lineari** nel tempo normalizzato del segmento 560–1080 ms: sono
  /// checkpoint di verifica, non la curva. La curva è `flip_curve`.
  static double flipAngle(double t) =>
      180 * segment(t, 560, 1080, Curves.easeInOutCubic);

  /// Rientro verticale della racchetta alla botta, in px.
  static double paddleDy(double t) {
    if (t <= 450) return 0;
    if (t <= 495) return 4 * segment(t, 450, 495, Curves.easeOutQuad);
    if (t <= 560) return 4 * (1 - segment(t, 495, 560, Curves.easeOutCubic));
    return 0;
  }

  /// Inclinazione della racchetta alla botta, in gradi.
  static double paddleTilt(double t) {
    if (t <= 450) return 0;
    if (t <= 495) return 4 * segment(t, 450, 495, Curves.easeOutQuad);
    if (t <= 575) return 4 * (1 - segment(t, 495, 575, Curves.easeOutCubic));
    return 0;
  }

  /// Curva di rimbalzo dichiarata dal pacchetto.
  static const Cubic bounce = Cubic(0.12, 0.72, 0.25, 1.0);

  /// Ascissa del centro pallina, normalizzata sul canvas racchetta.
  ///
  /// Il moto orizzontale resta lineare: nessuna forza agisce lungo x.
  static double ballX(double t) {
    if (t <= 540) return 0.41921;
    if (t <= 850) {
      return 0.41921 + (0.432 - 0.41921) * segment(t, 540, 850, Curves.linear);
    }
    return 0.432 + (0.438 - 0.432) * segment(t, 850, 1300, Curves.easeOutCubic);
  }

  /// Ordinata del centro pallina, normalizzata sul canvas racchetta.
  static double ballY(double t) {
    if (t <= 150) return 0.105;
    if (t <= 450) {
      return 0.105 +
          (0.36639 - 0.105) * segment(t, 150, 450, Curves.easeInCubic);
    }
    if (t <= 495) {
      return 0.36639 +
          (0.3755 - 0.36639) * segment(t, 450, 495, Curves.easeOutQuad);
    }
    if (t <= 540) {
      return 0.3755 +
          (0.36639 - 0.3755) * segment(t, 495, 540, Curves.easeInQuad);
    }
    if (t <= 850) {
      return 0.36639 + (0.085 - 0.36639) * segment(t, 540, 850, bounce);
    }
    return 0.085 + (0.072 - 0.085) * segment(t, 850, 1300, Curves.easeOutCubic);
  }

  /// Schiacciamento orizzontale della pallina.
  static double ballScaleX(double t) {
    if (t <= 450) return 1.0;
    if (t <= 495) return 1.0 + 0.12 * segment(t, 450, 495, Curves.easeOutQuad);
    if (t <= 560) {
      return 1.12 - 0.12 * segment(t, 495, 560, Curves.easeOutCubic);
    }
    return 1.0;
  }

  /// Schiacciamento verticale della pallina.
  static double ballScaleY(double t) {
    if (t <= 450) return 1.0;
    if (t <= 495) return 1.0 - 0.18 * segment(t, 450, 495, Curves.easeOutQuad);
    if (t <= 560) {
      return 0.82 + 0.18 * segment(t, 495, 560, Curves.easeOutCubic);
    }
    return 1.0;
  }

  /// Opacità delle linee d'impatto: visibili per 80 ms in totale.
  static double impactOpacity(double t) {
    if (t <= 455 || t >= 535) return 0;
    if (t <= 472) return segment(t, 455, 472, Curves.easeOutQuad);
    return 1 - segment(t, 472, 535, Curves.easeInQuad);
  }

  static double logoOpacity(double t) =>
      segment(t, 900, 1300, Curves.easeOutCubic);

  /// Scostamento verticale del logo in px: entra dal basso di 8 px.
  static double logoDy(double t) =>
      8 * (1 - segment(t, 900, 1300, Curves.easeOutCubic));

  /// Deriva verticale della pallina durante l'attesa prolungata, in px.
  ///
  /// Il controller viene fatto oscillare fra [mainMs] e [totalMs] con
  /// `reverse: true`; `easeInOut` ha derivata nulla agli estremi, quindi
  /// l'inversione non produce scatti.
  static double idleBallDy(double t) {
    if (t <= mainMs) return 0;
    return -3 * segment(t, mainMs, totalMs, Curves.easeInOut);
  }

  // --------------------------------------------------------------------
  // Visibilità dei tre strati della racchetta
  // --------------------------------------------------------------------
  //
  // Vincolo del pacchetto: fronte e retro non sono MAI visibili insieme; le
  // uniche sovrapposizioni sono fronte↔bordo e bordo↔retro, su finestre di 8°.

  static double frontOpacity(double theta) {
    if (theta <= 82) return 1;
    if (theta >= 90) return 0;
    return 1 - (theta - 82) / 8;
  }

  static double edgeOpacity(double theta) {
    if (theta <= 82 || theta >= 98) return 0;
    if (theta < 90) return (theta - 82) / 8;
    return 1 - (theta - 90) / 8;
  }

  static double backOpacity(double theta) {
    if (theta <= 90) return 0;
    if (theta >= 98) return 1;
    return (theta - 90) / 8;
  }
}
