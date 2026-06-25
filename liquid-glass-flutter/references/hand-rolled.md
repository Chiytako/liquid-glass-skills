# Hand-rolled — zero-dependency Flutter

For zero dependencies, a custom look, or a design system. Tier A is trivial and bulletproof. Tier C (interaction) is plain Flutter. Tier B (real refraction) means authoring and wiring your own fragment shader — that part is Impeller-only and version-sensitive, so read §4 carefully and prefer a package (`references/packages.md`) if you don't need full control.

## Contents
1. Tier A — refined glass (squircle + Fresnel rim + saturation)
2. Tier C — touch-tracked specular highlight
3. Tier C — spring / jelly morph
4. Tier B — real refraction with a fragment shader (advanced, Impeller-only)
5. Performance containment

---

## 1. Tier A — refined glass

Builds on the minimal card in `SKILL.md` with the **Apple squircle** shape and a brighter top-edge Fresnel rim. The squircle (continuous corners) is half of why Apple glass looks "right."

```dart
import 'dart:ui';
import 'package:flutter/material.dart';

class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.radius = 28,
    this.blur = 20,
    this.saturation = 1.8,
    this.tint = const Color(0x1AFFFFFF),    // ~10% white
    this.reduceTransparency = false,        // wire this from your a11y detection
  });

  final Widget child;
  final double radius, blur, saturation;
  final Color tint;
  final bool reduceTransparency;

  @override
  Widget build(BuildContext context) {
    // Apple squircle. RoundedSuperellipseBorder ships in recent Flutter;
    // ShapeDecoration + a matching clip keeps corners continuous.
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
    );

    if (reduceTransparency) {
      // opaque fallback — no blur, keep contrast
      return DecoratedBox(
        decoration: ShapeDecoration(shape: shape, color: const Color(0xFF1A1D2E)),
        child: child,
      );
    }

    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        shadows: [BoxShadow(color: Colors.black.withOpacity(.30), blurRadius: 40, offset: const Offset(0, 16))],
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: BackdropFilter(
          filter: ImageFilter.compose(
            outer: ColorFilter.matrix(saturationMatrix(saturation)),
            inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          ),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: shape.copyWith(
                side: BorderSide(color: Colors.white.withOpacity(.20), width: 1), // Fresnel rim
              ),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white.withOpacity(.22), tint, Colors.white.withOpacity(.04)],
                stops: const [0, .35, 1],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Rec. 709 saturation matrix. s>1 boosts, s=1 identity, s=0 grayscale.
List<double> saturationMatrix(double s) {
  const r = 0.2126, g = 0.7152, b = 0.0722;
  final ir = (1 - s) * r, ig = (1 - s) * g, ib = (1 - s) * b;
  return [
    ir + s, ig,     ib,     0, 0,
    ir,     ig + s, ib,     0, 0,
    ir,     ig,     ib + s, 0, 0,
    0,      0,      0,      1, 0,
  ];
}
```

If your Flutter version lacks `RoundedSuperellipseBorder`, fall back to `RoundedRectangleBorder` + `ClipRRect` — slightly less Apple-correct corners, identical everywhere else.

---

## 2. Tier C — touch-tracked specular highlight

A radial highlight that follows the pointer, painted as a foreground overlay. This is the "responds to motion" cue with no shader cost. Respect Reduce Motion.

```dart
class GlassSpecular extends StatefulWidget {
  const GlassSpecular({super.key, required this.child, this.radius = 28});
  final Widget child;
  final double radius;
  @override
  State<GlassSpecular> createState() => _GlassSpecularState();
}

class _GlassSpecularState extends State<GlassSpecular> {
  Offset? _local; // null = pointer away → highlight parks at top-center

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return MouseRegion(
      onHover: reduceMotion ? null : (e) => setState(() => _local = e.localPosition),
      onExit: (_) => setState(() => _local = null),
      child: Listener(
        onPointerMove: reduceMotion ? null : (e) => setState(() => _local = e.localPosition),
        onPointerUp: (_) => setState(() => _local = null),
        child: CustomPaint(
          foregroundPainter: reduceMotion ? null : _SpecularPainter(_local, widget.radius),
          child: widget.child,
        ),
      ),
    );
  }
}

class _SpecularPainter extends CustomPainter {
  _SpecularPainter(this.local, this.radius);
  final Offset? local;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = local ?? Offset(size.width / 2, 0);
    final rect = Offset.zero & size;
    final paint = Paint()
      ..blendMode = BlendMode.screen
      ..shader = RadialGradient(
        colors: [Colors.white.withOpacity(.45), Colors.transparent],
        stops: const [0, .6],
      ).createShader(Rect.fromCircle(center: center, radius: 140));
    canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(_SpecularPainter old) => old.local != local;
}
```

Wrap a `LiquidGlass` in `GlassSpecular`. On mobile, drive `_local` from accelerometer/`deviceorientation` instead of pointer for the device-tilt glint.

---

## 3. Tier C — spring / jelly morph

Liquid Glass morphs with spring physics (jelly), not linear curves. Use a `SpringSimulation` or, simply, `AnimatedScale`/`AnimatedContainer` with an overshoot curve. As glass grows it should read as thicker: deepen the shadow and rim on expand.

```dart
class JellyTap extends StatefulWidget {
  const JellyTap({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  State<JellyTap> createState() => _JellyTapState();
}

class _JellyTapState extends State<JellyTap> {
  double _scale = 1;
  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = .94),
      onTapUp: (_) { setState(() => _scale = 1); widget.onTap?.call(); },
      onTapCancel: () => setState(() => _scale = 1),
      child: AnimatedScale(
        scale: reduceMotion ? 1 : _scale,
        duration: const Duration(milliseconds: 280),
        curve: Curves.elasticOut, // jelly overshoot
        child: widget.child,
      ),
    );
  }
}
```

For true teardrop/menu morphs (a button stretching into a sheet), drive a `BorderRadius`/size tween from a spring `AnimationController` and deepen the shadow at the expanded end. The `liquid_glass_widgets` Liquid Morph Engine packages this if you'd rather not hand-tune springs.

---

## 4. Tier B — real refraction with a fragment shader (advanced)

True edge-lensing means a fragment shader that samples the backdrop and displaces its UVs near the edges. In Flutter this runs as a **backdrop** filter only on **Impeller** — `ImageFilter.shader` used with `BackdropFilter` **throws on Skia/web**. Always feature-detect and fall back to Tier A.

**Step 1 — declare the shader** in `pubspec.yaml`:

```yaml
flutter:
  shaders:
    - shaders/glass_refraction.frag
```

**Step 2 — author `shaders/glass_refraction.frag`** (GLSL). Skeleton:

```glsl
#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;        // set from Dart (widget size in px)
uniform float uStrength;   // displacement amount
uniform sampler2D uTex;    // the backdrop to refract (bound by Flutter)

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;          // 0..1
  vec2 p  = uv * 2.0 - 1.0;                          // -1..1 from center
  // push samples inward near the edges → lensing, neutral in the middle
  vec2 disp = p * pow(length(p), 3.0) * (uStrength / uSize);
  fragColor = texture(uTex, uv - disp);
}
```

**Step 3 — load and wire it**:

```dart
import 'dart:ui' as ui;

final program = await ui.FragmentProgram.fromAsset('shaders/glass_refraction.frag');
final shader = program.fragmentShader()
  ..setFloat(0, size.width)    // uSize.x
  ..setFloat(1, size.height)   // uSize.y
  ..setFloat(2, 40.0);         // uStrength
// (the backdrop is bound to uTex by Flutter — see the binding note below)
```

Then apply it as a `BackdropFilter`, gated and clipped (the full block is in "Feature-detection + fallback" below).

**Important — verify the input-image binding for your Flutter version.** How `ImageFilter.shader` supplies the backdrop to the shader's `sampler2D` (which sampler index, whether you set size manually) is **version-specific**. Before shipping, confirm against the official guide and a current example:
- docs.flutter.dev/ui/design/graphics/fragment-shaders (the `ImageFilter.shader` + `BackdropFilter` section)
- the `flutter_shaders` package (`AnimatedSampler` / `ShaderBuilder`) for the capture-a-child-into-a-sampler pattern when you can't use a pure backdrop filter

**Feature-detection + fallback** (the shape that always works):

```dart
Widget buildGlass(BuildContext context, {required Widget child}) {
  final canRefract = ui.ImageFilter.isShaderFilterSupported; // false on Skia/web/old devices
  if (!canRefract) return LiquidGlass(child: child);          // Tier A fallback
  return ClipRRect(
    borderRadius: BorderRadius.circular(28),
    child: BackdropFilter(
      filter: ui.ImageFilter.shader(_refractionShader), // Impeller path
      child: child,
    ),
  );
}
```

Keep displacement subtle (sampling far from the source smears the backdrop). For chromatic aberration, sample R/G/B at slightly different `uStrength` and recombine. Honestly: if you only need "looks like glass," Tier A + the touch specular gets ~80% of the look with none of this fragility — reserve Tier B for one hero surface, or use a package.

---

## 5. Performance containment

- **`ClipRect`/`ClipRRect` always** around `BackdropFilter` — unclipped it filters the entire screen.
- **One backdrop per surface.** Don't stack a blur `BackdropFilter` and a shader `BackdropFilter` for the same element if you can compose them; each backdrop capture is a GPU cost.
- **≤2 glass surfaces** in a tree. Lists → blur-only tier, no shader.
- **`RepaintBoundary`** to snapshot a static backdrop on scroll-heavy screens; **`TickerMode`** to disable off-screen glass in a `PageView`.
- **Never animate `sigma`** or the shader's heavy uniforms every frame — animate transform/opacity/color instead.
- Measure with the Impeller performance overlay; full-screen glass is ~1–2.4 ms/frame depending on refresh rate, so treat each surface as a real cost.
