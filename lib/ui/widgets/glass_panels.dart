import 'dart:ui';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/flipclock_models.dart';
import '../../core/theme/glass_palette.dart';
import 'glass_switch.dart';

/// Translucent Liquid Glass drawer faithfully matching `.glass-drawer` in
/// liquid-glass.css (inherits the active shell tint instead of a dark blue slab).
class GlassDrawerShell extends StatelessWidget {
  const GlassDrawerShell({
    super.key,
    required this.performanceMode,
    required this.child,
    this.onSwipeDismiss,
  });

  final PerformanceMode performanceMode;
  final Widget child;
  final VoidCallback? onSwipeDismiss;

  @override
  Widget build(BuildContext context) {
    final useBlur = performanceMode != PerformanceMode.ultra;

    final panel = Material(
      type: MaterialType.transparency,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: useBlur
                ? const [
                    Color.fromRGBO(255, 255, 255, 0.085),
                    Color.fromRGBO(255, 255, 255, 0.035),
                  ]
                : const [
                    Color.fromRGBO(255, 255, 255, 0.07),
                    Color.fromRGBO(12, 16, 26, 0.72),
                  ],
          ),
          border: Border.all(
            color: const Color.fromRGBO(255, 255, 255, 0.16),
          ),
          boxShadow: const [
            BoxShadow(
              offset: Offset(0, 10),
              blurRadius: 28,
              color: Color.fromRGBO(0, 0, 0, 0.24),
            ),
          ],
        ),
        child: Column(
          children: [
            if (onSwipeDismiss != null)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) > 180) {
                    onSwipeDismiss!();
                  }
                },
                onTap: onSwipeDismiss,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 2),
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: const Color.fromRGBO(255, 255, 255, 0.24),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  onSwipeDismiss != null ? 8 : 14,
                  16,
                  14,
                ),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: useBlur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: panel,
              )
            : panel,
      ),
    );
  }
}

/// Full Modes & Presets panel matching PresetsPanel.tsx.
class PresetsPanel extends StatefulWidget {
  const PresetsPanel({
    super.key,
    required this.presets,
    required this.activePreset,
    required this.phase,
    required this.customTimerMinutes,
    required this.autoStartNextPhase,
    required this.palette,
    required this.onSelectPreset,
    required this.onSelectPhase,
    required this.onUpdateCustomTimerMinutes,
    required this.onAddCustomPreset,
    required this.onDeleteCustomPreset,
    required this.onToggleAutoStart,
  });

  final List<PresetConfig> presets;
  final PresetConfig activePreset;
  final PomodoroPhase phase;
  final int customTimerMinutes;
  final bool autoStartNextPhase;
  final GlassPalette palette;
  final ValueChanged<String> onSelectPreset;
  final ValueChanged<PomodoroPhase> onSelectPhase;
  final ValueChanged<int> onUpdateCustomTimerMinutes;
  final void Function({
    required String name,
    required TimerMode mode,
    required int focusMinutes,
    required int shortBreakMinutes,
    required int longBreakMinutes,
    required int cyclesBeforeLongBreak,
  })
  onAddCustomPreset;
  final ValueChanged<String> onDeleteCustomPreset;
  final ValueChanged<bool> onToggleAutoStart;

  @override
  State<PresetsPanel> createState() => _PresetsPanelState();
}

class _PresetsPanelState extends State<PresetsPanel> {
  bool _creating = false;
  TimerMode _newMode = TimerMode.pomodoro;
  final _nameCtrl = TextEditingController();
  final _focusCtrl = TextEditingController(text: '30');
  final _shortCtrl = TextEditingController(text: '5');
  final _longCtrl = TextEditingController(text: '15');
  final _cyclesCtrl = TextEditingController(text: '4');

  @override
  void dispose() {
    _nameCtrl.dispose();
    _focusCtrl.dispose();
    _shortCtrl.dispose();
    _longCtrl.dispose();
    _cyclesCtrl.dispose();
    super.dispose();
  }

  void _submitNewPreset() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    widget.onAddCustomPreset(
      name: name,
      mode: _newMode,
      focusMinutes: int.tryParse(_focusCtrl.text) ?? 30,
      shortBreakMinutes: int.tryParse(_shortCtrl.text) ?? 5,
      longBreakMinutes: int.tryParse(_longCtrl.text) ?? 15,
      cyclesBeforeLongBreak: int.tryParse(_cyclesCtrl.text) ?? 4,
    );
    _nameCtrl.clear();
    setState(() => _creating = false);
  }

  Widget _buildNumberField(String label, TextEditingController controller) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              color: Color.fromRGBO(214, 226, 248, 0.72),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 34,
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              style: const TextStyle(
                fontSize: 12.5,
                color: Color.fromRGBO(248, 250, 255, 0.95),
              ),
              decoration: _glassInputDecoration(),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _glassInputDecoration({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        fontSize: 12.5,
        color: Color.fromRGBO(214, 226, 248, 0.45),
      ),
      filled: true,
      fillColor: const Color.fromRGBO(10, 14, 24, 0.42),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: Color.fromRGBO(255, 255, 255, 0.16),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: Color.fromRGBO(164, 212, 255, 0.56),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Drawer header: Modos + Novo
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Modos',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color.fromRGBO(250, 252, 255, 0.94),
              ),
            ),
            GlassActionPill(
              onTap: () => setState(() => _creating = !_creating),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.plus, size: 14, color: Colors.white),
                  const SizedBox(width: 5),
                  Text(
                    _creating ? 'Fechar' : 'Novo',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color.fromRGBO(244, 248, 255, 0.92),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        if (_creating) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: const Color.fromRGBO(0, 0, 0, 0.20),
              border: Border.all(
                color: const Color.fromRGBO(255, 255, 255, 0.16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 34,
                        child: TextField(
                          controller: _nameCtrl,
                          onSubmitted: (_) => _submitNewPreset(),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color.fromRGBO(248, 250, 255, 0.95),
                          ),
                          decoration: _glassInputDecoration(
                            hint: 'Nome do preset...',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SegmentedGlass<TimerMode>(
                      selected: _newMode,
                      onSelected: (m) => setState(() => _newMode = m),
                      options: const [
                        (TimerMode.pomodoro, 'Pomodoro'),
                        (TimerMode.timer, 'Timer'),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildNumberField(
                      _newMode == TimerMode.pomodoro ? 'Foco (m)' : 'Min',
                      _focusCtrl,
                    ),
                    if (_newMode == TimerMode.pomodoro) ...[
                      const SizedBox(width: 8),
                      _buildNumberField('Pausa (m)', _shortCtrl),
                      const SizedBox(width: 8),
                      _buildNumberField('Longa (m)', _longCtrl),
                      const SizedBox(width: 8),
                      _buildNumberField('Ciclos', _cyclesCtrl),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                GlassActionPill(
                  primary: true,
                  onTap: _submitNewPreset,
                  child: const Text(
                    'Salvar',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 12),

        // Responsive preset cards grid matching `.preset-grid`
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = (constraints.maxWidth / 164).floor().clamp(2, 6);
            final cardWidth =
                (constraints.maxWidth - (cols - 1) * 8) / cols;

            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.presets.map((preset) {
                final selected = preset.id == widget.activePreset.id;
                return SizedBox(
                  width: cardWidth,
                  child: _PresetCard(
                    preset: preset,
                    selected: selected,
                    palette: widget.palette,
                    onTap: () => widget.onSelectPreset(preset.id),
                    onDelete: preset.builtIn
                        ? null
                        : () => widget.onDeleteCustomPreset(preset.id),
                  ),
                );
              }).toList(),
            );
          },
        ),

        // Pomodoro footer: phase selector + Auto-iniciar
        if (widget.activePreset.mode == TimerMode.pomodoro) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              SegmentedGlass<PomodoroPhase>(
                selected: widget.phase,
                onSelected: widget.onSelectPhase,
                options: [
                  (
                    PomodoroPhase.focus,
                    'Foco · ${widget.activePreset.focusMinutes}m',
                  ),
                  (
                    PomodoroPhase.shortBreak,
                    'Curta · ${widget.activePreset.shortBreakMinutes}m',
                  ),
                  (
                    PomodoroPhase.longBreak,
                    'Longa · ${widget.activePreset.longBreakMinutes}m',
                  ),
                ],
              ),
              GlassSwitch(
                checked: widget.autoStartNextPhase,
                onChanged: widget.onToggleAutoStart,
                label: 'Auto-iniciar',
                palette: widget.palette,
              ),
            ],
          ),
        ],

        // Custom timer duration stepper
        if (widget.activePreset.id == 'custom-timer') ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Duração',
                style: TextStyle(
                  fontSize: 12,
                  color: Color.fromRGBO(218, 230, 252, 0.78),
                ),
              ),
              GlassActionPill(
                onTap: () => widget.onUpdateCustomTimerMinutes(
                  widget.customTimerMinutes - 5,
                ),
                child: const Text(
                  '-5m',
                  style: TextStyle(fontSize: 11.5, color: Colors.white),
                ),
              ),
              _MiniCircleBtn(
                icon: LucideIcons.minus,
                onTap: () => widget.onUpdateCustomTimerMinutes(
                  widget.customTimerMinutes - 1,
                ),
              ),
              SizedBox(
                width: 58,
                child: Text(
                  '${widget.customTimerMinutes} min',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                    color: Colors.white,
                  ),
                ),
              ),
              _MiniCircleBtn(
                icon: LucideIcons.plus,
                onTap: () => widget.onUpdateCustomTimerMinutes(
                  widget.customTimerMinutes + 1,
                ),
              ),
              GlassActionPill(
                onTap: () => widget.onUpdateCustomTimerMinutes(
                  widget.customTimerMinutes + 5,
                ),
                child: const Text(
                  '+5m',
                  style: TextStyle(fontSize: 11.5, color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _PresetCard extends StatefulWidget {
  const _PresetCard({
    required this.preset,
    required this.selected,
    required this.palette,
    required this.onTap,
    this.onDelete,
  });

  final PresetConfig preset;
  final bool selected;
  final GlassPalette palette;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  State<_PresetCard> createState() => _PresetCardState();
}

class _PresetCardState extends State<_PresetCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: widget.selected
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.fromRGBO(138, 202, 255, 0.22),
                      Color.fromRGBO(138, 202, 255, 0.08),
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: _hovered
                        ? const [
                            Color.fromRGBO(255, 255, 255, 0.13),
                            Color.fromRGBO(255, 255, 255, 0.06),
                          ]
                        : const [
                            Color.fromRGBO(255, 255, 255, 0.08),
                            Color.fromRGBO(255, 255, 255, 0.03),
                          ],
                  ),
            border: Border.all(
              color: widget.selected
                  ? widget.palette.accentBorder
                  : _hovered
                  ? const Color.fromRGBO(255, 255, 255, 0.28)
                  : const Color.fromRGBO(255, 255, 255, 0.13),
            ),
            boxShadow: widget.selected
                ? const [
                    BoxShadow(
                      offset: Offset(0, 6),
                      blurRadius: 16,
                      color: Color.fromRGBO(0, 0, 0, 0.20),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.preset.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color.fromRGBO(246, 249, 255, 0.95),
                      ),
                    ),
                  ),
                  if (widget.onDelete != null)
                    GestureDetector(
                      onTap: widget.onDelete,
                      child: const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          LucideIcons.trash2,
                          size: 13,
                          color: Color.fromRGBO(255, 165, 175, 0.78),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                widget.preset.description,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.8,
                  color: Color.fromRGBO(214, 226, 248, 0.68),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full Liquid Glass Themes & Optimization panel matching ThemesPanel.tsx.
class ThemesPanel extends StatelessWidget {
  const ThemesPanel({
    super.key,
    required this.settings,
    required this.performanceMode,
    required this.palette,
    required this.onUpdateSettings,
    required this.onChangePerformanceMode,
  });

  final AppSettings settings;
  final PerformanceMode performanceMode;
  final GlassPalette palette;
  final ValueChanged<AppSettings> onUpdateSettings;
  final ValueChanged<PerformanceMode> onChangePerformanceMode;

  static const _perfHints = {
    PerformanceMode.full:
        'Blur de vidro e animações contínuas com aceleração GPU (salvo só neste dispositivo).',
    PerformanceMode.balanced:
        'Orbs leves e pausa automática sem foco — ~0% GPU ao jogar ou em outra janela.',
    PerformanceMode.ultra:
        'Fundo estático, sem blur pesado e mínimo uso de GPU/RAM.',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Liquid Glass',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color.fromRGBO(250, 252, 255, 0.94),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = (constraints.maxWidth / 118).floor().clamp(2, 8);
            final chipW = (constraints.maxWidth - (cols - 1) * 7) / cols;
            return Wrap(
              spacing: 7,
              runSpacing: 7,
              children: GlassPalette.all.map((p) {
                final active = p.tint == settings.glassTint;
                return SizedBox(
                  width: chipW,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () =>
                          onUpdateSettings(settings.copyWith(glassTint: p.tint)),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: active
                              ? const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color.fromRGBO(255, 255, 255, 0.22),
                                    Color.fromRGBO(255, 255, 255, 0.08),
                                  ],
                                )
                              : const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color.fromRGBO(255, 255, 255, 0.09),
                                    Color.fromRGBO(255, 255, 255, 0.03),
                                  ],
                                ),
                          border: Border.all(
                            color: active
                                ? p.accentBorder
                                : const Color.fromRGBO(255, 255, 255, 0.15),
                          ),
                          boxShadow: active
                              ? [
                                  BoxShadow(
                                    color: p.accentGlow,
                                    blurRadius: 14,
                                    spreadRadius: -2,
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [p.accentStart, p.bgCenter],
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.45),
                                  width: 0.8,
                                ),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                p.label,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: Color.fromRGBO(244, 248, 255, 0.92),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            GlassSwitch(
              checked: settings.showSeconds,
              onChanged: (v) =>
                  onUpdateSettings(settings.copyWith(showSeconds: v)),
              label: 'Segundos (00:00:00)',
              palette: palette,
            ),
            GlassSwitch(
              checked: settings.flipSoundEnabled,
              onChanged: (v) =>
                  onUpdateSettings(settings.copyWith(flipSoundEnabled: v)),
              label: 'Som do flip',
              palette: palette,
            ),
            GlassSwitch(
              checked: settings.soundEnabled,
              onChanged: (v) =>
                  onUpdateSettings(settings.copyWith(soundEnabled: v)),
              label: 'Alerta sonoro',
              palette: palette,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.only(top: 10),
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(
                color: Color.fromRGBO(255, 255, 255, 0.10),
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.gauge,
                        size: 13,
                        color: Color.fromRGBO(226, 236, 255, 0.78),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Otimização',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color.fromRGBO(236, 242, 255, 0.88),
                        ),
                      ),
                    ],
                  ),
                  SegmentedGlass<PerformanceMode>(
                    selected: performanceMode,
                    onSelected: onChangePerformanceMode,
                    options: const [
                      (PerformanceMode.full, 'Completo'),
                      (PerformanceMode.balanced, 'Equilibrado'),
                      (PerformanceMode.ultra, 'Ultra Eco'),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _perfHints[performanceMode]!,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color.fromRGBO(210, 224, 248, 0.66),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ambient sound selector panel matching AmbientPanel.tsx with live native
/// SoLoud playback.
class AmbientPanel extends StatelessWidget {
  const AmbientPanel({
    super.key,
    required this.settings,
    required this.isAmbientActive,
    required this.palette,
    required this.onUpdateSettings,
  });

  final AppSettings settings;
  final bool isAmbientActive;
  final GlassPalette palette;
  final ValueChanged<AppSettings> onUpdateSettings;

  static const _options = [
    (AmbientPreset.off, 'Off', LucideIcons.volumeX),
    (AmbientPreset.brown, 'Brown', LucideIcons.flame),
    (AmbientPreset.rain, 'Chuva', LucideIcons.cloudRain),
    (AmbientPreset.pink, 'Pink', LucideIcons.radio),
    (AmbientPreset.ocean, 'Oceano', LucideIcons.waves),
  ];

  @override
  Widget build(BuildContext context) {
    final pct = (settings.ambientVolume * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Text(
              'Ambiente',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color.fromRGBO(250, 252, 255, 0.94),
              ),
            ),
            if (settings.ambientPreset != AmbientPreset.off) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: isAmbientActive
                      ? palette.accentGlow.withValues(alpha: 0.22)
                      : const Color.fromRGBO(255, 255, 255, 0.08),
                  border: Border.all(
                    color: isAmbientActive
                        ? palette.accentBorder
                        : const Color.fromRGBO(255, 255, 255, 0.12),
                  ),
                ),
                child: Text(
                  isAmbientActive ? 'Ativo' : 'Em espera',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color.fromRGBO(230, 240, 255, 0.85),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _options.map((opt) {
            final selected = settings.ambientPreset == opt.$1;
            return MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => onUpdateSettings(
                  settings.copyWith(ambientPreset: opt.$1),
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: selected
                        ? const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color.fromRGBO(138, 202, 255, 0.22),
                              Color.fromRGBO(138, 202, 255, 0.08),
                            ],
                          )
                        : const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color.fromRGBO(255, 255, 255, 0.08),
                              Color.fromRGBO(255, 255, 255, 0.03),
                            ],
                          ),
                    border: Border.all(
                      color: selected
                          ? palette.accentBorder
                          : const Color.fromRGBO(255, 255, 255, 0.14),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        opt.$3,
                        size: 14,
                        color: const Color.fromRGBO(244, 248, 255, 0.90),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        opt.$2,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color.fromRGBO(244, 248, 255, 0.92),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 240,
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.volume1,
                    size: 14,
                    color: Color.fromRGBO(220, 232, 255, 0.72),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 6,
                        ),
                        activeTrackColor: palette.accentStart,
                        inactiveTrackColor: const Color.fromRGBO(
                          255,
                          255,
                          255,
                          0.14,
                        ),
                        thumbColor: Colors.white,
                      ),
                      child: Slider(
                        value: settings.ambientVolume,
                        onChanged: (v) => onUpdateSettings(
                          settings.copyWith(ambientVolume: v),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '$pct%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontFeatures: [FontFeature.tabularFigures()],
                        color: Color.fromRGBO(220, 232, 255, 0.78),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            GlassSwitch(
              checked: settings.ambientOnlyWhileFocus,
              onChanged: (v) => onUpdateSettings(
                settings.copyWith(ambientOnlyWhileFocus: v),
              ),
              label: 'Só em foco',
              palette: palette,
            ),
          ],
        ),
      ],
    );
  }
}

class _MiniCircleBtn extends StatelessWidget {
  const _MiniCircleBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.fromRGBO(255, 255, 255, 0.14),
                Color.fromRGBO(255, 255, 255, 0.04),
              ],
            ),
            border: Border.all(
              color: const Color.fromRGBO(255, 255, 255, 0.20),
            ),
          ),
          child: Icon(icon, size: 13, color: Colors.white),
        ),
      ),
    );
  }
}
