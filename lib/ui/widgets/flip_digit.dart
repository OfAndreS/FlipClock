import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/theme/glass_palette.dart';

/// Mechanical 3D split-flap digit faithfully matching FlipClock's Liquid Glass
/// design. Wrapped in a [RepaintBoundary] so flipping a single second digit
/// never repaints neighboring digits or the background canvas.
class FlipDigit extends StatefulWidget {
  const FlipDigit({
    super.key,
    required this.value,
    required this.width,
    required this.height,
    required this.fontSize,
    required this.borderRadius,
    required this.palette,
    this.animate = true,
  });

  final String value;
  final double width;
  final double height;
  final double fontSize;
  final double borderRadius;
  final GlassPalette palette;
  final bool animate;

  @override
  State<FlipDigit> createState() => _FlipDigitState();
}

class _FlipDigitState extends State<FlipDigit>
    with SingleTickerProviderStateMixin {
  late String _current;
  late String _previous;
  bool _flipping = false;

  late final AnimationController _controller;

  // Match FlipDigit.css exact timings:
  // Top flap: 0ms -> 245ms (0.0 -> 0.5104 of 480ms)
  // Bottom flap: 235ms -> 480ms (0.4896 -> 1.0 of 480ms)
  static const _totalDuration = Duration(milliseconds: 480);
  static const _topEndFraction = 245 / 480;
  static const _bottomStartFraction = 235 / 480;

  static const _topCurve = Cubic(0.55, 0.055, 0.675, 0.19);
  static const _bottomCurve = Cubic(0.215, 0.61, 0.355, 1.0);

  @override
  void initState() {
    super.initState();
    _current = widget.value;
    _previous = widget.value;
    _controller = AnimationController(vsync: this, duration: _totalDuration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {
            _previous = _current;
            _flipping = false;
          });
        }
      });
  }

  @override
  void didUpdateWidget(covariant FlipDigit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == _current) return;

    if (!widget.animate) {
      _controller.stop();
      _previous = widget.value;
      _current = widget.value;
      _flipping = false;
      return;
    }

    _previous = _current;
    _current = widget.value;
    _flipping = true;
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildHalfTile({
    required String char,
    required bool isTop,
    double darkOverlayOpacity = 0.0,
    double sheenOverlayOpacity = 0.0,
  }) {
    final radius = Radius.circular(widget.borderRadius);
    final borderRadius = isTop
        ? BorderRadius.only(topLeft: radius, topRight: radius)
        : BorderRadius.only(bottomLeft: radius, bottomRight: radius);

    final bgColor = isTop
        ? widget.palette.tileTopBg
        : widget.palette.tileBottomBg;

    final gradientColors = isTop
        ? const [
            Color.fromRGBO(255, 255, 255, 0.16),
            Color.fromRGBO(255, 255, 255, 0.06),
            Color.fromRGBO(12, 16, 26, 0.34),
          ]
        : const [
            Color.fromRGBO(0, 0, 0, 0.22),
            Color.fromRGBO(255, 255, 255, 0.04),
            Color.fromRGBO(255, 255, 255, 0.09),
          ];

    final gradientStops = isTop ? const [0.0, 0.46, 1.0] : const [0.0, 0.38, 1.0];

    final borderSide = BorderSide(
      color: isTop
          ? const Color.fromRGBO(255, 255, 255, 0.18)
          : const Color.fromRGBO(255, 255, 255, 0.14),
      width: 1,
    );

    final halfHeight = widget.height * 0.5;

    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: widget.width,
        height: halfHeight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: borderRadius,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: gradientColors,
                stops: gradientStops,
              ),
              border: Border(
                left: borderSide,
                right: borderSide,
                top: isTop ? borderSide : BorderSide.none,
                bottom: isTop ? BorderSide.none : borderSide,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Inner top/bottom crisp glass rim highlight
                if (isTop)
                  Positioned(
                    top: 0,
                    left: 1,
                    right: 1,
                    height: 1.2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(255, 255, 255, 0.30),
                        borderRadius: BorderRadius.only(
                          topLeft: radius,
                          topRight: radius,
                        ),
                      ),
                    ),
                  )
                else
                  Positioned(
                    bottom: 0,
                    left: 1,
                    right: 1,
                    height: 1.0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(255, 255, 255, 0.12),
                        borderRadius: BorderRadius.only(
                          bottomLeft: radius,
                          bottomRight: radius,
                        ),
                      ),
                    ),
                  ),

                // Digit character positioned across the full tile height and
                // clipped cleanly at the center hinge.
                Positioned(
                  left: 0,
                  right: 0,
                  top: isTop ? 0 : -halfHeight,
                  height: widget.height,
                  child: Center(
                    child: Text(
                      char,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: widget.fontSize,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.02 * widget.fontSize,
                        height: 1.0,
                        color: widget.palette.digitInk,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        shadows: const [
                          Shadow(
                            offset: Offset(0, 2),
                            blurRadius: 10,
                            color: Color.fromRGBO(0, 0, 0, 0.35),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Dynamic folding shadow on falling top flap
                if (darkOverlayOpacity > 0.001)
                  ColoredBox(
                    color: Color.fromRGBO(0, 0, 0, 0.45 * darkOverlayOpacity),
                  ),

                // Dynamic specular sheen on unfolding bottom flap
                if (sheenOverlayOpacity > 0.001)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.fromRGBO(
                            255,
                            255,
                            255,
                            0.28 * sheenOverlayOpacity,
                          ),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.65],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final halfHeight = widget.height * 0.5;

    return RepaintBoundary(
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          boxShadow: const [
            BoxShadow(
              offset: Offset(0, 18),
              blurRadius: 34,
              color: Color.fromRGBO(0, 0, 0, 0.42),
            ),
            BoxShadow(
              offset: Offset(0, 4),
              blurRadius: 10,
              color: Color.fromRGBO(0, 0, 0, 0.28),
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Static upper half (shows next digit as top flap falls away)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: halfHeight,
              child: _buildHalfTile(char: _current, isTop: true),
            ),

            // Static lower half (keeps previous digit until bottom flap lands)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: halfHeight,
              child: _buildHalfTile(
                char: _flipping ? _previous : _current,
                isTop: false,
              ),
            ),

            // Animated 3D flaps (active only while flipping)
            if (_flipping)
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final raw = _controller.value;

                  final topVisible = raw < _topEndFraction;
                  final bottomVisible = raw >= _bottomStartFraction;

                  Widget? topFlap;
                  if (topVisible) {
                    final localT = (raw / _topEndFraction).clamp(0.0, 1.0);
                    final curved = _topCurve.transform(localT);
                    final angle = curved * (math.pi / 2);
                    final shadowOpacity =
                        Curves.easeIn.transform(localT) * 0.90;

                    final matrix = Matrix4.identity()
                      ..setEntry(3, 2, 0.0011)
                      ..rotateX(angle);

                    topFlap = Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: halfHeight,
                      child: Transform(
                        alignment: Alignment.bottomCenter,
                        transform: matrix,
                        child: _buildHalfTile(
                          char: _previous,
                          isTop: true,
                          darkOverlayOpacity: shadowOpacity,
                        ),
                      ),
                    );
                  }

                  Widget? bottomFlap;
                  if (bottomVisible) {
                    final localT =
                        ((raw - _bottomStartFraction) /
                                (1.0 - _bottomStartFraction))
                            .clamp(0.0, 1.0);
                    final curved = _bottomCurve.transform(localT);
                    final angle = -(1.0 - curved) * (math.pi / 2);
                    final sheenOpacity =
                        (1.0 - Curves.easeOut.transform(localT)) * 0.75;

                    final matrix = Matrix4.identity()
                      ..setEntry(3, 2, 0.0011)
                      ..rotateX(angle);

                    bottomFlap = Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      height: halfHeight,
                      child: Transform(
                        alignment: Alignment.topCenter,
                        transform: matrix,
                        child: _buildHalfTile(
                          char: _current,
                          isTop: false,
                          sheenOverlayOpacity: sheenOpacity,
                        ),
                      ),
                    );
                  }

                  return Stack(
                    fit: StackFit.expand,
                    children: [?topFlap, ?bottomFlap],
                  );
                },
              ),

            // Center mechanical split groove
            Positioned(
              left: 0,
              right: 0,
              top: halfHeight - 1,
              height: 2,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color.fromRGBO(0, 0, 0, 0.65),
                        Color.fromRGBO(0, 0, 0, 0.85),
                        Color.fromRGBO(0, 0, 0, 0.65),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        offset: Offset(0, 1),
                        color: Color.fromRGBO(255, 255, 255, 0.14),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Subtle metallic glass hinge pins
            Positioned(
              left: -1,
              top: halfHeight - 5.5,
              width: 4,
              height: 11,
              child: const _HingePin(),
            ),
            Positioned(
              right: -1,
              top: halfHeight - 5.5,
              width: 4,
              height: 11,
              child: const _HingePin(),
            ),
          ],
        ),
      ),
    );
  }
}

class _HingePin extends StatelessWidget {
  const _HingePin();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.fromRGBO(255, 255, 255, 0.45),
              Color.fromRGBO(120, 130, 160, 0.25),
            ],
          ),
          boxShadow: const [
            BoxShadow(
              offset: Offset(0, 1),
              blurRadius: 3,
              color: Color.fromRGBO(0, 0, 0, 0.50),
            ),
          ],
        ),
      ),
    );
  }
}
