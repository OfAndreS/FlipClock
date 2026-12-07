import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/models/flipclock_models.dart';
import '../../core/theme/glass_palette.dart';

/// Deep liquid glass canvas with organic radial ambient orbs and specular dome
/// sheen. Automatically freezes its animation controller when [isIdle] is true
/// (e.g. window blurred while gaming) or in [PerformanceMode.ultra] so GPU/CPU
/// usage drops to ~0%.
class LiquidGlassShell extends StatefulWidget {
  const LiquidGlassShell({
    super.key,
    required this.palette,
    required this.performanceMode,
    required this.isIdle,
    required this.child,
  });

  final GlassPalette palette;
  final PerformanceMode performanceMode;
  final bool isIdle;
  final Widget child;

  @override
  State<LiquidGlassShell> createState() => _LiquidGlassShellState();
}

class _LiquidGlassShellState extends State<LiquidGlassShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbController;

  bool get _shouldAnimateOrbs =>
      !widget.isIdle && widget.performanceMode != PerformanceMode.ultra;

  @override
  void initState() {
    super.initState();
    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    if (_shouldAnimateOrbs) {
      _orbController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant LiquidGlassShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_shouldAnimateOrbs) {
      if (!_orbController.isAnimating) {
        _orbController.repeat(reverse: true);
      }
    } else {
      if (_orbController.isAnimating) {
        _orbController.stop();
      }
    }
  }

  @override
  void dispose() {
    _orbController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final showAmbientOrbs = widget.performanceMode != PerformanceMode.ultra;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.64, -0.76),
          radius: 1.35,
          colors: [palette.bgCenter, palette.bgMid, palette.bgEdge],
          stops: const [0.0, 0.55, 1.0],
        ),
        border: Border.all(
          color: const Color.fromRGBO(255, 255, 255, 0.14),
          width: 1,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Cached ambient background layer (zero redraws when idle or ultra)
          if (showAmbientOrbs)
            IgnorePointer(
              child: RepaintBoundary(
                child: ClipRect(
                  child: AnimatedBuilder(
                    animation: _orbController,
                    builder: (context, _) {
                      final t = Curves.easeInOut.transform(
                        _orbController.value,
                      );
                      final t2 = Curves.easeInOut.transform(
                        (_orbController.value + 0.33) % 1.0,
                      );
                      final t3 = Curves.easeInOut.transform(
                        (_orbController.value + 0.62) % 1.0,
                      );

                      return CustomPaint(
                        painter: _AmbientOrbsPainter(
                          palette: palette,
                          t1: t,
                          t2: t2,
                          t3: t3,
                          intensity:
                              widget.performanceMode == PerformanceMode.full
                              ? 1.0
                              : 0.85,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

          // Specular liquid dome reflection + subtle inner rim highlight
          const IgnorePointer(
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(-0.85, -1.0),
                    end: Alignment(0.85, 1.0),
                    colors: [
                      Color.fromRGBO(255, 255, 255, 0.14),
                      Color.fromRGBO(255, 255, 255, 0.035),
                      Colors.transparent,
                      Color.fromRGBO(255, 255, 255, 0.025),
                      Color.fromRGBO(255, 255, 255, 0.075),
                    ],
                    stops: [0.0, 0.24, 0.48, 0.86, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // Foreground content
          widget.child,
        ],
      ),
    );
  }
}

class _AmbientOrbsPainter extends CustomPainter {
  const _AmbientOrbsPainter({
    required this.palette,
    required this.t1,
    required this.t2,
    required this.t3,
    required this.intensity,
  });

  final GlassPalette palette;
  final double t1;
  final double t2;
  final double t3;
  final double intensity;

  void _paintSoftOrb(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
  }) {
    final effectiveColor = color.withValues(alpha: color.a * intensity);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          effectiveColor,
          effectiveColor.withValues(alpha: effectiveColor.a * 0.48),
          effectiveColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.max(size.width, size.height);

    // Orb 1: top-left
    _paintSoftOrb(
      canvas,
      center: Offset(
        size.width * 0.14 + 24 * t1,
        size.height * 0.06 - 16 * t1,
      ),
      radius: math.max(185, scale * 0.34) * (1.0 + 0.10 * t1),
      color: palette.orb1,
    );

    // Orb 2: bottom-right
    _paintSoftOrb(
      canvas,
      center: Offset(
        size.width * 0.88 - 22 * t2,
        size.height * 0.94 + 14 * t2,
      ),
      radius: math.max(175, scale * 0.32) * (1.0 + 0.10 * t2),
      color: palette.orb2,
    );

    // Orb 3: subtle center-right caustic
    _paintSoftOrb(
      canvas,
      center: Offset(
        size.width * 0.54 + 18 * t3,
        size.height * 0.56 - 14 * t3,
      ),
      radius: math.max(145, scale * 0.26) * (1.0 + 0.08 * t3),
      color: palette.orb3,
    );
  }

  @override
  bool shouldRepaint(covariant _AmbientOrbsPainter oldDelegate) =>
      oldDelegate.palette.tint != palette.tint ||
      oldDelegate.t1 != t1 ||
      oldDelegate.t2 != t2 ||
      oldDelegate.t3 != t3 ||
      oldDelegate.intensity != intensity;
}
