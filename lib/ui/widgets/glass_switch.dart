import 'package:material_ui/material_ui.dart';
import '../../core/theme/glass_palette.dart';

/// Liquid Glass toggle switch faithfully matching GlassSwitch.tsx & CSS.
class GlassSwitch extends StatelessWidget {
  const GlassSwitch({
    super.key,
    required this.checked,
    required this.onChanged,
    required this.label,
    required this.palette,
  });

  final bool checked;
  final ValueChanged<bool> onChanged;
  final String label;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!checked),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                width: 34,
                height: 20,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: checked
                      ? null
                      : const Color.fromRGBO(255, 255, 255, 0.10),
                  gradient: checked
                      ? LinearGradient(
                          colors: [palette.accentStart, palette.accentEnd],
                        )
                      : null,
                  border: Border.all(
                    color: checked
                        ? const Color.fromRGBO(255, 255, 255, 0.45)
                        : const Color.fromRGBO(255, 255, 255, 0.20),
                  ),
                  boxShadow: checked
                      ? [BoxShadow(blurRadius: 12, color: palette.accentGlow)]
                      : null,
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 200),
                  curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                  alignment: checked
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: Alignment(-0.4, -0.5),
                        colors: [
                          Colors.white,
                          Color.fromRGBO(226, 236, 255, 0.88),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          offset: Offset(0, 2),
                          blurRadius: 5,
                          color: Color.fromRGBO(0, 0, 0, 0.38),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color.fromRGBO(232, 240, 255, 0.88),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pill-shaped segmented control matching `.segmented-glass`.
class SegmentedGlass<T> extends StatelessWidget {
  const SegmentedGlass({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<(T value, String label)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: const Color.fromRGBO(0, 0, 0, 0.26),
        border: Border.all(
          color: const Color.fromRGBO(255, 255, 255, 0.14),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: options.map((opt) {
            final isActive = opt.$1 == selected;
            return MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => onSelected(opt.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: isActive
                        ? const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color.fromRGBO(255, 255, 255, 0.24),
                              Color.fromRGBO(255, 255, 255, 0.10),
                            ],
                          )
                        : null,
                  ),
                  child: Text(
                    opt.$2,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: isActive
                          ? Colors.white
                          : const Color.fromRGBO(226, 236, 255, 0.72),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

/// Shared translucent pill button matching `.glass-pill-btn`.
class GlassActionPill extends StatefulWidget {
  const GlassActionPill({
    super.key,
    required this.onTap,
    required this.child,
    this.primary = false,
  });

  final VoidCallback onTap;
  final Widget child;
  final bool primary;

  @override
  State<GlassActionPill> createState() => _GlassActionPillState();
}

class _GlassActionPillState extends State<GlassActionPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final gradient = widget.primary
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.fromRGBO(134, 198, 255, 0.38),
              Color.fromRGBO(98, 160, 255, 0.18),
            ],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _hovered
                ? const [
                    Color.fromRGBO(255, 255, 255, 0.24),
                    Color.fromRGBO(255, 255, 255, 0.09),
                  ]
                : const [
                    Color.fromRGBO(255, 255, 255, 0.15),
                    Color.fromRGBO(255, 255, 255, 0.05),
                  ],
          );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: widget.primary ? 34 : 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: gradient,
            border: Border.all(
              color: widget.primary
                  ? const Color.fromRGBO(176, 218, 255, 0.46)
                  : _hovered
                  ? const Color.fromRGBO(255, 255, 255, 0.38)
                  : const Color.fromRGBO(255, 255, 255, 0.20),
            ),
          ),
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}
