# FantaYouPong native loader — Flutter implementation

## What ships at runtime

Use only the files in `runtime/` inside the Flutter asset bundle. Files in `reference/` are visual checks and must not be loaded by the app. The loader is designed for a single `AnimationController` with a **1,400 ms** duration and native transforms; no WebView, frame sequence, sprite sheet, Rive, Lottie, or video is required.

## Geometry

- Paddle canvas: **512×512 px** for front, edge and back.
- Normalized pivot: **(0.500, 0.500)**.
- Normalized ball contact point on the paddle: **(0.41921, 0.43039)**.
- Main paddle axis: **22.5°** clockwise in screen coordinates.
- Recommended paddle canvas size in the UI: **220 px** (usable range: 180–240 px).
- Recommended ball canvas size: **48 px**; visible sphere diameter is approximately 31 px at that setting.
- The ball center at impact is **(0.41921, 0.36639)** in paddle-canvas coordinates, so its lower visible edge meets the contact point.

Front and back use the same alpha mask, canvas, position and pivot. Do not independently crop, resize or align the three paddle images.

## Timeline

| Phase | Time | Recommended curve |
|---|---:|---|
| Entry | 0–150 ms | `Curves.easeOutCubic` |
| Ball fall | 150–450 ms | `Curves.easeInCubic` |
| Impact | 450–540 ms | short `easeInOutCubic` / `easeOutQuad` segments |
| Bounce | 540–850 ms | `Cubic(0.12, 0.72, 0.25, 1.0)` |
| Paddle flip | 560–1,080 ms | `Curves.easeInOutCubic` |
| Logo reveal | 900–1,300 ms | `Curves.easeOutCubic` |
| Final hold | 1,300–1,400 ms and afterwards | stable frame |

The exact key values are in `runtime/fyp_loader_timeline.json`.

## Front → edge → back

Let `theta` be the interpolated flip angle from 0° to 180°. Compress the paddle along the axis perpendicular to its main axis:

```dart
final scalePerpendicular = max(cos(thetaRadians).abs(), 0.035);
```

Conceptually:

1. rotate the local coordinate system by **22.5°** so the paddle main axis is horizontal;
2. scale the perpendicular axis by `scalePerpendicular`;
3. rotate the coordinate system back;
4. apply a small perspective entry such as `matrix.setEntry(3, 2, 0.0015)`;
5. apply the transform around the normalized pivot `(0.5, 0.5)`.

Layer policy:

- 0°–82°: front red only;
- 82°–90°: front fades out while the edge fades in;
- 90°: edge only;
- 90°–98°: edge fades out while the back fades in;
- 98°–180°: back black only.

**Never draw the front and back at the same time.** The only cross-fades are front↔edge and edge↔back. This avoids a double-face or flicker artifact.

A practical Flutter structure is one fixed-size `Stack` containing three identically positioned `Image.asset` widgets. Give all three the same `Transform` alignment and canvas size, then gate opacity by `theta`.

## Ball and impact

- Fall: move the ball center from y=0.105 to y=0.36639 in paddle-canvas coordinates.
- Peak squash near 495 ms: `scaleX = 1.12`, `scaleY = 0.82`.
- Paddle reaction near 495 ms: translate down **4 px** and tilt by **4°**; return smoothly by about 560–575 ms.
- Impact lines: reveal at about 455 ms, peak around 472 ms, fully hidden by 535 ms. Keep total visibility under 100 ms.
- Bounce: return ball scale to 1.0 and move toward the upper area with the restrained cubic curve listed above.

No shadow is embedded in the paddle or ball assets. Draw any shadow in Flutter with a blurred `Container`, `BoxShadow`, or custom painter beneath the paddle.

## Logo

Start the official logo at 900 ms with opacity 0 and a downward offset of 8 px. Reach opacity 1 and offset 0 by 1,300 ms. The file is a losslessly optimized, pixel-identical copy of the supplied official PNG; do not recolor, distort, crop or rebuild it.

## 60 FPS behavior

`AnimationController` is time-based, so Flutter interpolates transforms on every display tick. Do not index animation values by a hard-coded frame number. Use `Interval`s or evaluate the keyframes in `fyp_loader_timeline.json` against `controller.value * 1400`.

After 1,400 ms, keep the final state stable: black back visible, ball high, logo fully visible. The navigation layer decides when to leave the loader.

## Reduce motion

When reduced motion is enabled (`MediaQuery.disableAnimations`, platform accessibility settings, or the app's own preference), skip the controller and show `runtime/fyp_loader_fallback.png`. The fallback is intentionally opaque because it includes the official blue background.

## Asset roles

- `runtime/fyp_paddle_front_red.png`: animated red face.
- `runtime/fyp_paddle_edge.png`: brief 90° transition helper.
- `runtime/fyp_paddle_back_black.png`: animated black back.
- `runtime/fyp_ball.png`: independently translated/scaled ball.
- `runtime/fyp_impact_lines.png`: optional sub-100 ms effect.
- `runtime/fyp_logo.png`: official logo.
- `runtime/fyp_loader_fallback.png`: static reduce-motion fallback.
- `reference/*`: visual reference only; exclude from Flutter runtime assets.

## Known limits

The three-image method is deliberately lightweight. It is convincing for a small 180–240 px loader, but it is not a physically complete 3D model: the handle thickness at oblique angles is simulated by perpendicular compression plus the dedicated edge image. At unusually large display sizes, a true vector/3D source would provide more realistic foreshortening.
