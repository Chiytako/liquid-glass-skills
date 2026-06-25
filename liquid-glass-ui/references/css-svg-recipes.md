# CSS + SVG recipes — Tier B (refraction) and Tier C (interactive)

Read this when you need real edge-lensing, a pointer-tracked specular, chromatic aberration, fluid morph, or the cross-browser fallback strategy. Everything here layers **on top of** the Tier A base in `SKILL.md` — keep that base as the always-on floor.

## Contents
1. The layer model
2. Refraction with `feDisplacementMap` (turbulence default)
3. Edge-lens refraction (advanced, sharper Apple-style edges)
4. The `@supports` fallback strategy (the honest version)
5. Pointer-tracked specular highlight (no SVG, cheap)
6. Chromatic aberration
7. Adaptive light/dark tint
8. Fluid morph transitions ("thicker when bigger")
9. Performance containment

---

## 1. The layer model

A glass element renders as a stack. From back to front:

```
背景コンテンツ (photo / gradient / app content)   ← must exist; glass refracts THIS
└─ backdrop-filter: [displacement] blur saturate   ← the "material" (samples the backdrop)
   └─ translucent fill (rgba)                       ← body tint
      └─ inset box-shadows                           ← specular rim, glass edge, inner glow
         └─ ::before specular overlay (screen blend) ← moving glint  (Tier C)
            └─ content layer (isolation: isolate)    ← text/icons, kept legible
```

`backdrop-filter` only samples what is **behind** the element in the DOM/paint order. If the element has no painted content behind it, there is nothing to refract.

---

## 2. Refraction with `feDisplacementMap` (turbulence default)

This is the reliable default for Tier B. A turbulence noise field drives a gentle displacement of the backdrop, giving an organic "wet glass" warp. Put the filter once in the DOM:

```html
<!-- place once, anywhere in <body>; it renders nothing itself -->
<svg width="0" height="0" style="position:absolute" aria-hidden="true">
  <defs>
    <filter id="lg-refract" x="-20%" y="-20%" width="140%" height="140%"
            color-interpolation-filters="linearRGB">
      <feTurbulence type="fractalNoise" baseFrequency="0.006 0.006"
                    numOctaves="2" seed="11" result="noise" />
      <feGaussianBlur in="noise" stdDeviation="2.2" result="smooth" />
      <feDisplacementMap in="SourceGraphic" in2="smooth" scale="22"
                         xChannelSelector="R" yChannelSelector="G" />
    </filter>
  </defs>
</svg>
```

Apply it to the backdrop, gated so non-Chromium browsers keep the plain blur:

```css
.lg--refract {
  /* base (kept by Safari/Firefox) is already set on .lg in the Tier A recipe */
}
@supports (backdrop-filter: url(#lg-refract)) {
  .lg--refract {
    -webkit-backdrop-filter: url(#lg-refract) blur(8px) saturate(180%);
    backdrop-filter: url(#lg-refract) blur(8px) saturate(180%);
  }
}
```

Tuning:
- `baseFrequency` low (≈0.004–0.01) → broad, smooth warp. High → busy, frosted, ugly.
- `scale` is displacement strength in px. 12–28 reads as glass; >40 looks melted.
- Keep some `blur()` after the displacement so seams from the warp stay soft.
- `seed` just changes the noise pattern; pick one you like and keep it stable.

This warps the **whole** surface slightly. For distortion concentrated at the edges (more Apple-like), use the edge-lens approach below.

---

## 3. Edge-lens refraction (advanced)

Real Liquid Glass bends light mostly at the **rounded edges** and leaves the center clear. A uniform gradient produces a prism shift, not a lens, so the displacement map must be **neutral (128) in the center and swing toward the extremes near the rim**, with opposite signs on opposite edges.

The robust way to get a size-accurate map is to **generate it per element** (a generic map does not scale across sizes). Build a displacement map on a canvas where each pixel encodes the local surface normal of a rounded-rect "bump," then feed it via `feImage`:

```js
// Generates a displacement map data-URI sized to w×h with corner radius r.
// R channel = X displacement, G channel = Y displacement (128 = neutral).
function makeLensMap(w, h, r, edge = 24) {
  const c = document.createElement("canvas");
  c.width = w; c.height = h;
  const ctx = c.getContext("2d");
  const img = ctx.createImageData(w, h);
  const sdRoundRect = (x, y) => {
    // signed distance to a rounded rectangle centered in the canvas
    const qx = Math.abs(x - w / 2) - (w / 2 - r);
    const qy = Math.abs(y - h / 2) - (h / 2 - r);
    const ax = Math.max(qx, 0), ay = Math.max(qy, 0);
    return Math.hypot(ax, ay) + Math.min(Math.max(qx, qy), 0) - r;
  };
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const d = sdRoundRect(x, y);                 // <0 inside, 0 at edge
      const t = Math.max(0, Math.min(1, (d + edge) / edge)); // ramp over `edge` px inward
      // gradient of the distance field ≈ outward normal; push backdrop inward at edges
      const gx = (sdRoundRect(x + 1, y) - sdRoundRect(x - 1, y)) / 2;
      const gy = (sdRoundRect(x, y + 1) - sdRoundRect(x, y - 1)) / 2;
      const k = t * 127;                            // strength rises toward the rim
      const i = (y * w + x) * 4;
      img.data[i]     = 128 - gx * k;               // R: X displacement
      img.data[i + 1] = 128 - gy * k;               // G: Y displacement
      img.data[i + 2] = 128;                        // B: unused
      img.data[i + 3] = 255;
    }
  }
  ctx.putImageData(img, 0, 0);
  return c.toDataURL();
}
```

Then point an `feImage`/`feDisplacementMap` filter at the generated URI:

```html
<filter id="lg-lens" color-interpolation-filters="linearRGB">
  <feImage href="" result="map" preserveAspectRatio="none" />
  <feDisplacementMap in="SourceGraphic" in2="map" scale="40"
                     xChannelSelector="R" yChannelSelector="G" />
</filter>
```

```js
const map = makeLensMap(el.offsetWidth, el.offsetHeight, 28);
document.querySelector("#lg-lens feImage").setAttribute("href", map);
// regenerate on resize (ResizeObserver); this rebuild is the costly part — debounce it.
```

Caveats: this is **Chromium-only**, costs a map rebuild on every resize (debounce with `ResizeObserver`), and is approximate. For pixel-accurate parity people use WebGL, but that flattens the DOM and breaks semantics/SEO — not worth it for normal UI. If you only need "looks like glass," prefer the turbulence default in §2 and lean on a strong specular rim. Reserve edge-lens for a hero element.

---

## 4. The `@supports` fallback strategy (honest version)

Only Chromium exposes SVG filters as `backdrop-filter`. Safari and Firefox support `backdrop-filter: blur()` but **not** `url()`, and if you set a `url()` filter they don't understand, you can lose the blur entirely. So:

1. **Always set the plain-blur base unconditionally** (Tier A). This is the Safari/Firefox result.
2. **Override with the SVG version inside `@supports (backdrop-filter: url(#id))`.** Chromium reports `true` and applies it; Safari/Firefox report `false` and keep the base.

```css
.lg {                              /* unconditional base — every browser */
  -webkit-backdrop-filter: blur(20px) saturate(180%);
  backdrop-filter: blur(20px) saturate(180%);
}
@supports (backdrop-filter: url(#lg-refract)) {
  .lg--refract {                   /* Chromium only */
    backdrop-filter: url(#lg-refract) blur(8px) saturate(180%);
  }
}
```

`@supports` detection of the url() form is not perfect across every engine, but this layered order is safe: the worst case is a browser falling back to clean Tier A glass, never to nothing. Do **not** put the only blur declaration inside the `@supports` block.

---

## 5. Pointer-tracked specular highlight (no SVG, cheap)

The "responds to motion" cue without any filter cost. A radial highlight on a `::before` overlay follows the pointer via CSS variables:

```css
.lg { position: relative; isolation: isolate; }
.lg::before {
  content: ""; position: absolute; inset: 0; border-radius: inherit;
  pointer-events: none; z-index: 0;
  background: radial-gradient(
    140px 140px at var(--mx, 50%) var(--my, 0%),
    rgba(255, 255, 255, .45), transparent 60%);
  mix-blend-mode: screen; opacity: .85;
  transition: opacity .25s ease;
}
.lg > * { position: relative; z-index: 1; }   /* content above the glint */

@media (prefers-reduced-motion: reduce) {
  .lg::before { background: none; }            /* freeze the moving glint */
}
```

```js
for (const el of document.querySelectorAll(".lg")) {
  el.addEventListener("pointermove", (e) => {
    const r = el.getBoundingClientRect();
    el.style.setProperty("--mx", `${((e.clientX - r.left) / r.width) * 100}%`);
    el.style.setProperty("--my", `${((e.clientY - r.top) / r.height) * 100}%`);
  });
  el.addEventListener("pointerleave", () => {
    el.style.setProperty("--mx", "50%");
    el.style.setProperty("--my", "0%");
  });
}
```

On mobile, drive `--mx/--my` from `deviceorientation` (with permission) for the device-tilt glint, or just leave the static top crown.

---

## 6. Chromatic aberration

Premium glass splits color slightly at the edges. Two cheap approaches:

- **Per-channel displacement** (Chromium, with §3): run the displacement twice with slightly different `scale` for an offset color channel, or add a thin `drop-shadow` in a complementary hue at the rim.
- **Layered rim tint** (all browsers): add faint cyan and magenta inset shadows on opposite edges:

```css
.lg {
  box-shadow:
    inset 1px 0 0 rgba(0, 255, 255, .10),   /* cyan fringe one side    */
    inset -1px 0 0 rgba(255, 0, 200, .10),  /* magenta fringe opposite */
    /* …plus the Tier A specular/rim/shadow box-shadows… */ ;
}
```

Keep it subtle (≈10% alpha). Heavy aberration looks like a broken display, not glass.

---

## 7. Adaptive light/dark tint

Liquid Glass takes its color from the backdrop and flips with appearance. Use `color-mix` so the fill leans on the current scheme, and adjust the rim:

```css
.lg {
  background: color-mix(in oklab, white 12%, transparent);   /* light-tinted glass */
}
@media (prefers-color-scheme: light) {
  .lg {
    background: color-mix(in oklab, black 6%, transparent);   /* darker tint on light UI */
    box-shadow:
      inset 0 1px .5px rgba(255, 255, 255, .9),
      inset 0 0 0 1px rgba(0, 0, 0, .06),
      0 12px 30px rgba(0, 0, 0, .18);
  }
}
```

On a thick/large surface, nudge the core toward a faint blue-green (`color-mix(in oklab, … , teal 4%)`) to mimic refraction depth.

---

## 8. Fluid morph transitions ("thicker when bigger")

When glass expands (a button opening into a menu, a card into a sheet), make it read as a thicker material: stronger shadow, more rim, slightly more blur. Animate cheap properties.

```css
.lg {
  transition:
    border-radius .35s cubic-bezier(.4, 0, .2, 1),
    box-shadow    .35s cubic-bezier(.4, 0, .2, 1),
    transform     .35s cubic-bezier(.4, 0, .2, 1);
}
.lg[data-expanded] {
  box-shadow:
    inset 0 1.5px 1px rgba(255, 255, 255, .8),
    inset 0 0 0 1px rgba(255, 255, 255, .18),
    0 28px 60px rgba(0, 0, 0, .45);          /* deeper shadow = thicker glass */
}
@media (prefers-reduced-motion: reduce) {
  .lg { transition: none; }
}
```

Prefer animating `transform`, `opacity`, `box-shadow`, `border-radius`. Avoid animating `backdrop-filter`'s blur radius or a displacement `scale` every frame — both force expensive re-rasterization. A FLIP technique (measure → set transform → play) keeps morphs at 60fps.

---

## 9. Performance containment

`backdrop-filter` and SVG filters reserve GPU and compositing resources per element.

- **Limit count.** A handful of glass surfaces, not dozens. Glass is the chrome layer only.
- **Contain.** `contain: layout paint;` on each glass node so its filtering doesn't invalidate the rest of the page; `isolation: isolate;` to create a clean stacking/blend context for the specular overlay.
- **Promote sparingly.** `will-change: transform;` only on glass that actually animates; leaving it on idle elements wastes memory.
- **Cap the expensive knobs.** Blur ≈16–24px, displacement `scale` ≈12–28. Larger values cost more and look worse.
- **Watch INP/scroll.** Heavy backdrop blur during scroll causes jank. If a sticky glass bar stutters, reduce its blur or drop Tier B refraction on scroll.
- **Test the fallback.** Open it in Safari and Firefox; confirm Tier A still looks intentional, not broken.
