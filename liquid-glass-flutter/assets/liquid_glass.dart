// liquid_glass.dart — drop-in Liquid Glass widget for Flutter (Tier A).
//
// Apple iOS 26-style glass: backdrop blur + Rec.709 saturation boost (so the
// glass "picks up" color from behind it) + translucent tint + Fresnel rim +
// cast shadow. Works on every platform (Skia + Impeller) — no custom shader.
//
// Glass needs content BEHIND it to refract. Put it in a Stack, above your
// background:
//
//   Stack(children: [
//     MyColorfulBackground(),
//     Center(child: LiquidGlass(
//       padding: const EdgeInsets.all(24),
//       child: const Text('Liquid Glass', style: TextStyle(color: Colors.white)),
//     )),
//   ]);
//
// For real edge refraction (Impeller only) and interactive specular, see the
// liquid-glass-flutter skill's references/hand-rolled.md, or use the
// liquid_glass_renderer / liquid_glass_widgets packages.

import 'dart:ui';
import 'package:flutter/material.dart';

class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.radius = 28,
    this.blur = 20,
    this.saturation = 1.8,
    this.tint = const Color(0x1AFFFFFF), // ~10% white; darker on light backdrops
    this.padding = EdgeInsets.zero,
    this.reduceTransparency = false,     // wire from your accessibility detection
  });

  final Widget child;
  final double radius;
  final double blur;
  final double saturation;
  final Color tint;
  final EdgeInsetsGeometry padding;

  /// When true, render an opaque solid surface (no blur) for users who have
  /// "Reduce Transparency" enabled. Stable Flutter doesn't surface this flag,
  /// so pass it in from a platform check or a package such as
  /// liquid_glass_widgets that detects it for you.
  final bool reduceTransparency;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);

    if (reduceTransparency) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: const Color(0xFF1A1D2E),
          borderRadius: shape,
        ),
        child: child,
      );
    }

    return DecoratedBox(
      // cast shadow OUTSIDE the clip, so the glass visibly floats above content
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.30),
            blurRadius: 40,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          // blur AND saturate the backdrop; ColorFilter is usable as an
          // ImageFilter in dart:ui, so compose() chains them in one pass.
          filter: ImageFilter.compose(
            outer: ColorFilter.matrix(_saturationMatrix(saturation)),
            inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          ),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: shape,
              border: Border.all(color: Colors.white.withOpacity(.20), width: 1), // Fresnel rim
              // tint + top-light specular crown in a single gradient
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withOpacity(.22),
                  tint,
                  Colors.white.withOpacity(.04),
                ],
                stops: const [0.0, 0.35, 1.0],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Rec. 709 saturation matrix for ColorFilter.matrix.
/// s > 1 boosts saturation, s == 1 is identity, s == 0 is grayscale.
List<double> _saturationMatrix(double s) {
  const lumR = 0.2126, lumG = 0.7152, lumB = 0.0722;
  final ir = (1 - s) * lumR, ig = (1 - s) * lumG, ib = (1 - s) * lumB;
  return <double>[
    ir + s, ig,     ib,     0, 0,
    ir,     ig + s, ib,     0, 0,
    ir,     ig,     ib + s, 0, 0,
    0,      0,      0,      1, 0,
  ];
}

// Upgrade note: for Apple-correct continuous corners, replace BorderRadius +
// ClipRRect with RoundedSuperellipseBorder (recent Flutter) via ShapeDecoration
// + ClipPath(ShapeBorderClipper(...)). ClipRRect is used here so this file
// compiles on every Flutter version.
