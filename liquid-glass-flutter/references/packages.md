# Packages — the recommended path

Hand-authoring a correct backdrop-refraction shader in Flutter is fiddly and version-sensitive. For almost every app, reach for a maintained package instead. Two cover the field; pick by how much you want pre-built.

| Package | Shape | Use when |
|---------|-------|----------|
| `liquid_glass_renderer` | A low-level **renderer** — you compose your own widgets around real refraction. | You want the glass *material* but your own layout/components. |
| `liquid_glass_widgets` | A full **iOS 26 UI kit** — cards, scaffolds, nav, inputs, jelly morph, adaptive quality. | You want ready-made components and a themeable system. |
| native-iOS-glass plugin | Wraps the real **UIKit iOS 26** controls (Button, TabBar, Slider, Switch…). | iOS-only app that needs pixel-perfect native glass *today*. |

Always check current versions and APIs on pub.dev before relying on exact names — these packages move quickly.

---

## 1. `liquid_glass_renderer`

The raw renderer. The effect distorts the pixels **behind** the glass, so the glass widget must sit on top of other content — use a `Stack`. Glass widgets live inside a `LiquidGlassLayer`, which manages the GPU backdrop capture.

```dart
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

Stack(
  children: [
    MyBackgroundContent(),                       // 1. content to refract
    LiquidGlassLayer(                            // 2. a refraction layer
      child: LiquidGlass(                         // 3. a glass surface
        shape: LiquidRoundedSuperellipse(borderRadius: 30), // Apple squircle
        settings: const LiquidGlassSettings(
          blur: 12,
          glassColor: Color(0x33FFFFFF),         // tint (ARGB; low alpha)
          thickness: 12,                          // drives refraction depth
          refractiveIndex: 1.5,                   // ~window glass; water ≈1.33
        ),
        child: const SizedBox.square(dimension: 120),
      ),
    ),
  ],
)
```

### Fast fallback — `FakeGlass`

When performance is critical or you don't need real refraction, `FakeGlass` gives a glass-like look using backdrop filters instead of shaders (no `thickness` / `refractiveIndex`). Use it for list cards and background panels.

```dart
FakeGlass(
  shape: LiquidRoundedSuperellipse(borderRadius: 20),
  settings: const LiquidGlassSettings(blur: 10, glassColor: Color(0x33FFFFFF)),
  child: const SizedBox(height: 100, width: 100, child: Center(child: Text('Fast'))),
)

// Or force an entire layer to fake glass:
LiquidGlassLayer(
  fake: true,
  settings: const LiquidGlassSettings(blur: 10, glassColor: Color(0x33FFFFFF)),
  child: /* glass widgets here automatically use FakeGlass */,
)
```

### Glassify (experimental) — glass on arbitrary shapes / text

```dart
import 'package:liquid_glass_renderer/experimental.dart';

Glassify(
  settings: const LiquidGlassSettings(thickness: 5, glassColor: Color(0x33FFFFFF)),
  child: const Text('Liquid', style: TextStyle(fontSize: 120, fontWeight: FontWeight.bold)),
)
```

Notes: Glassify has **no blur** (removed for mobile GPU performance); keep `thickness` **below ~20** or the algorithm breaks down; tune `lightIntensity` / `ambientStrength` per shape. Works only on Impeller-capable platforms.

---

## 2. `liquid_glass_widgets`

A batteries-included iOS 26 kit. The mental model: a **quality** knob trades fidelity for GPU cost, `GlassScaffold` is the recommended screen root, and a theme variant applies a quality globally.

```dart
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

GlassScaffold(                       // recommended root for any glass screen
  body: Center(
    child: GlassCard(
      quality: GlassQuality.premium, // focal element: full shader refraction
      child: const Padding(
        padding: EdgeInsets.all(20),
        child: Text('Premium glass'),
      ),
    ),
  ),
)
```

### Quality tiers (GPU budgeting)

- `GlassQuality.minimal` — **zero custom-shader cost**: `BackdropFilter` blur + a Rec. 709 saturation matrix + a specular rim stroke. Visually a high-quality frosted panel. Use for **list cards and background panels** — a screen of 15 `minimal` cards fires no shader invocations on scroll.
- `GlassQuality.standard` / `premium` — add the shader pass: refraction, edge lighting, glass tint, chromatic aberration. Reserve for the **focal** element.
- Apply globally with `GlassThemeData` / `GlassThemeVariant.minimal`, then bump the focal widget up.

### Built-in goodness

- **Liquid Morph Engine** — a decoupled spring-physics system for iOS 26 teardrop/jelly transitions (`GlassMorphController`, `LiquidMorphState`, `MorphPhase`, `MorphSpeed`). `GlassMenu` is its first consumer.
- **Adaptive strength** — dark backgrounds get richer/more opaque glass (≈1.2× strength, brighter Fresnel rim); light backgrounds get subtler (≈0.8×). On Impeller it samples backdrop luminance directly.
- **Accessibility is zero-cost** — when Reduce Transparency is active the shader pass is bypassed entirely; only the plain `BackdropFilter` blur runs, with no shader overhead.
- `GlassAdaptiveScope` / `adaptiveQuality: true` is marked `@experimental` (its device-timing thresholds aren't validated across all Android hardware yet) — opt in deliberately.

---

## 3. Render-path facts worth knowing

Both packages converge on the same architecture, which is also how you'd build it by hand:

- **Blur pass** — `BackdropFilter(ImageFilter.blur)`, clipped to the exact widget shape; each layer manages its own isolated backdrop capture group.
- **Shader pass** — `BackdropFilter(ImageFilter.shader)` for refraction + edge lighting + tint + chromatic aberration. **Impeller only.** On Skia/web a lightweight shader runs as a single pass without backdrop capture, or the pass is skipped.
- The squircle shape (`RoundedSuperellipse` / `LiquidRoundedSuperellipse`) is what gives the corners their Apple-correct continuity — prefer it over a plain rounded rectangle.

---

## 4. Choosing

- Prototyping or a custom design language → **`liquid_glass_renderer`** (material only) + your widgets, with `FakeGlass` for the cheap tier.
- You want a cohesive set of glass components and theming fast → **`liquid_glass_widgets`**, with `minimal` quality on lists and `premium` on the focal element.
- iOS-only, must match native exactly, now → the **native-iOS-glass plugin**, accepting the iOS-only constraint.
- Need zero dependencies or total control → go hand-rolled (`references/hand-rolled.md`), accepting that Tier B refraction means maintaining your own shader.
