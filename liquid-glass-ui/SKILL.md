---
name: liquid-glass-ui
description: >-
  Build UI with Apple's Liquid Glass material — translucent surfaces that refract
  and reflect their background, carry specular highlights, and establish hierarchy
  through depth rather than color or size. Targets the web: vanilla HTML/CSS and
  React/Tailwind, with progressive enhancement so it degrades gracefully outside
  Chromium. Use this WHENEVER the user wants a liquid glass / Liquid Glass look,
  glassmorphism, frosted or translucent glass UI, glassy cards / buttons / navbars /
  modals / toolbars, an iOS 26 / macOS Tahoe / visionOS-style interface, or any
  "Apple glass" aesthetic — even if they only say "make it glassy", "frosted", or
  "like the new iOS". Also use when restyling an existing UI to look like glass.
  Covers when to apply glass and when not to, the layered CSS/SVG recipe (backdrop
  blur, feDisplacementMap refraction, specular highlights), Safari/Firefox fallbacks,
  accessibility (reduced transparency / motion / contrast), and performance.
---

# Liquid Glass UI

Build interfaces with Apple's **Liquid Glass** material: translucent surfaces that **refract and reflect** their background, carry **specular highlights**, and establish **hierarchy through depth** rather than color or size. This skill targets the web (vanilla HTML/CSS and React/Tailwind) and uses progressive enhancement, so the result still looks good outside Chromium.

## The one distinction that matters

Liquid Glass is **not** flat glassmorphism. Most "glass" on the web is just `backdrop-filter: blur()` over a translucent fill. That is the *floor*, not the goal. If you ship blur-only glass, it reads as "2015 glassmorphism," not Liquid Glass. Liquid Glass adds three things on top:

- **Refraction (lensing).** The background **bends** near the element's curved edges, the way light bends through real glass. Blur *scatters* light; lensing *warps and concentrates* it. This edge distortion is the single most recognizable cue.
- **Specular highlights.** Bright glints along the rim that **track light and motion**, reading as a polished, wet surface.
- **Depth.** Glass floats as a distinct *functional layer* above content and casts a soft shadow. Larger/thicker glass casts deeper shadows and refracts more.

So the rule: never stop at blur. Always add at least a **specular rim** and an **edge tint/distortion**, plus a **cast shadow** so the glass clearly floats above content.

## Core properties (the pillars)

Keep all six in mind; a convincing surface usually shows at least four.

- **Translucency + adaptive tint** — the fill is mostly transparent and lets the backdrop through; its tint adapts to light/dark. Thick glass picks up a faint blue-green tint at its core from refraction depth.
- **Refraction at the edges** — background content warps near the rounded border, not uniformly across the surface (uniform shift looks like a prism, not a lens).
- **Specular highlights** — a bright crown on the lit edge and a softer one opposite; ideally they move with the pointer or device.
- **Depth + shadow** — a soft cast shadow separates glass from content; inner highlights imply thickness.
- **Fluid motion / morph** — glass expands, shrinks, and reshapes on interaction; as it grows it reads as a thicker material (deeper shadow, more refraction).
- **Content-first** — glass is for the control/navigation layer, never the content itself.

## When to use it — and when not

Glass is **chrome, not content.** Apply it to the floating control layer and let real content lead.

- **USE on:** nav bars, tab bars, toolbars, sidebars, modals/sheets, control panels, HUD overlays, buttons/CTAs, and cards that sit over a rich background.
- **DON'T:** blanket the whole screen in glass; stack glass directly on glass; use it as a long-form reading surface; or apply it over a flat solid color (there is nothing to refract, so it just looks muddy and gray).
- **Glass needs something behind it.** Over a plain background the effect is pointless. Ensure there is a photo, gradient, mesh, or content layer underneath for it to refract and pick up color from. If the user's page is a flat color, add a backdrop (a soft mesh/gradient) or tell them the glass needs one.

## Build procedure

### 1. Choose a fidelity tier

Build **Tier A as the always-on base**, then layer B and C as progressive enhancement. This guarantees a good result everywhere and a great one in Chromium.

| Tier | What it adds | Browser support | Use when |
|------|--------------|-----------------|----------|
| **A — Enhanced glass** | translucent fill + `backdrop-filter: blur() saturate()` + **specular rim** (box-shadow) + edge tint + cast shadow | All modern browsers | Always. This is the floor. |
| **B — Refraction** | SVG `feDisplacementMap` warps the backdrop at the edges (`backdrop-filter: url(#filter)`) | **Chromium only** (Chrome/Edge/Brave/Electron) | You want the true Apple edge-lensing. |
| **C — Interactive** | pointer-/scroll-tracked specular highlight, fluid morph transitions, optional chromatic aberration | All (specular) / Chromium (refraction) | Hero moments, primary controls, demos. |

For implementation details of Tiers B and C, read `references/css-svg-recipes.md`.

### 2. Establish a backdrop

Confirm there is visible content or a colorful surface behind the glass. If not, add one (e.g. a multi-stop radial-gradient mesh on a dark base). Vivid, slightly busy backdrops make glass look best; flat ones make it disappear.

### 3. Compose the glass layer

Stack the layers in this order on the glass element:

1. **Fill** — a low-opacity background (`rgba(255,255,255,.08–.14)` on dark; a darker tint on light backdrops).
2. **Frost** — `backdrop-filter: blur(16–24px) saturate(160–200%)`. Saturate so refracted color stays vivid. (Include the `-webkit-` prefix.)
3. **Rim + specular** — inset `box-shadow`s: a bright top crown, a thin 1px glass rim, a subtle inner glow.
4. **Refraction** (Tier B) — add the SVG displacement filter to `backdrop-filter`, gated behind `@supports`.
5. **Tint/depth** — a faint edge tint and a soft outer cast shadow so it floats.

### 4. Guarantee legibility

Refraction and translucency distort whatever is behind the text. Never rely on the backdrop for contrast.

- Put text on its **own isolated layer** (`isolation: isolate`) above the glass material.
- Ensure body and label text meets contrast against the **worst-case** (busiest/brightest) backdrop, not the average one. When in doubt, darken/lighten the fill until text passes.
- Give interactive glass a `:focus-visible` ring that is readable on glass.

### 5. Contain performance

`backdrop-filter` and SVG filters are GPU-heavy. Keep them cheap:

- Restrict glass to a **few floating elements** (toolbars, modals, nav, CTAs), not the whole layout.
- Add `contain: layout paint;` and `isolation: isolate;` to filtered nodes; promote with `will-change: transform` only on elements that actually animate.
- Cap blur radius (≈24px) and keep displacement `scale` modest. Avoid animating filter parameters that force the displacement map to rebuild every frame (animate `transform`/opacity instead).

## Minimal working example (Tier A — works everywhere)

A self-contained card. Note the vivid backdrop, the translucent fill, the **specular rim via inset box-shadows**, the cast shadow, and the reduced-transparency fallback.

```html
<!doctype html>
<meta charset="utf-8" />
<style>
  body {
    margin: 0; min-height: 100dvh; display: grid; place-items: center;
    /* glass needs something to refract — give it a vivid backdrop */
    background:
      radial-gradient(120% 120% at 0% 0%,   #ff7a59 0%, transparent 45%),
      radial-gradient(120% 120% at 100% 0%, #6a5cff 0%, transparent 50%),
      radial-gradient(120% 120% at 50% 100%, #00d4ff 0%, transparent 55%),
      #0b0d17;
    font: 16px/1.5 system-ui, sans-serif; color: #fff;
  }
  .lg {
    width: min(340px, 86vw); padding: 28px 26px; border-radius: 28px;
    /* 1. translucent fill — subtle, let the backdrop through */
    background: rgba(255, 255, 255, .10);
    /* 2. frost: blur + saturate to keep refracted color vivid */
    -webkit-backdrop-filter: blur(20px) saturate(180%);
    backdrop-filter: blur(20px) saturate(180%);
    border: 1px solid rgba(255, 255, 255, .12);
    /* 3. specular rim + ambient depth — this is what sells "glass" */
    box-shadow:
      inset 0 1px .5px rgba(255, 255, 255, .70),   /* top light crown    */
      inset 0 0 0 1px rgba(255, 255, 255, .15),    /* thin glass rim      */
      inset 0 -8px 24px rgba(255, 255, 255, .06),  /* inner glow          */
      0 16px 40px rgba(0, 0, 0, .35);              /* cast shadow → float */
  }
  .lg h2 { margin: 0 0 6px; font-weight: 600; }
  .lg p  { margin: 0; color: rgba(255, 255, 255, .75); }
  /* accessibility: drop translucency when the user asks for it */
  @media (prefers-reduced-transparency: reduce) {
    .lg { background: #1a1d2e; -webkit-backdrop-filter: none; backdrop-filter: none; }
  }
</style>
<div class="lg">
  <h2>Liquid Glass</h2>
  <p>Translucent chrome floating above content.</p>
</div>
```

## Accessibility — non-negotiable

Apple's own guidance makes these mandatory, and they prevent real harm (illegible text, motion sickness).

- **`prefers-reduced-transparency: reduce`** → replace the glass material with an **opaque solid fill** (and remove the blur). Keep the same contrast.
- **`prefers-reduced-motion: reduce`** → **freeze** specular/parallax/morph animation. Keep specular motion amplitude small in general (≈6px max).
- **Contrast** → text must pass against the worst-case backdrop. Glass is decorative; legibility is not negotiable.
- Provide a visible **focus ring** on interactive glass that survives on top of the material.

## Common mistakes

- **Blur only** — no specular, no edge work → generic glassmorphism. Add the rim highlight and a cast shadow at minimum.
- **Glass over flat color** → nothing to refract; looks like fogged plastic. Put content/gradient behind it.
- **Too much glass** → glass everywhere flattens hierarchy and tanks performance. Reserve it for the chrome layer.
- **Uniform full-surface distortion** → looks like a prism. Refraction belongs at the **edges**.
- **Cranked-up values** → `blur: 60px` + huge displacement `scale` = frosted bathroom window. Keep blur ≈16–24px and displacement subtle.
- **Ignoring accessibility toggles** → unreadable text and nauseating motion for some users. Always wire up the two media queries above.

## Reference files

- **`references/css-svg-recipes.md`** — read when implementing **Tier B/C**: the full layered CSS, `feDisplacementMap` refraction (turbulence-based default + edge-lens technique), pointer-tracked specular, chromatic aberration, the `@supports` fallback strategy, adaptive light/dark tint, fluid-morph transitions, and performance containment.
- **`references/react-tailwind.md`** — read when the target is **React / Next / Tailwind**: a `<LiquidGlass>` container plus button/card/nav variants, a single shared SVG-filter component, CSS-variable parametrization, and a pointer-tracked specular hook with minimal JS.
- **`assets/liquid-glass.css`** — a drop-in stylesheet with the core `.lg` / `.lg--refract` / `.lg--button` classes and the matching SVG filter markup. Copy it into a project, or inline it into a single-file HTML app.

For the surrounding layout, typography, spacing, and color **around** the glass, also consult the **frontend-design** skill if it is available — this skill governs the glass material specifically, not the whole page.
