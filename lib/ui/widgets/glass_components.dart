import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';
import '../../core/models/flipclock_models.dart';
import '../../core/theme/glass_palette.dart';

/// Top bar with draggable window area on Desktop, status pill, group switcher,
/// quick session note pill, and window controls (or Keep-Awake on Android).
class WindowTopBar extends StatefulWidget {
  const WindowTopBar({
    super.key,
    required this.isDesktop,
    required this.statusText,
    required this.phase,
    required this.isRunning,
    required this.activeGroup,
    required this.groups,
    required this.sessionNote,
    required this.palette,
    required this.alwaysOnTop,
    required this.keepAwake,
    required this.onTapStatus,
    required this.onSelectGroup,
    required this.onManageGroups,
    required this.onChangeSessionNote,
    required this.onTogglePin,
    required this.onMinimize,
    required this.onClose,
    required this.onToggleKeepAwake,
    this.showInlineNote = true,
  });

  final bool isDesktop;
  final String statusText;
  final PomodoroPhase phase;
  final bool isRunning;
  final FocusGroup activeGroup;
  final List<FocusGroup> groups;
  final String sessionNote;
  final GlassPalette palette;
  final bool alwaysOnTop;
  final bool keepAwake;
  final VoidCallback onTapStatus;
  final ValueChanged<String> onSelectGroup;
  final VoidCallback onManageGroups;
  final ValueChanged<String> onChangeSessionNote;
  final VoidCallback onTogglePin;
  final VoidCallback onMinimize;
  final VoidCallback onClose;
  final VoidCallback onToggleKeepAwake;
  final bool showInlineNote;

  @override
  State<WindowTopBar> createState() => _WindowTopBarState();
}

class _WindowTopBarState extends State<WindowTopBar> {
  bool _noteEditing = false;
  late final TextEditingController _noteCtrl;
  final FocusNode _noteFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController(text: widget.sessionNote);
    _noteFocus.addListener(() {
      if (!_noteFocus.hasFocus && _noteEditing && mounted) {
        setState(() => _noteEditing = false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant WindowTopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sessionNote != _noteCtrl.text && !_noteEditing) {
      _noteCtrl.text = widget.sessionNote;
    }
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  void _startEditingNote() {
    _noteCtrl.text = widget.sessionNote;
    setState(() => _noteEditing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _noteFocus.requestFocus();
    });
  }

  Widget _buildNoteWidget() {
    if (_noteEditing) {
      return SizedBox(
        width: 165,
        height: 26,
        child: TextField(
          controller: _noteCtrl,
          focusNode: _noteFocus,
          maxLength: 80,
          onChanged: widget.onChangeSessionNote,
          onSubmitted: (_) => setState(() => _noteEditing = false),
          onTapOutside: (_) => _noteFocus.unfocus(),
          style: const TextStyle(
            fontSize: 11.5,
            color: Color.fromRGBO(246, 249, 255, 0.94),
          ),
          decoration: InputDecoration(
            counterText: '',
            hintText: 'Nota da sessão...',
            hintStyle: const TextStyle(
              fontSize: 11.5,
              color: Color.fromRGBO(214, 226, 248, 0.48),
            ),
            filled: true,
            fillColor: const Color.fromRGBO(12, 16, 28, 0.52),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: const BorderSide(
                color: Color.fromRGBO(255, 255, 255, 0.24),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide(color: widget.palette.accentBorder),
            ),
          ),
        ),
      );
    }

    if (widget.sessionNote.trim().isNotEmpty) {
      return _GlassPillButton(
        onTap: _startEditingNote,
        tooltip: 'Editar nota da sessão',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.pencil,
              size: 10,
              color: Color.fromRGBO(230, 238, 255, 0.72),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                widget.sessionNote,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: Color.fromRGBO(242, 246, 255, 0.88),
                ),
              ),
            ),
            const SizedBox(width: 5),
            GestureDetector(
              onTap: () => widget.onChangeSessionNote(''),
              child: const Icon(
                LucideIcons.x,
                size: 11,
                color: Color.fromRGBO(230, 238, 255, 0.65),
              ),
            ),
          ],
        ),
      );
    }

    return _WindowCircleButton(
      icon: LucideIcons.pencil,
      tooltip: 'Adicionar nota rápida à sessão',
      palette: widget.palette,
      onTap: _startEditingNote,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dotColor = widget.phase == PomodoroPhase.focus
        ? const Color(0xFF8CC8FF)
        : const Color(0xFF7CF0C2);

    final barContent = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          // Left status, group switcher & quick session note pills
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                  _GlassPillButton(
                    onTap: widget.onTapStatus,
                    tooltip: 'Trocar modo ou preset',
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: dotColor,
                            boxShadow: [
                              BoxShadow(
                                blurRadius: 8,
                                color: dotColor.withValues(alpha: 0.8),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          widget.statusText,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.1,
                            color: Color.fromRGBO(242, 246, 255, 0.90),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  PopupMenuButton<String>(
                    tooltip: 'Trocar grupo do cronômetro',
                    color: const Color.fromRGBO(16, 21, 34, 0.96),
                    elevation: 16,
                    offset: const Offset(0, 34),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(
                        color: Color.fromRGBO(255, 255, 255, 0.20),
                      ),
                    ),
                    onSelected: (val) {
                      if (val == '__manage_groups__') {
                        widget.onManageGroups();
                      } else {
                        widget.onSelectGroup(val);
                      }
                    },
                    itemBuilder: (context) => [
                      ...widget.groups.map<PopupMenuEntry<String>>((g) {
                        final selected = g.id == widget.activeGroup.id;
                        return PopupMenuItem<String>(
                          value: g.id,
                          height: 36,
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(g.colorHex),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  g.name,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: Colors.white.withValues(
                                      alpha: selected ? 0.98 : 0.86,
                                    ),
                                  ),
                                ),
                              ),
                              if (selected)
                                const Icon(
                                  LucideIcons.check,
                                  size: 13,
                                  color: Colors.white,
                                ),
                            ],
                          ),
                        );
                      }),
                      const PopupMenuDivider(height: 8),
                      const PopupMenuItem<String>(
                        value: '__manage_groups__',
                        height: 36,
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.plus,
                              size: 13,
                              color: Color.fromRGBO(214, 226, 248, 0.86),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Gerenciar grupos',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Color.fromRGBO(236, 242, 255, 0.90),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    child: _GlassPillButton(
                      onTap: null,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(widget.activeGroup.colorHex),
                              boxShadow: const [
                                BoxShadow(
                                  blurRadius: 8,
                                  color: Color.fromRGBO(255, 255, 255, 0.25),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            widget.activeGroup.name,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: Color.fromRGBO(242, 246, 255, 0.90),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            LucideIcons.chevronDown,
                            size: 12,
                            color: Color.fromRGBO(242, 246, 255, 0.65),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.showInlineNote) ...[
                    const SizedBox(width: 7),
                    _buildNoteWidget(),
                  ],
                ],
              ),
            ),
            ),
          ),

          const SizedBox(width: 8),

          // Right window controls
          if (widget.isDesktop)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _WindowCircleButton(
                  icon: widget.alwaysOnTop
                      ? LucideIcons.pin
                      : LucideIcons.pinOff,
                  tooltip: widget.alwaysOnTop
                      ? 'Desafixar do topo'
                      : 'Manter sempre no topo',
                  highlighted: widget.alwaysOnTop,
                  palette: widget.palette,
                  onTap: widget.onTogglePin,
                ),
                const SizedBox(width: 6),
                _WindowCircleButton(
                  icon: LucideIcons.minus,
                  tooltip: 'Minimizar',
                  palette: widget.palette,
                  onTap: widget.onMinimize,
                ),
                const SizedBox(width: 6),
                _WindowCircleButton(
                  icon: LucideIcons.x,
                  tooltip: 'Fechar',
                  isClose: true,
                  palette: widget.palette,
                  onTap: widget.onClose,
                ),
              ],
            )
          else
            _WindowCircleButton(
              icon: widget.keepAwake ? LucideIcons.sun : LucideIcons.moon,
              tooltip: widget.keepAwake
                  ? 'Tela sempre acesa (ativo)'
                  : 'Permitir bloqueio de tela',
              highlighted: widget.keepAwake,
              palette: widget.palette,
              onTap: widget.onToggleKeepAwake,
            ),
        ],
      ),
    );

    if (widget.isDesktop) {
      return Stack(
        children: [
          Positioned.fill(
            child: DragToMoveArea(child: const SizedBox.expand()),
          ),
          barContent,
        ],
      );
    }
    return barContent;
  }
}

/// Liquid Glass collapsed orb ↔ expanded capsule control dock matching
/// ControlDock.tsx & liquid-glass.css.
class ControlDock extends StatelessWidget {
  const ControlDock({
    super.key,
    required this.expanded,
    required this.isRunning,
    required this.isAmbientActive,
    required this.mode,
    required this.soundEnabled,
    required this.activePanel,
    required this.performanceMode,
    required this.palette,
    required this.onToggleExpanded,
    required this.onToggleRun,
    required this.onReset,
    required this.onSkip,
    required this.onToggleSound,
    required this.onSelectPanel,
    this.isMobile = false,
  });

  final bool expanded;
  final bool isRunning;
  final bool isAmbientActive;
  final TimerMode mode;
  final bool soundEnabled;
  final ActivePanel activePanel;
  final PerformanceMode performanceMode;
  final GlassPalette palette;
  final VoidCallback onToggleExpanded;
  final VoidCallback onToggleRun;
  final VoidCallback onReset;
  final VoidCallback onSkip;
  final VoidCallback onToggleSound;
  final ValueChanged<ActivePanel> onSelectPanel;
  final bool isMobile;

  void _hapticLight() {
    if (isMobile) HapticFeedback.lightImpact();
  }

  void _hapticSelection() {
    if (isMobile) HapticFeedback.selectionClick();
  }

  void _togglePanel(ActivePanel panel) {
    _hapticSelection();
    onSelectPanel(activePanel == panel ? ActivePanel.none : panel);
  }

  @override
  Widget build(BuildContext context) {
    final useBlur = performanceMode != PerformanceMode.ultra;
    final btnGap = isMobile ? 6.0 : 8.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SizedBox(
          height: isMobile ? 52 : 48,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: const Cubic(0.22, 1.0, 0.36, 1.0),
              switchOutCurve: Curves.easeOut,
              child: !expanded
                  ? _CollapsedOrbTrigger(
                      key: const ValueKey('dock-collapsed'),
                      isRunning: isRunning,
                      useBlur: useBlur,
                      palette: palette,
                      onTap: () {
                        _hapticSelection();
                        onToggleExpanded();
                      },
                    )
                  : ConstrainedBox(
                      key: const ValueKey('dock-expanded'),
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth,
                      ),
                      child: _ExpandedGlassCapsule(
                        useBlur: useBlur,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _DockCircleButton(
                                icon: isRunning
                                    ? LucideIcons.pause
                                    : LucideIcons.play,
                                tooltip: isRunning
                                    ? 'Pausar (Espaço)'
                                    : 'Iniciar (Espaço)',
                                primary: true,
                                running: isRunning,
                                palette: palette,
                                onTap: () {
                                  _hapticLight();
                                  onToggleRun();
                                },
                              ),
                              SizedBox(width: btnGap),
                              _DockCircleButton(
                                icon: LucideIcons.rotateCcw,
                                tooltip: 'Reiniciar (R)',
                                palette: palette,
                                onTap: () {
                                  _hapticSelection();
                                  onReset();
                                },
                              ),
                              if (mode == TimerMode.pomodoro) ...[
                                SizedBox(width: btnGap),
                                _DockCircleButton(
                                  icon: LucideIcons.skipForward,
                                  tooltip: 'Próxima etapa',
                                  palette: palette,
                                  onTap: () {
                                    _hapticSelection();
                                    onSkip();
                                  },
                                ),
                              ],
                              const _DockDivider(),
                              _DockCircleButton(
                                icon: LucideIcons.timer,
                                tooltip: 'Modos e Presets',
                                selected: activePanel == ActivePanel.presets,
                                palette: palette,
                                onTap: () => _togglePanel(ActivePanel.presets),
                              ),
                              SizedBox(width: btnGap),
                              _DockCircleButton(
                                icon: LucideIcons.waves,
                                tooltip: 'Som ambiente',
                                selected:
                                    activePanel == ActivePanel.ambient ||
                                    isAmbientActive,
                                palette: palette,
                                onTap: () => _togglePanel(ActivePanel.ambient),
                              ),
                              SizedBox(width: btnGap),
                              _DockCircleButton(
                                icon: LucideIcons.chartColumn,
                                tooltip: 'Estatísticas e Grupos',
                                selected: activePanel == ActivePanel.stats,
                                palette: palette,
                                onTap: () => _togglePanel(ActivePanel.stats),
                              ),
                              SizedBox(width: btnGap),
                              _DockCircleButton(
                                icon: LucideIcons.palette,
                                tooltip: 'Cores e Opções',
                                selected: activePanel == ActivePanel.themes,
                                palette: palette,
                                onTap: () => _togglePanel(ActivePanel.themes),
                              ),
                              SizedBox(width: btnGap),
                              _DockCircleButton(
                                icon: soundEnabled
                                    ? LucideIcons.volume2
                                    : LucideIcons.volumeX,
                                tooltip: soundEnabled
                                    ? 'Silenciar alertas'
                                    : 'Ativar alertas',
                                muted: !soundEnabled,
                                palette: palette,
                                onTap: () {
                                  _hapticSelection();
                                  onToggleSound();
                                },
                              ),
                              const _DockDivider(),
                              _DockCircleButton(
                                icon: LucideIcons.x,
                                tooltip: 'Recolher barra',
                                subtle: true,
                                palette: palette,
                                onTap: () {
                                  _hapticSelection();
                                  onToggleExpanded();
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// Compact tappable session note subtitle rendered below the clock stage on
/// narrow mobile portrait screens so the TopBar stays clean and uncluttered.
class MobileSessionNotePill extends StatefulWidget {
  const MobileSessionNotePill({
    super.key,
    required this.note,
    required this.palette,
    required this.onChanged,
  });

  final String note;
  final GlassPalette palette;
  final ValueChanged<String> onChanged;

  @override
  State<MobileSessionNotePill> createState() => _MobileSessionNotePillState();
}

class _MobileSessionNotePillState extends State<MobileSessionNotePill> {
  bool _editing = false;
  late final TextEditingController _ctrl;
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.note);
    _focus.addListener(() {
      if (!_focus.hasFocus && _editing && mounted) {
        setState(() => _editing = false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MobileSessionNotePill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.note != _ctrl.text && !_editing) {
      _ctrl.text = widget.note;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: SizedBox(
          height: 30,
          child: TextField(
            controller: _ctrl,
            focusNode: _focus,
            autofocus: true,
            maxLength: 80,
            textAlign: TextAlign.center,
            onChanged: widget.onChanged,
            onSubmitted: (_) => setState(() => _editing = false),
            onTapOutside: (_) => _focus.unfocus(),
            style: const TextStyle(
              fontSize: 12,
              color: Color.fromRGBO(246, 249, 255, 0.94),
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Nota da sessão...',
              hintStyle: const TextStyle(
                fontSize: 12,
                color: Color.fromRGBO(214, 226, 248, 0.48),
              ),
              filled: true,
              fillColor: const Color.fromRGBO(12, 16, 28, 0.52),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(color: widget.palette.accentBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(color: widget.palette.accentStart),
              ),
            ),
          ),
        ),
      );
    }

    final hasNote = widget.note.trim().isNotEmpty;
    return GestureDetector(
      onTap: () {
        _ctrl.text = widget.note;
        setState(() => _editing = true);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: Color.fromRGBO(255, 255, 255, hasNote ? 0.09 : 0.04),
          border: Border.all(
            color: Color.fromRGBO(255, 255, 255, hasNote ? 0.16 : 0.09),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.pencil,
              size: 10.5,
              color: Color.fromRGBO(220, 232, 255, hasNote ? 0.80 : 0.52),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                hasNote ? widget.note.trim() : 'Adicionar nota da sessão...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: Color.fromRGBO(236, 242, 255, hasNote ? 0.88 : 0.52),
                ),
              ),
            ),
            if (hasNote) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => widget.onChanged(''),
                child: const Icon(
                  LucideIcons.x,
                  size: 11,
                  color: Color.fromRGBO(214, 226, 248, 0.65),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Guided Pomodoro completion pill shown gently below the clock when a phase
/// completes with `autoStartNextPhase == false`.
class PhaseCompleteBanner extends StatelessWidget {
  const PhaseCompleteBanner({
    super.key,
    required this.completedText,
    required this.nextPhaseLabel,
    required this.palette,
    required this.onStartNext,
    required this.onDismiss,
  });

  final String completedText;
  final String nextPhaseLabel;
  final GlassPalette palette;
  final VoidCallback onStartNext;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.accentStart.withValues(alpha: 0.22),
            palette.accentEnd.withValues(alpha: 0.08),
          ],
        ),
        border: Border.all(color: palette.accentBorder),
        boxShadow: [
          BoxShadow(color: palette.accentGlow, blurRadius: 16, spreadRadius: -4),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$completedText · ',
            style: const TextStyle(
              fontSize: 11.5,
              color: Color.fromRGBO(236, 244, 255, 0.85),
            ),
          ),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onStartNext,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: const Color.fromRGBO(255, 255, 255, 0.20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.play,
                      size: 10.5,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Iniciar $nextPhaseLabel',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onDismiss,
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(
                  LucideIcons.x,
                  size: 12,
                  color: Color.fromRGBO(220, 232, 255, 0.72),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassPillButton extends StatefulWidget {
  const _GlassPillButton({
    required this.child,
    required this.onTap,
    this.tooltip,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  State<_GlassPillButton> createState() => _GlassPillButtonState();
}

class _GlassPillButtonState extends State<_GlassPillButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pill = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _hovered
                  ? const [
                      Color.fromRGBO(255, 255, 255, 0.22),
                      Color.fromRGBO(255, 255, 255, 0.08),
                    ]
                  : const [
                      Color.fromRGBO(255, 255, 255, 0.14),
                      Color.fromRGBO(255, 255, 255, 0.04),
                    ],
            ),
            border: Border.all(
              color: _hovered
                  ? const Color.fromRGBO(255, 255, 255, 0.32)
                  : const Color.fromRGBO(255, 255, 255, 0.18),
            ),
            boxShadow: const [
              BoxShadow(
                offset: Offset(0, 4),
                blurRadius: 12,
                color: Color.fromRGBO(0, 0, 0, 0.16),
              ),
            ],
          ),
          child: widget.child,
        ),
      ),
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: pill);
    }
    return pill;
  }
}

class _WindowCircleButton extends StatefulWidget {
  const _WindowCircleButton({
    required this.icon,
    required this.tooltip,
    required this.palette,
    required this.onTap,
    this.highlighted = false,
    this.isClose = false,
  });

  final IconData icon;
  final String tooltip;
  final GlassPalette palette;
  final VoidCallback onTap;
  final bool highlighted;
  final bool isClose;

  @override
  State<_WindowCircleButton> createState() => _WindowCircleButtonState();
}

class _WindowCircleButtonState extends State<_WindowCircleButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isClose && _hovered
        ? const Color.fromRGBO(255, 92, 108, 0.36)
        : widget.highlighted
        ? const Color.fromRGBO(132, 198, 255, 0.24)
        : null;

    final borderColor = widget.isClose && _hovered
        ? const Color.fromRGBO(255, 146, 158, 0.62)
        : widget.highlighted
        ? widget.palette.accentBorder
        : _hovered
        ? const Color.fromRGBO(255, 255, 255, 0.32)
        : const Color.fromRGBO(255, 255, 255, 0.14);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _hovered ? 1.06 : 1.0,
            duration: const Duration(milliseconds: 160),
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: bgColor,
                gradient: bgColor == null
                    ? LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: _hovered
                            ? const [
                                Color.fromRGBO(255, 255, 255, 0.24),
                                Color.fromRGBO(255, 255, 255, 0.08),
                              ]
                            : const [
                                Color.fromRGBO(255, 255, 255, 0.12),
                                Color.fromRGBO(255, 255, 255, 0.03),
                              ],
                      )
                    : null,
                border: Border.all(color: borderColor),
                boxShadow: widget.highlighted
                    ? [
                        BoxShadow(
                          blurRadius: 12,
                          color: widget.palette.accentGlow,
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                widget.icon,
                size: 13,
                color: (_hovered || widget.highlighted)
                    ? Colors.white
                    : const Color.fromRGBO(235, 242, 255, 0.68),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CollapsedOrbTrigger extends StatefulWidget {
  const _CollapsedOrbTrigger({
    super.key,
    required this.isRunning,
    required this.useBlur,
    required this.palette,
    required this.onTap,
  });

  final bool isRunning;
  final bool useBlur;
  final GlassPalette palette;
  final VoidCallback onTap;

  @override
  State<_CollapsedOrbTrigger> createState() => _CollapsedOrbTriggerState();
}

class _CollapsedOrbTriggerState extends State<_CollapsedOrbTrigger> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final orb = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment(-0.35, -0.8),
          end: Alignment(0.35, 0.9),
          colors: [
            Color.fromRGBO(255, 255, 255, 0.17),
            Color.fromRGBO(255, 255, 255, 0.045),
          ],
        ),
        border: Border.all(
          color: widget.isRunning
              ? widget.palette.accentBorder
              : _hovered
              ? const Color.fromRGBO(255, 255, 255, 0.46)
              : const Color.fromRGBO(255, 255, 255, 0.28),
        ),
        boxShadow: [
          const BoxShadow(
            offset: Offset(0, 10),
            blurRadius: 24,
            color: Color.fromRGBO(0, 0, 0, 0.34),
          ),
          if (widget.isRunning || _hovered)
            BoxShadow(
              blurRadius: 16,
              color: widget.palette.accentGlow.withValues(alpha: 0.42),
            ),
        ],
      ),
      child: const Icon(
        LucideIcons.ellipsis,
        size: 20,
        color: Color.fromRGBO(246, 250, 255, 0.92),
      ),
    );

    return Tooltip(
      message: 'Abrir controles',
      child: MouseRegion(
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
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.94 : (_hovered ? 1.08 : 1.0),
            duration: const Duration(milliseconds: 180),
            child: ClipOval(
              child: widget.useBlur
                  ? BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: orb,
                    )
                  : orb,
            ),
          ),
        ),
      ),
    );
  }
}

class _ExpandedGlassCapsule extends StatelessWidget {
  const _ExpandedGlassCapsule({
    required this.useBlur,
    required this.child,
  });

  final bool useBlur;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final capsule = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.fromRGBO(255, 255, 255, 0.16),
            Color.fromRGBO(255, 255, 255, 0.06),
            Color.fromRGBO(255, 255, 255, 0.10),
          ],
          stops: [0.0, 0.52, 1.0],
        ),
        border: Border.all(
          color: const Color.fromRGBO(255, 255, 255, 0.25),
        ),
        boxShadow: const [
          BoxShadow(
            offset: Offset(0, 14),
            blurRadius: 32,
            color: Color.fromRGBO(0, 0, 0, 0.38),
          ),
        ],
      ),
      child: child,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: useBlur
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: capsule,
            )
          : capsule,
    );
  }
}

class _DockDivider extends StatelessWidget {
  const _DockDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 20,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Color.fromRGBO(255, 255, 255, 0.24),
            Colors.transparent,
          ],
        ),
      ),
    );
  }
}

class _DockCircleButton extends StatefulWidget {
  const _DockCircleButton({
    required this.icon,
    required this.tooltip,
    required this.palette,
    required this.onTap,
    this.primary = false,
    this.running = false,
    this.selected = false,
    this.muted = false,
    this.subtle = false,
  });

  final IconData icon;
  final String tooltip;
  final GlassPalette palette;
  final VoidCallback onTap;
  final bool primary;
  final bool running;
  final bool selected;
  final bool muted;
  final bool subtle;

  @override
  State<_DockCircleButton> createState() => _DockCircleButtonState();
}

class _DockCircleButtonState extends State<_DockCircleButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final size = widget.primary ? 36.0 : 34.0;

    Gradient? gradient;
    Color? solidBg;
    Color borderColor;
    List<BoxShadow>? shadows;

    if (widget.primary) {
      // Exact match to `.glass-circle-btn--primary` and `.is-running`
      gradient = widget.running
          ? const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.fromRGBO(124, 240, 194, 0.42),
                Color.fromRGBO(74, 198, 164, 0.20),
              ],
            )
          : const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.fromRGBO(145, 206, 255, 0.42),
                Color.fromRGBO(108, 168, 255, 0.20),
              ],
            );
      borderColor = const Color.fromRGBO(255, 255, 255, 0.38);
      shadows = [
        BoxShadow(
          blurRadius: 16,
          color: widget.palette.accentGlow.withValues(alpha: 0.45),
        ),
        const BoxShadow(
          offset: Offset(0, 6),
          blurRadius: 14,
          color: Color.fromRGBO(0, 0, 0, 0.28),
        ),
      ];
    } else if (widget.selected) {
      // Exact match to `.glass-circle-btn.is-selected`
      solidBg = const Color.fromRGBO(164, 212, 255, 0.26);
      borderColor = const Color.fromRGBO(255, 255, 255, 0.48);
      shadows = [
        BoxShadow(
          blurRadius: 14,
          color: widget.palette.accentGlow.withValues(alpha: 0.42),
        ),
      ];
    } else {
      gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: _hovered
            ? const [
                Color.fromRGBO(255, 255, 255, 0.22),
                Color.fromRGBO(255, 255, 255, 0.08),
              ]
            : const [
                Color.fromRGBO(255, 255, 255, 0.12),
                Color.fromRGBO(255, 255, 255, 0.03),
              ],
      );
      borderColor = _hovered
          ? const Color.fromRGBO(255, 255, 255, 0.42)
          : const Color.fromRGBO(255, 255, 255, 0.20);
      shadows = const [
        BoxShadow(
          offset: Offset(0, 4),
          blurRadius: 10,
          color: Color.fromRGBO(0, 0, 0, 0.22),
        ),
      ];
    }

    final iconColor = widget.muted
        ? const Color.fromRGBO(235, 242, 255, 0.48)
        : widget.subtle && !_hovered
        ? const Color.fromRGBO(244, 248, 255, 0.72)
        : const Color.fromRGBO(246, 250, 255, 0.94);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _hovered ? 1.07 : 1.0,
            duration: const Duration(milliseconds: 160),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: solidBg,
                gradient: gradient,
                border: Border.all(color: borderColor),
                boxShadow: shadows,
              ),
              child: Icon(
                widget.icon,
                size: widget.primary ? 16 : 15,
                color: iconColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
