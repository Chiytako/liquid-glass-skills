# React + Tailwind patterns

Read this when the target is React / Next / Tailwind. The visual logic is identical to the CSS recipes — this file packages it into reusable components. The two ideas that make it ergonomic in React:

1. **Render the SVG filters once** at the app root (a filter is global; never duplicate it per component).
2. **Parametrize with CSS variables**, not prop-driven inline style soup. Components set `--lg-*` vars; the styling reads them.

---

## 1. Mount the shared filters once

```tsx
// GlassFilters.tsx — render once near the root, e.g. in layout.tsx / App.tsx
export function GlassFilters() {
  return (
    <svg width="0" height="0" style={{ position: "absolute" }} aria-hidden="true">
      <defs>
        <filter
          id="lg-refract"
          x="-20%" y="-20%" width="140%" height="140%"
          colorInterpolationFilters="linearRGB"
        >
          <feTurbulence type="fractalNoise" baseFrequency="0.006 0.006"
                        numOctaves={2} seed={11} result="noise" />
          <feGaussianBlur in="noise" stdDeviation="2.2" result="smooth" />
          <feDisplacementMap in="SourceGraphic" in2="smooth" scale={22}
                             xChannelSelector="R" yChannelSelector="G" />
        </filter>
      </defs>
    </svg>
  );
}
```

```tsx
// app root
<GlassFilters />
{/* …app… */}
```

---

## 2. The base `<LiquidGlass>` component

`forwardRef`, merges `className`, and exposes the same Tier A material as the vanilla recipe plus an optional Chromium refraction. Uses plain CSS (via a co-located stylesheet or CSS module) for the parts Tailwind can't express cleanly (`@supports`, multi-layer `backdrop-filter`, blended `::before`).

```tsx
// LiquidGlass.tsx
import { forwardRef, type HTMLAttributes } from "react";
import "./liquid-glass.css"; // the asset stylesheet from assets/liquid-glass.css

type Props = HTMLAttributes<HTMLDivElement> & {
  refract?: boolean;     // opt into Tier B (Chromium only; degrades to blur)
  as?: keyof JSX.IntrinsicElements;
};

export const LiquidGlass = forwardRef<HTMLDivElement, Props>(
  ({ refract = true, as: Tag = "div", className = "", children, ...rest }, ref) => (
    // @ts-expect-error dynamic tag
    <Tag
      ref={ref}
      className={`lg ${refract ? "lg--refract" : ""} ${className}`}
      {...rest}
    >
      {children}
    </Tag>
  )
);
LiquidGlass.displayName = "LiquidGlass";
```

Tailwind handles layout/spacing; the `.lg` class handles the material:

```tsx
<LiquidGlass className="rounded-[28px] p-7 max-w-sm">
  <h2 className="text-lg font-semibold">Liquid Glass</h2>
  <p className="text-white/70">Translucent chrome over content.</p>
</LiquidGlass>
```

> Why not pure Tailwind utilities? `backdrop-blur-xl` gets you Tier A blur, but the multi-layer specular `box-shadow`, the `@supports`-gated SVG refraction, and the screen-blended specular overlay don't express well as utilities. Keep the material in CSS and use Tailwind for everything around it. If you want utility ergonomics, expose a couple of arbitrary-value helpers (below) rather than recreating the whole stack inline.

---

## 3. Pointer-tracked specular hook

Drives the `--mx/--my` variables read by the `.lg::before` overlay. Respects reduced motion.

```tsx
// useSpecular.ts
import { useEffect, useRef } from "react";

export function useSpecular<T extends HTMLElement>() {
  const ref = useRef<T>(null);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const move = (e: PointerEvent) => {
      const r = el.getBoundingClientRect();
      el.style.setProperty("--mx", `${((e.clientX - r.left) / r.width) * 100}%`);
      el.style.setProperty("--my", `${((e.clientY - r.top) / r.height) * 100}%`);
    };
    const reset = () => {
      el.style.setProperty("--mx", "50%");
      el.style.setProperty("--my", "0%");
    };
    el.addEventListener("pointermove", move);
    el.addEventListener("pointerleave", reset);
    return () => {
      el.removeEventListener("pointermove", move);
      el.removeEventListener("pointerleave", reset);
    };
  }, []);
  return ref;
}
```

```tsx
function GlassCard() {
  const ref = useSpecular<HTMLDivElement>();
  return (
    <LiquidGlass ref={ref} className="rounded-[28px] p-7">
      …
    </LiquidGlass>
  );
}
```

---

## 4. Variants

### Button

```tsx
export function LiquidButton({ children, ...rest }: HTMLAttributes<HTMLButtonElement>) {
  const ref = useSpecular<HTMLButtonElement>();
  return (
    <LiquidGlass
      as="button"
      ref={ref as never}
      className="lg--button rounded-full px-6 py-3 font-medium text-white
                 active:scale-[0.97] transition-transform"
      {...rest}
    >
      {children}
    </LiquidGlass>
  );
}
```

### Nav / tab bar (the canonical floating-chrome use)

```tsx
export function LiquidNav() {
  return (
    <nav className="fixed bottom-6 left-1/2 -translate-x-1/2 z-50">
      <LiquidGlass className="rounded-full px-3 py-2 flex gap-1">
        {["Home", "Search", "Library", "Profile"].map((t) => (
          <button
            key={t}
            className="rounded-full px-4 py-2 text-sm text-white/80
                       hover:text-white hover:bg-white/10 transition-colors
                       focus-visible:outline focus-visible:outline-2
                       focus-visible:outline-white/70"
          >
            {t}
          </button>
        ))}
      </LiquidGlass>
    </nav>
  );
}
```

A floating bottom tab bar over scrolling content is the textbook Liquid Glass moment — the content scrolling underneath is exactly what the glass refracts.

---

## 5. Optional Tailwind helpers

If the team wants utility access to the material, add thin arbitrary-value or plugin utilities instead of inlining the whole stack:

```js
// tailwind.config.js — small, composable additions
export default {
  theme: {
    extend: {
      backdropSaturate: { 180: "1.8" },
      boxShadow: {
        "glass-rim":
          "inset 0 1px .5px rgb(255 255 255 / .7), inset 0 0 0 1px rgb(255 255 255 / .15), 0 16px 40px rgb(0 0 0 / .35)",
      },
    },
  },
};
```

```tsx
// then, for a quick Tier A surface without the component:
<div className="rounded-[28px] bg-white/10 backdrop-blur-xl backdrop-saturate-180
                shadow-glass-rim border border-white/12">
```

This gives Tier A only. For refraction (Tier B) and the moving specular (Tier C), use the `.lg` class / component, since `@supports` and blended overlays can't live in a utility.

---

## 6. Accessibility & SSR notes

- The two media queries from `SKILL.md` belong in `liquid-glass.css` so they apply to every `.lg` automatically — don't reimplement them per component.
- Guard browser APIs (`matchMedia`, `getBoundingClientRect`) inside `useEffect` so SSR/Next doesn't crash. The hook above already does.
- Keep text in a normal-flow child (the `.lg > *` rule lifts it above the specular overlay); never put readable text directly inside a refracted backdrop without the isolated content layer.
- Give every interactive glass element a `focus-visible` ring (see the nav example) — the material alone does not indicate focus.
