import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/models/flipclock_models.dart';
import '../../core/theme/glass_palette.dart';
import '../widgets/flip_digit.dart';

/// Liquid Glass primary clock stage matching LiquidGlassTheme.tsx/css.
class LiquidGlassTheme extends StatefulWidget {
  const LiquidGlassTheme({
    super.key,
    required this.digits,
    required this.progress,
    required this.isRunning,
    required this.isIdle,
    required this.drawerOpen,
    required this.mode,
    required this.palette,
    required this.onToggleRun,
  });

  final FormattedDigits digits;
  final double progress;
  final bool isRunning;
  final bool isIdle;
  final bool drawerOpen;
  final TimerMode mode;
  final GlassPalette palette;
  final VoidCallback onToggleRun;

  @override
  State<LiquidGlassTheme> createState() => _LiquidGlassThemeState();
}

class _LiquidGlassThemeState extends State<LiquidGlassTheme>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  bool _pressed = false;
  late final AnimationController _colonController;

  bool get _shouldPulseColon => widget.isRunning && !widget.isIdle;

  @override
  void initState() {
    super.initState();
    _colonController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (_shouldPulseColon) {
      _colonController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant LiquidGlassTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_shouldPulseColon) {
      if (!_colonController.isAnimating) {
        _colonController.repeat(reverse: true);
      }
    } else {
      if (_colonController.isAnimating) {
        _colonController.stop();
        _colonController.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _colonController.dispose();
    super.dispose();
  }

  _DigitMetrics _computeMetrics(Size viewport, bool compact, bool drawerOpen) {
    final vw = viewport.width;
    final vh = viewport.height;

    if (drawerOpen) {
      if (compact) {
        final w = math.min(vw * 0.088, vh * 0.15).clamp(36.0, 74.0);
        final h = math.min(vw * 0.126, vh * 0.21).clamp(54.0, 102.0);
        final font = math.min(vw * 0.070, vh * 0.12).clamp(28.0, 60.0);
        return _DigitMetrics(
          width: w,
          height: h,
          fontSize: font,
          radius: 12,
          pairGap: (vw * 0.010).clamp(5.0, 8.0),
          groupGap: (vw * 0.013).clamp(6.0, 11.0),
        );
      }
      final w = math.min(vw * 0.115, vh * 0.17).clamp(44.0, 92.0);
      final h = math.min(vw * 0.162, vh * 0.24).clamp(64.0, 126.0);
      final font = math.min(vw * 0.092, vh * 0.14).clamp(34.0, 76.0);
      return _DigitMetrics(
        width: w,
        height: h,
        fontSize: font,
        radius: 14,
        pairGap: (vw * 0.011).clamp(5.0, 9.0),
        groupGap: (vw * 0.015).clamp(6.0, 12.0),
      );
    }

    if (compact) {
      final w = math.min(vw * 0.104, vh * 0.25).clamp(42.0, 100.0);
      final h = math.min(vw * 0.150, vh * 0.35).clamp(64.0, 140.0);
      final font = math.min(vw * 0.084, vh * 0.195).clamp(34.0, 82.0);
      return _DigitMetrics(
        width: w,
        height: h,
        fontSize: font,
        radius: 14,
        pairGap: (vw * 0.0085).clamp(4.0, 8.0),
        groupGap: (vw * 0.012).clamp(5.0, 11.0),
      );
    }

    final w = math.min(vw * 0.142, vh * 0.29).clamp(56.0, 132.0);
    final h = math.min(vw * 0.200, vh * 0.41).clamp(82.0, 180.0);
    final font = math.min(vw * 0.114, vh * 0.23).clamp(44.0, 108.0);
    return _DigitMetrics(
      width: w,
      height: h,
      fontSize: font,
      radius: 18,
      pairGap: (vw * 0.012).clamp(6.0, 10.0),
      groupGap: (vw * 0.018).clamp(8.0, 14.0),
    );
  }

  Widget _buildColon() {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _colonController,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_colonController.value);
          final opacity = _shouldPulseColon ? (0.92 - 0.54 * t) : 0.78;
          final scale = _shouldPulseColon ? (1.0 - 0.16 * t) : 1.0;

          Widget dot() {
            return Transform.scale(
              scale: scale,
              child: Opacity(
                opacity: opacity,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color.fromRGBO(235, 242, 255, 0.80),
                    boxShadow: [
                      BoxShadow(
                        blurRadius: 10,
                        color: widget.palette.accentGlow,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [dot(), const SizedBox(height: 14), dot()],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final hasSeconds = widget.digits.hasSeconds;
    final m = _computeMetrics(viewport, hasSeconds, widget.drawerOpen);

    final borderColor = widget.isRunning
        ? widget.palette.accentBorder
        : _hovered
        ? const Color.fromRGBO(255, 255, 255, 0.20)
        : const Color.fromRGBO(255, 255, 255, 0.11);

    final trackWidth = math.min(360.0, viewport.width * 0.78);
    final showProgress = widget.progress > 0 || widget.isRunning;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() {
            _hovered = false;
            _pressed = false;
          }),
          child: GestureDetector(
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onToggleRun,
            child: AnimatedScale(
              scale: _pressed ? 0.988 : 1.0,
              duration: const Duration(milliseconds: 160),
              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOut,
                padding: EdgeInsets.symmetric(
                  horizontal: hasSeconds ? 12 : 16,
                  vertical: hasSeconds ? 10 : 12,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.fromRGBO(255, 255, 255, 0.065),
                      Color.fromRGBO(255, 255, 255, 0.015),
                    ],
                  ),
                  border: Border.all(color: borderColor, width: 1),
                  boxShadow: [
                    BoxShadow(
                      offset: Offset(0, _hovered ? 16 : 12),
                      blurRadius: _hovered ? 38 : 32,
                      color: Color.fromRGBO(0, 0, 0, _hovered ? 0.28 : 0.22),
                    ),
                  ],
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Hours
                      FlipDigit(
                        value: widget.digits.hours.$1,
                        width: m.width,
                        height: m.height,
                        fontSize: m.fontSize,
                        borderRadius: m.radius,
                        palette: widget.palette,
                      ),
                      SizedBox(width: m.pairGap),
                      FlipDigit(
                        value: widget.digits.hours.$2,
                        width: m.width,
                        height: m.height,
                        fontSize: m.fontSize,
                        borderRadius: m.radius,
                        palette: widget.palette,
                      ),

                      SizedBox(width: m.groupGap),
                      _buildColon(),
                      SizedBox(width: m.groupGap),

                      // Minutes
                      FlipDigit(
                        value: widget.digits.minutes.$1,
                        width: m.width,
                        height: m.height,
                        fontSize: m.fontSize,
                        borderRadius: m.radius,
                        palette: widget.palette,
                      ),
                      SizedBox(width: m.pairGap),
                      FlipDigit(
                        value: widget.digits.minutes.$2,
                        width: m.width,
                        height: m.height,
                        fontSize: m.fontSize,
                        borderRadius: m.radius,
                        palette: widget.palette,
                      ),

                      // Optional seconds
                      if (widget.digits.seconds != null) ...[
                        SizedBox(width: m.groupGap),
                        _buildColon(),
                        SizedBox(width: m.groupGap),
                        FlipDigit(
                          value: widget.digits.seconds!.$1,
                          width: m.width,
                          height: m.height,
                          fontSize: m.fontSize,
                          borderRadius: m.radius,
                          palette: widget.palette,
                        ),
                        SizedBox(width: m.pairGap),
                        FlipDigit(
                          value: widget.digits.seconds!.$2,
                          width: m.width,
                          height: m.height,
                          fontSize: m.fontSize,
                          borderRadius: m.radius,
                          palette: widget.palette,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Liquid glass progress filament
        AnimatedOpacity(
          opacity: showProgress ? 1.0 : 0.35,
          duration: const Duration(milliseconds: 260),
          child: Container(
            width: trackWidth,
            height: 4,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: const Color.fromRGBO(255, 255, 255, 0.07),
              border: Border.all(
                color: const Color.fromRGBO(255, 255, 255, 0.08),
                width: 1,
              ),
            ),
            alignment: Alignment.centerLeft,
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 320),
              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
              widthFactor: widget.progress.clamp(0.0, 1.0),
              child: Container(
                height: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    colors: [
                      widget.palette.accentStart,
                      widget.palette.accentEnd,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(blurRadius: 12, color: widget.palette.accentGlow),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DigitMetrics {
  const _DigitMetrics({
    required this.width,
    required this.height,
    required this.fontSize,
    required this.radius,
    required this.pairGap,
    required this.groupGap,
  });

  final double width;
  final double height;
  final double fontSize;
  final double radius;
  final double pairGap;
  final double groupGap;
}
