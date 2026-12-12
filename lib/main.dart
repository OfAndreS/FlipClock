import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:window_manager/window_manager.dart';
import 'core/engine/flip_clock_engine.dart';
import 'core/models/flipclock_models.dart';
import 'core/theme/glass_palette.dart';
import 'ui/themes/liquid_glass_theme.dart';
import 'ui/widgets/glass_components.dart';
import 'ui/widgets/glass_panels.dart';
import 'ui/widgets/liquid_glass_shell.dart';
import 'ui/widgets/stats_overlay.dart';

bool get _isDesktopPlatform =>
    !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

bool get _isRunningInTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!_isDesktopPlatform) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF0D1018),
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFF0D1018),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }

  runApp(const FlipClockApp());
}

class FlipClockApp extends StatelessWidget {
  const FlipClockApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FlipClock',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0D1018),
        fontFamily: 'Inter',
        useMaterial3: true,
      ),
      home: const FlipClockHome(),
    );
  }
}

class FlipClockHome extends StatefulWidget {
  const FlipClockHome({super.key});

  @override
  State<FlipClockHome> createState() => _FlipClockHomeState();
}

class _FlipClockHomeState extends State<FlipClockHome>
    with WidgetsBindingObserver {
  static const _prefKeepAwakeKey = 'flipclock_keep_awake_v1';
  static const _immersiveIdleDuration = Duration(seconds: 6);

  late final FlipClockEngine _engine;
  final FocusScopeNode _keyboardFocusScopeNode = FocusScopeNode();

  Window? _desktopWindow;
  ListenerId? _windowListenerId;

  bool _dockExpanded = false;
  ActivePanel _activePanel = ActivePanel.none;
  bool _alwaysOnTop = false;
  bool _keepAwake = true;
  bool _isIdle = false;
  bool _isWindowMaximized = false;

  // StandBy / Desk-Clock immersive chrome auto-hide while actively running
  bool _chromeHidden = false;
  Timer? _immersiveTimer;

  @override
  void initState() {
    super.initState();
    _engine = FlipClockEngine();
    _engine.addListener(_onEngineChanged);
    WidgetsBinding.instance.addObserver(this);

    if (_isDesktopPlatform) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _initDesktopWindow());
    } else {
      _restoreKeepAwake();
    }
  }

  Future<void> _restoreKeepAwake() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKeepAwakeKey);
      if (saved == '0' && mounted) {
        setState(() => _keepAwake = false);
      }
    } catch (_) {
      // Ignore storage errors
    }
    await _applyWakelock(_keepAwake && !_isIdle);
  }

  void _onEngineChanged() {
    if (!mounted) return;
    _refreshImmersiveTimer();
  }

  bool get _canAutoHideChrome =>
      !_isRunningInTest &&
      _engine.isRunning &&
      _activePanel == ActivePanel.none &&
      !_dockExpanded &&
      !_isIdle &&
      !_isTextInputFocused();

  void _wakeChrome() {
    if (_chromeHidden && mounted) {
      setState(() => _chromeHidden = false);
    }
    _refreshImmersiveTimer();
  }

  void _refreshImmersiveTimer() {
    _immersiveTimer?.cancel();
    _immersiveTimer = null;
    if (!_canAutoHideChrome) {
      if (_chromeHidden && mounted) {
        setState(() => _chromeHidden = false);
      }
      return;
    }
    _immersiveTimer = Timer(_immersiveIdleDuration, () {
      if (mounted && _canAutoHideChrome && !_chromeHidden) {
        setState(() => _chromeHidden = true);
      }
    });
  }

  void _initDesktopWindow() {
    try {
      final win = WindowManager.instance.getCurrent();
      if (win == null) return;
      _desktopWindow = win;
      win.title = 'FlipClock';
      win.minimumSize = const Size(300, 220).toNative();
      win.setSize(const Size(620, 400).toNative(), false);
      win.titleBarStyle = TitleBarStyle.hidden;
      win.center();

      _windowListenerId = WindowManager.instance.addListener(_onWindowEvent);
    } catch (_) {
      // Ignore in widget tests / headless environments
    }
  }

  void _setIdle(bool idle) {
    if (_isIdle == idle) return;
    setState(() => _isIdle = idle);
    _engine.setWindowIdle(idle);
    _refreshImmersiveTimer();
  }

  void _onWindowEvent(WindowEvent event) {
    if (!mounted) return;
    final winId = _desktopWindow?.id;
    if (winId != null && event.windowId != winId) return;

    switch (event) {
      case WindowBlurredEvent():
      case WindowMinimizedEvent():
        _setIdle(true);
      case WindowFocusedEvent():
        _setIdle(false);
      case WindowRestoredEvent():
        _setIdle(false);
        if (_isWindowMaximized) {
          setState(() => _isWindowMaximized = false);
        }
      case WindowMaximizedEvent():
      case WindowEnteredFullScreenEvent():
        if (!_isWindowMaximized) {
          setState(() => _isWindowMaximized = true);
        }
      case WindowExitedFullScreenEvent():
        if (_isWindowMaximized) {
          setState(() => _isWindowMaximized = false);
        }
      case WindowOcclusionChangedEvent(:final occlusionState):
        _setIdle(occlusionState == WindowOcclusionState.occluded);
      case WindowCloseRequestedEvent():
        unawaited(_engine.flushActiveSession());
      default:
        break;
    }
  }

  @override
  void dispose() {
    _immersiveTimer?.cancel();
    _engine.removeListener(_onEngineChanged);
    WidgetsBinding.instance.removeObserver(this);
    if (_windowListenerId != null) {
      try {
        WindowManager.instance.removeListener(_windowListenerId!);
      } catch (_) {
        // Ignore
      }
    }
    if (!_isDesktopPlatform) {
      _applyWakelock(false);
    }
    _keyboardFocusScopeNode.dispose();
    _engine.dispose();
    super.dispose();
  }

  Future<void> _applyWakelock(bool enabled) async {
    if (_isDesktopPlatform) return;
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Ignore on unsupported platforms/tests
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final idle = state != AppLifecycleState.resumed;
    _setIdle(idle);
    if (!idle) {
      _engine.resyncFromWallClock();
    }
    if (!_isDesktopPlatform) {
      _applyWakelock(_keepAwake && !idle);
    }
  }

  void _togglePin() {
    final next = !_alwaysOnTop;
    setState(() => _alwaysOnTop = next);
    try {
      _desktopWindow?.isAlwaysOnTop = next;
    } catch (_) {
      // Ignore
    }
  }

  void _minimizeWindow() {
    try {
      _desktopWindow?.minimize();
    } catch (_) {
      // Ignore
    }
  }

  Future<void> _closeWindow() async {
    await _engine.flushActiveSession();
    try {
      _desktopWindow?.close();
    } catch (_) {
      // Ignore
    }
  }

  void _toggleKeepAwake() {
    final next = !_keepAwake;
    setState(() => _keepAwake = next);
    _applyWakelock(next && !_isIdle);
    SharedPreferences.getInstance()
        .then((p) => p.setString(_prefKeepAwakeKey, next ? '1' : '0'))
        .catchError((_) => false);
  }

  void _toggleDock() {
    _wakeChrome();
    setState(() {
      _dockExpanded = !_dockExpanded;
      if (!_dockExpanded) {
        _activePanel = ActivePanel.none;
      }
    });
    _refreshImmersiveTimer();
  }

  void _selectPanel(ActivePanel panel) {
    _wakeChrome();
    setState(() {
      if (panel != ActivePanel.none && panel != ActivePanel.stats) {
        _dockExpanded = true;
      }
      _activePanel = panel;
    });
    _refreshImmersiveTimer();
  }

  void _handleClockTap() {
    if (!_isDesktopPlatform) {
      HapticFeedback.lightImpact();
    }
    _wakeChrome();
    _engine.toggleRun();
  }

  bool _handleBackNavigation() {
    if (_activePanel != ActivePanel.none) {
      setState(() => _activePanel = ActivePanel.none);
      _refreshImmersiveTimer();
      return true;
    }
    if (_dockExpanded) {
      setState(() => _dockExpanded = false);
      _refreshImmersiveTimer();
      return true;
    }
    return false;
  }

  bool _isTextInputFocused() {
    final primaryFocus = FocusManager.instance.primaryFocus;
    if (primaryFocus == null || primaryFocus == _keyboardFocusScopeNode) {
      return false;
    }
    final ctx = primaryFocus.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null ||
        ctx.findAncestorWidgetOfExactType<TextField>() != null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    // Do not intercept keyboard shortcuts while typing in any TextField / EditableText
    if (_isTextInputFocused()) {
      _wakeChrome();
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        FocusManager.instance.primaryFocus?.unfocus();
        _keyboardFocusScopeNode.requestFocus();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    final hardware = HardwareKeyboard.instance;
    final hasModifier =
        hardware.isControlPressed ||
        hardware.isMetaPressed ||
        hardware.isAltPressed;

    if (!hasModifier &&
        event.logicalKey == LogicalKeyboardKey.space &&
        _activePanel != ActivePanel.stats) {
      _wakeChrome();
      _engine.toggleRun();
      return KeyEventResult.handled;
    }
    if (!hasModifier &&
        event.logicalKey == LogicalKeyboardKey.keyR &&
        _activePanel != ActivePanel.stats) {
      _wakeChrome();
      _engine.reset();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (_handleBackNavigation()) {
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  Widget _buildDrawerContent(GlassPalette palette) {
    switch (_activePanel) {
      case ActivePanel.presets:
        return PresetsPanel(
          presets: _engine.presets,
          activePreset: _engine.activePreset,
          phase: _engine.phase,
          customTimerMinutes: _engine.customTimerMinutes,
          autoStartNextPhase: _engine.settings.autoStartNextPhase,
          palette: palette,
          onSelectPreset: _engine.selectPreset,
          onSelectPhase: _engine.selectPhase,
          onUpdateCustomTimerMinutes: _engine.updateCustomTimerMinutes,
          onAddCustomPreset: _engine.addCustomPreset,
          onDeleteCustomPreset: _engine.deleteCustomPreset,
          onToggleAutoStart: (v) => _engine.updateSettings(
            _engine.settings.copyWith(autoStartNextPhase: v),
          ),
        );
      case ActivePanel.themes:
        return ThemesPanel(
          settings: _engine.settings,
          performanceMode: _engine.performanceMode,
          palette: palette,
          onUpdateSettings: _engine.updateSettings,
          onChangePerformanceMode: _engine.setPerformanceMode,
        );
      case ActivePanel.ambient:
        return AmbientPanel(
          settings: _engine.settings,
          isAmbientActive: _engine.isAmbientActive,
          palette: palette,
          onUpdateSettings: _engine.updateSettings,
        );
      case ActivePanel.stats:
      case ActivePanel.none:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final isNarrow = screenSize.width < 430;
    final canSystemPop = _activePanel == ActivePanel.none && !_dockExpanded;

    return PopScope(
      canPop: canSystemPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackNavigation();
        }
      },
      child: FocusScope(
        node: _keyboardFocusScopeNode,
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: Scaffold(
          backgroundColor: const Color(0xFF0D1018),
          body: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _wakeChrome(),
            onPointerHover: (_) {
              if (_chromeHidden) _wakeChrome();
            },
            child: ListenableBuilder(
              listenable: _engine,
              builder: (context, _) {
                final palette = GlassPalette.of(_engine.glassTint);
                final isStatsOpen = _activePanel == ActivePanel.stats;
                final isDrawerOpen =
                    _activePanel != ActivePanel.none && !isStatsOpen;
                final hideChrome = _chromeHidden && !isStatsOpen && !isDrawerOpen;
                final showCompletionBanner =
                    _engine.completionPrompt != null &&
                    !_engine.isRunning &&
                    !isDrawerOpen;

                final clockStage = Padding(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    isDrawerOpen ? 2 : 6,
                    14,
                    isDrawerOpen ? 8 : 12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LiquidGlassTheme(
                        digits: _engine.formattedDigits,
                        progress: _engine.progress,
                        isRunning: _engine.isRunning,
                        isIdle: _isIdle,
                        drawerOpen: isDrawerOpen,
                        mode: _engine.activePreset.mode,
                        palette: palette,
                        onToggleRun: _handleClockTap,
                      ),
                      if (showCompletionBanner) ...[
                        const SizedBox(height: 10),
                        PhaseCompleteBanner(
                          completedText: _engine.completionPrompt!,
                          nextPhaseLabel: _engine.phaseLabel,
                          palette: palette,
                          onStartNext: _engine.start,
                          onDismiss: _engine.dismissCompletionPrompt,
                        ),
                      ] else if (isNarrow && !isDrawerOpen && !hideChrome) ...[
                        const SizedBox(height: 10),
                        MobileSessionNotePill(
                          note: _engine.sessionNote,
                          palette: palette,
                          onChanged: _engine.setSessionNote,
                        ),
                      ],
                      SizedBox(height: isDrawerOpen ? 8 : 14),
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOut,
                        opacity: hideChrome ? 0.0 : 1.0,
                        child: IgnorePointer(
                          ignoring: hideChrome,
                          child: ControlDock(
                            expanded: _dockExpanded,
                            isRunning: _engine.isRunning,
                            isAmbientActive: _engine.isAmbientActive,
                            mode: _engine.activePreset.mode,
                            soundEnabled: _engine.settings.soundEnabled,
                            activePanel: _activePanel,
                            performanceMode: _engine.performanceMode,
                            palette: palette,
                            isMobile: !_isDesktopPlatform,
                            onToggleExpanded: _toggleDock,
                            onToggleRun: _engine.toggleRun,
                            onReset: _engine.reset,
                            onSkip: _engine.skipPhase,
                            onToggleSound: _engine.toggleSound,
                            onSelectPanel: _selectPanel,
                          ),
                        ),
                      ),
                    ],
                  ),
                );

                final mainView = AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: const Cubic(0.22, 1.0, 0.36, 1.0),
                  switchOutCurve: Curves.easeOut,
                  transitionBuilder: (child, anim) {
                    return FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.985,
                          end: 1.0,
                        ).animate(anim),
                        child: child,
                      ),
                    );
                  },
                  child: isStatsOpen
                      ? StatsOverlay(
                          key: const ValueKey('stats-overlay'),
                          isDesktop: _isDesktopPlatform,
                          groups: _engine.groups,
                          activeGroupId: _engine.activeGroup.id,
                          sessions: _engine.liveSessions,
                          syncInfo: _engine.syncInfo,
                          syncing: _engine.syncing,
                          syncError: _engine.syncError,
                          palette: palette,
                          performanceMode: _engine.performanceMode,
                          onClose: () =>
                              setState(() => _activePanel = ActivePanel.none),
                          onSelectActiveGroup: _engine.selectGroup,
                          onAddGroup: _engine.addGroup,
                          onUpdateGroup: _engine.updateGroup,
                          onDeleteGroup: _engine.deleteGroup,
                          onDeleteSession: _engine.deleteSession,
                          onUpdateSessionNote: _engine.updateSessionNote,
                          onConnectSync: _engine.connectGitHubSync,
                          onSyncNow: _engine.syncNow,
                          onToggleAutoSync: _engine.toggleAutoSync,
                          onDisconnectSync: _engine.disconnectGitHubSync,
                          onBuildBackupPayload: _engine.buildPersistedPayload,
                          onImportBackup: _engine.importBackupState,
                        )
                      : Column(
                          key: const ValueKey('clock-view'),
                          children: [
                            AnimatedOpacity(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOut,
                              opacity: hideChrome ? 0.0 : 1.0,
                              child: IgnorePointer(
                                ignoring: hideChrome,
                                child: WindowTopBar(
                                  isDesktop: _isDesktopPlatform,
                                  statusText: _engine.statusText,
                                  phase: _engine.phase,
                                  isRunning: _engine.isRunning,
                                  activeGroup: _engine.activeGroup,
                                  groups: _engine.groups,
                                  sessionNote: _engine.sessionNote,
                                  palette: palette,
                                  alwaysOnTop: _alwaysOnTop,
                                  keepAwake: _keepAwake,
                                  showInlineNote: !isNarrow,
                                  onTapStatus: () => _selectPanel(
                                    _activePanel == ActivePanel.presets
                                        ? ActivePanel.none
                                        : ActivePanel.presets,
                                  ),
                                  onSelectGroup: _engine.selectGroup,
                                  onManageGroups: () =>
                                      _selectPanel(ActivePanel.stats),
                                  onChangeSessionNote: _engine.setSessionNote,
                                  onTogglePin: _togglePin,
                                  onMinimize: _minimizeWindow,
                                  onClose: _closeWindow,
                                  onToggleKeepAwake: _toggleKeepAwake,
                                ),
                              ),
                            ),
                            if (!isDrawerOpen)
                              Expanded(child: Center(child: clockStage))
                            else ...[
                              clockStage,
                              Expanded(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  switchInCurve: const Cubic(
                                    0.22,
                                    1.0,
                                    0.36,
                                    1.0,
                                  ),
                                  transitionBuilder: (child, anim) =>
                                      FadeTransition(
                                        opacity: anim,
                                        child: SlideTransition(
                                          position: Tween<Offset>(
                                            begin: const Offset(0, 0.04),
                                            end: Offset.zero,
                                          ).animate(anim),
                                          child: child,
                                        ),
                                      ),
                                  child: GlassDrawerShell(
                                    key: ValueKey('drawer-${_activePanel.name}'),
                                    performanceMode: _engine.performanceMode,
                                    onSwipeDismiss: _isDesktopPlatform
                                        ? null
                                        : () => _selectPanel(ActivePanel.none),
                                    child: _buildDrawerContent(palette),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                );

                final shell = LiquidGlassShell(
                  palette: palette,
                  performanceMode: _engine.performanceMode,
                  isIdle: _isIdle,
                  child: SafeArea(child: mainView),
                );

                if (_isDesktopPlatform) {
                  return DragToResizeArea(
                    window: _desktopWindow,
                    resizeEdgeSize: 6,
                    enableResizeEdges: _isWindowMaximized ? const [] : null,
                    child: shell,
                  );
                }
                return shell;
              },
            ),
          ),
        ),
      ),
    );
  }
}
