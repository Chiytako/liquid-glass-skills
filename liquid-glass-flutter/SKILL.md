---
name: liquid-glass-flutter
description: >-
  Build Liquid Glass UI in Flutter — Apple's iOS 26 translucent material: a heavy
  backdrop blur with a saturation boost, a tinted overlay, a Fresnel specular rim,
  real edge refraction (Impeller fragment shaders), and jelly-like morph. Covers the
  recommended packages (liquid_glass_renderer, liquid_glass_widgets) and a
  zero-dependency hand-rolled path (BackdropFilter + ImageFilter.blur / .compose +
  custom .frag), the Impeller-only refraction constraint with a graceful fallback,
  the squircle (RoundedSuperellipse) shape, accessibility (Reduce Transparency /
  Reduce Motion), GPU performance budgeting, and the Cupertino iOS 26 migration path.
  Use this WHENEVER the user wants liquid glass / glassmorphism / frosted or
  translucent glass in Flutter or Dart — glassy cards, buttons, nav bars, sheets,
  BottomNavigationBar, an iOS 26 / Cupertino look, or "make my Flutter UI glassy" —
  even if they don't say "Liquid Glass". Also use when restyling an existing Flutter
  UI to look like glass.
---

# Liquid Glass UI — Flutter

Build Apple's **Liquid Glass** material in Flutter: translucent surfaces that **refract and reflect** their background, carry **specular highlights**, and establish **hierarchy through depth**. Unlike the web (where real refraction is Chromium-only), Flutter can do true edge-lensing on **every platform that runs Impeller**, via fragment-shader backdrop filters — and there are mature packages that do it for you.

## The one distinction that matters

Liquid Glass is **not** flat glassmorphism. A bare `BackdropFilter(ImageFilter.blur())` over a translucent `Container` is the *floor*, not the goal. If you ship blur-only glass it reads as "2015 glassmorphism." Liquid Glass adds three things:

- **Refraction (lensing).** The background **bends** near the rounded edges, the way light bends through real glass. Blur *scatters* light; lensing *warps and concentrates* it. In Flutter this comes from an Impeller fragment shader sampling the backdrop (or a package that ships one).
- **Specular highlights.** A bright Fresnel rim and a top-light crown that read as a polished, wet surface; ideally they react to touch or tilt.
- **Depth.** Glass floats as a distinct layer above content and casts a soft shadow. Larger/thicker glass casts deeper shadows and refracts more.

So the rule: never stop at blur. Always add a **saturation boost** on the blurred backdrop (so the glass *picks up color*), a **specular rim**, and a **cast shadow** so it floats.

## The pillars (keep at least four)

- **Translucency + adaptive tint** — a mostly-transparent fill; tint adapts to light/dark and to backdrop brightness (dark backdrops → richer/more opaque glass; light → subtler).
- **Saturation pickup** — the blurred backdrop is saturation-boosted (Rec. 709 matrix), which is what makes glass feel like it *absorbs* the color behind it.
- **Refraction at the edges** — distortion concentrated at the rounded border, not a uniform full-surface shift.
- **Specular / Fresnel rim** — a bright edge stroke, brighter where light grazes.
- **Depth + shadow** — a soft cast shadow separates glass from content.
- **Fluid morph** — jelly/teardrop motion on interaction; spring physics, not linear tweens.

## When to use it — and when not

Glass is **chrome, not content.** It needs content behind it to refract.

- **USE on:** nav bars / `BottomNavigationBar`, app bars, sheets (`showModalBottomSheet`), cards over a rich background, FABs, buttons, control overlays.
- **Glass needs a backdrop.** Put it in a `Stack` **above** background content (image/gradient/scrolling list). Over a flat solid color the effect is invisible — add a backdrop or tell the user it needs one.
- **DON'T:** blanket the screen in glass; nest more than **two** glass surfaces in one tree (GPU budget); use it as a long-form reading surface; animate the blur sigma every frame (drops frames).

## Choose your path

| Path | What you get | Use when |
|------|--------------|----------|
| **Packages (recommended)** | Production-ready widgets with real shader refraction, Fresnel lighting, chromatic aberration, jelly physics, and built-in fallbacks. No GLSL to maintain. | Almost always. Start here. |
| **Hand-rolled (zero-dep)** | Full control, no dependencies. Tier A is trivial and bulletproof; Tier B refraction means authoring and wiring your own `.frag` (fiddly, Impeller-only). | You need zero deps, a custom look, or you're shipping a design system. |

- For the package APIs (`liquid_glass_renderer`, `liquid_glass_widgets`, native iOS glass), read **`references/packages.md`**.
- For the hand-rolled widgets and shader wiring, read **`references/hand-rolled.md`**.

Either way, the **fidelity tiers** are the same:

| Tier | Mechanism | Support | Use when |
|------|-----------|---------|----------|
| **A — Enhanced glass** | `BackdropFilter` + `ImageFilter.compose(blur, saturation)` + tinted gradient + Fresnel rim + cast shadow | **All platforms** (Skia + Impeller) | Always. The floor. `FakeGlass` is the package equivalent. |
| **B — Refraction** | `BackdropFilter(filter: ImageFilter.shader(frag))` warps the backdrop at the edges | **Impeller only** — throws on Skia/web; feature-detect and fall back to A | You want true Apple edge-lensing. |
| **C — Interactive** | touch-tracked highlight, device-tilt glint, spring/jelly morph | All (highlight) / Impeller (shader) | Focal controls, hero moments. |

Build **Tier A as the always-on base**, then layer B (guarded) and C. Never make Tier B the only path — Skia/web users would get nothing.

## Minimal working example (Tier A — every platform)

A pure-Flutter glass card. Note the **`ImageFilter.compose`** that blurs *and* saturation-boosts the backdrop, the tint+crown gradient, the Fresnel rim border, and the cast shadow placed **outside** the clip so it shows.

```dart
import 'dart:ui';
import 'package:flutter/material.dart';

class LiquidGlassCard extends StatelessWidget {
  const LiquidGlassCard({super.key, required this.child, this.radius = 28, this.blur = 20});
  final Widget child;
  final double radius;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      // cast shadow lives OUTSIDE the clip so the glass floats above content
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(.30), blurRadius: 40, offset: const Offset(0, 16))],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          // blur AND boost saturation so the glass "picks up" the color behind it
          filter: ImageFilter.compose(
            outer: ColorFilter.matrix(_saturation(1.8)),
            inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: shape,
              // translucent tint + top-light specular crown in one gradient
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white.withOpacity(.18), Colors.white.withOpacity(.06)],
              ),
              border: Border.all(color: Colors.white.withOpacity(.18), width: 1), // Fresnel rim
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

// Rec. 709 saturation matrix; s>1 boosts, s=1 is identity, s=0 grayscale.
List<double> _saturation(double s) {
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

```dart
// MUST sit above content in a Stack — glass refracts what is behind it.
Stack(
  children: [
    const ColorfulBackground(),                 // image / gradient / scrolling list
    Center(
      child: LiquidGlassCard(
        child: const Padding(
          padding: EdgeInsets.all(24),
          child: Text('Liquid Glass', style: TextStyle(color: Colors.white, fontSize: 20)),
        ),
      ),
    ),
  ],
)
```

> `ImageFilter.compose` works because `ColorFilter` is usable as an `ImageFilter` in `dart:ui`. For authentic Apple corners, swap `BorderRadius.circular` + `ClipRRect` for the squircle (`RoundedSuperellipseBorder` / a `ClipPath`) — see `references/hand-rolled.md`.

## Accessibility — non-negotiable

- **Reduce Motion** → `MediaQuery.of(context).disableAnimations` is `true`. Freeze jelly/morph/specular animation; use instant state changes.
- **Reduce Transparency** → render an **opaque solid** surface instead of the `BackdropFilter` (drop the blur entirely). Stable Flutter doesn't expose a reduce-transparency `MediaQuery` flag, so detect it via a package (`liquid_glass_widgets` bypasses the shader automatically) or expose your own setting and branch on it.
- **Contrast** → text must pass against the **worst-case** (busiest/brightest) backdrop, never the average. Darken/lighten the tint until it passes; glass is decorative, legibility is not.
- Keep specular motion amplitude small. Give interactive glass a visible focus indicator.

## Performance — budget the GPU

Backdrop blur is cheap on Impeller but not free: a full-screen Liquid Glass sheet costs roughly **1–1.2 ms** of GPU time on an iPhone 15 Pro at 60 Hz (≈2.4 ms at 120 Hz). Two stacked layers double it; three or more burns the frame budget.

- **Clip tightly.** Always wrap `BackdropFilter` in `ClipRRect`/`ClipRect` — unclipped, it filters the **whole screen**.
- **Cap the knobs.** Blur sigma ≈12–24; don't animate sigma per frame.
- **Never nest >2** glass surfaces in one tree. For a list of glass cards, use the cheapest tier (blur-only / `FakeGlass`, no shader).
- **Scroll-heavy screens:** snapshot the backdrop with `RepaintBoundary`, or drop Tier B refraction while scrolling.
- **Off-screen:** disable the effect with `TickerMode` / `Visibility` when a glass page is off-screen in a `PageView`.
- **Device check:** gate Tier B on `ImageFilter.isShaderFilterSupported` and fall back to Tier A.

## Cupertino / iOS 26 migration

Flutter's `package:flutter/cupertino` has **not** adopted iOS 26 Liquid Glass yet (tracking issue flutter/flutter#170310; a standalone native package is expected around late 2026). Until then you build it yourself. Future-proof by **wrapping your glass widgets behind a thin interface** (e.g. an `AppGlass` abstraction) so you can swap to the native implementation one file at a time when it ships. For iOS-only apps that need pixel-perfect native glass now, a plugin that wraps the real UIKit iOS 26 controls is an option (see `references/packages.md`).

## Common mistakes

- **Blur only** — no saturation boost, no rim, no shadow → generic glassmorphism. Add all three.
- **Glass over a flat color** → nothing to refract; looks like fogged plastic. Put content/gradient behind it in a `Stack`.
- **Shadow inside the `ClipRRect`** → the cast shadow gets clipped away and the glass looks flat. Put the shadow on an outer `DecoratedBox`.
- **Tier B as the only path** → Skia/web users get an error or nothing. Always keep the Tier A fallback.
- **Cranked values** → sigma 40+ = frosted bathroom window. Keep it subtle.
- **Animating the blur sigma** → frame drops. Animate transform/opacity/color instead.

## Reference files

- **`references/packages.md`** — the recommended path: `liquid_glass_renderer` (`LiquidGlassLayer`, `LiquidGlass`, `FakeGlass`, `Glassify`, `LiquidGlassSettings`) and `liquid_glass_widgets` (`GlassScaffold`, `GlassCard`, `GlassQuality`, Liquid Morph Engine), when to use which, plus the native-iOS-glass option.
- **`references/hand-rolled.md`** — zero-dependency widgets: a refined Tier A glass with squircle shape and Fresnel rim, a touch-tracked specular (Tier C), spring/jelly morph, and the full Tier B shader path (`pubspec.yaml` shader declaration, `FragmentProgram` loading, `ImageFilter.shader` as a `BackdropFilter`, feature-detection and fallback).
- **`assets/liquid_glass.dart`** — a drop-in pure-Flutter `LiquidGlass` widget (Tier A) with shape, tint, saturation pickup, Fresnel rim, cast shadow, and a `reduceTransparency` fallback. Copy it straight into a project.
