import 'package:material_ui/material_ui.dart';
import '../models/flipclock_models.dart';

class GlassPalette {
  const GlassPalette({
    required this.tint,
    required this.label,
    required this.bgCenter,
    required this.bgMid,
    required this.bgEdge,
    required this.orb1,
    required this.orb2,
    required this.orb3,
    required this.accentStart,
    required this.accentEnd,
    required this.accentGlow,
    required this.accentBorder,
    required this.tileTopBg,
    required this.tileBottomBg,
    this.digitInk = const Color.fromRGBO(248, 250, 255, 0.97),
  });

  final GlassTint tint;
  final String label;
  final Color bgCenter;
  final Color bgMid;
  final Color bgEdge;
  final Color orb1;
  final Color orb2;
  final Color orb3;
  final Color accentStart;
  final Color accentEnd;
  final Color accentGlow;
  final Color accentBorder;
  final Color tileTopBg;
  final Color tileBottomBg;
  final Color digitInk;

  static GlassPalette of(GlassTint tint) => _palettes[tint]!;

  static List<GlassPalette> get all => GlassTint.values.map(of).toList();

  static const Map<GlassTint, GlassPalette> _palettes = {
    GlassTint.obsidian: GlassPalette(
      tint: GlassTint.obsidian,
      label: 'Obsidian',
      bgCenter: Color(0xFF1C2438),
      bgMid: Color(0xFF101420),
      bgEdge: Color(0xFF0A0D15),
      orb1: Color.fromRGBO(98, 162, 255, 0.24),
      orb2: Color.fromRGBO(138, 112, 255, 0.18),
      orb3: Color.fromRGBO(76, 206, 200, 0.14),
      accentStart: Color.fromRGBO(132, 198, 255, 0.94),
      accentEnd: Color.fromRGBO(214, 234, 255, 0.98),
      accentGlow: Color.fromRGBO(132, 198, 255, 0.50),
      accentBorder: Color.fromRGBO(164, 212, 255, 0.38),
      tileTopBg: Color(0xFF1E2538),
      tileBottomBg: Color(0xFF151A28),
    ),
    GlassTint.aurora: GlassPalette(
      tint: GlassTint.aurora,
      label: 'Aurora',
      bgCenter: Color(0xFF143242),
      bgMid: Color(0xFF0D1C29),
      bgEdge: Color(0xFF08121B),
      orb1: Color.fromRGBO(64, 224, 208, 0.26),
      orb2: Color.fromRGBO(102, 146, 255, 0.22),
      orb3: Color.fromRGBO(162, 112, 255, 0.16),
      accentStart: Color.fromRGBO(94, 238, 212, 0.94),
      accentEnd: Color.fromRGBO(168, 216, 255, 0.98),
      accentGlow: Color.fromRGBO(94, 238, 212, 0.50),
      accentBorder: Color.fromRGBO(140, 232, 220, 0.38),
      tileTopBg: Color(0xFF162A3A),
      tileBottomBg: Color(0xFF0F1F2C),
    ),
    GlassTint.frost: GlassPalette(
      tint: GlassTint.frost,
      label: 'Frost',
      bgCenter: Color(0xFF2C3952),
      bgMid: Color(0xFF1D2638),
      bgEdge: Color(0xFF141B29),
      orb1: Color.fromRGBO(200, 228, 255, 0.26),
      orb2: Color.fromRGBO(144, 192, 255, 0.20),
      orb3: Color.fromRGBO(255, 255, 255, 0.14),
      accentStart: Color.fromRGBO(206, 232, 255, 0.96),
      accentEnd: Color.fromRGBO(255, 255, 255, 0.98),
      accentGlow: Color.fromRGBO(210, 232, 255, 0.52),
      accentBorder: Color.fromRGBO(216, 234, 255, 0.42),
      tileTopBg: Color(0xFF36445D),
      tileBottomBg: Color(0xFF293449),
    ),
    GlassTint.amber: GlassPalette(
      tint: GlassTint.amber,
      label: 'Amber',
      bgCenter: Color(0xFF2F221B),
      bgMid: Color(0xFF1D1512),
      bgEdge: Color(0xFF120D0B),
      orb1: Color.fromRGBO(255, 168, 96, 0.24),
      orb2: Color.fromRGBO(226, 116, 82, 0.18),
      orb3: Color.fromRGBO(255, 214, 145, 0.12),
      accentStart: Color.fromRGBO(255, 186, 116, 0.95),
      accentEnd: Color.fromRGBO(255, 234, 194, 0.98),
      accentGlow: Color.fromRGBO(255, 180, 108, 0.48),
      accentBorder: Color.fromRGBO(255, 198, 138, 0.36),
      tileTopBg: Color(0xFF31241E),
      tileBottomBg: Color(0xFF241A16),
    ),
    GlassTint.amethyst: GlassPalette(
      tint: GlassTint.amethyst,
      label: 'Amethyst',
      bgCenter: Color(0xFF291C40),
      bgMid: Color(0xFF171026),
      bgEdge: Color(0xFF0E0A18),
      orb1: Color.fromRGBO(176, 124, 255, 0.28),
      orb2: Color.fromRGBO(110, 142, 255, 0.20),
      orb3: Color.fromRGBO(224, 152, 255, 0.14),
      accentStart: Color.fromRGBO(182, 138, 255, 0.95),
      accentEnd: Color.fromRGBO(232, 212, 255, 0.98),
      accentGlow: Color.fromRGBO(178, 132, 255, 0.50),
      accentBorder: Color.fromRGBO(202, 168, 255, 0.38),
      tileTopBg: Color(0xFF281D3D),
      tileBottomBg: Color(0xFF1D152E),
    ),
    GlassTint.rose: GlassPalette(
      tint: GlassTint.rose,
      label: 'Rose',
      bgCenter: Color(0xFF381B28),
      bgMid: Color(0xFF201018),
      bgEdge: Color(0xFF13090E),
      orb1: Color.fromRGBO(244, 118, 156, 0.26),
      orb2: Color.fromRGBO(255, 154, 138, 0.18),
      orb3: Color.fromRGBO(255, 198, 216, 0.12),
      accentStart: Color.fromRGBO(246, 134, 168, 0.95),
      accentEnd: Color.fromRGBO(255, 214, 228, 0.98),
      accentGlow: Color.fromRGBO(246, 134, 168, 0.48),
      accentBorder: Color.fromRGBO(250, 166, 192, 0.38),
      tileTopBg: Color(0xFF361D29),
      tileBottomBg: Color(0xFF27141E),
    ),
    GlassTint.emerald: GlassPalette(
      tint: GlassTint.emerald,
      label: 'Emerald',
      bgCenter: Color(0xFF153328),
      bgMid: Color(0xFF0D201A),
      bgEdge: Color(0xFF07130F),
      orb1: Color.fromRGBO(74, 224, 156, 0.25),
      orb2: Color.fromRGBO(68, 188, 196, 0.18),
      orb3: Color.fromRGBO(170, 248, 208, 0.11),
      accentStart: Color.fromRGBO(88, 232, 168, 0.94),
      accentEnd: Color.fromRGBO(196, 252, 224, 0.98),
      accentGlow: Color.fromRGBO(88, 232, 168, 0.48),
      accentBorder: Color.fromRGBO(132, 240, 192, 0.36),
      tileTopBg: Color(0xFF173227),
      tileBottomBg: Color(0xFF10241C),
    ),
    GlassTint.graphite: GlassPalette(
      tint: GlassTint.graphite,
      label: 'Graphite',
      bgCenter: Color(0xFF262930),
      bgMid: Color(0xFF16181D),
      bgEdge: Color(0xFF0E0F13),
      orb1: Color.fromRGBO(215, 222, 234, 0.18),
      orb2: Color.fromRGBO(140, 148, 164, 0.15),
      orb3: Color.fromRGBO(255, 255, 255, 0.08),
      accentStart: Color.fromRGBO(206, 214, 226, 0.92),
      accentEnd: Color.fromRGBO(255, 255, 255, 0.98),
      accentGlow: Color.fromRGBO(216, 224, 238, 0.42),
      accentBorder: Color.fromRGBO(226, 232, 242, 0.34),
      tileTopBg: Color(0xFF262930),
      tileBottomBg: Color(0xFF1B1D23),
    ),
  };
}
