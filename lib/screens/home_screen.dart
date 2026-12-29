import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../audio/lyrics_service.dart';
import '../audio/player_controller.dart';
import '../models/track.dart';
import '../theme/kobzar_theme.dart';
import '../widgets/eq_curve_painter.dart';
import '../widgets/procedural_cover.dart';
import '../widgets/track_row.dart';
import '../widgets/visualizer.dart';

/// Головний адаптивний екран музичного плеєра «Кобзар».
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final PlayerController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final FocusNode _rootFocusNode = FocusNode();
  final ScrollController _lyricsScrollController = ScrollController();
  Timer? _searchDebounce;

  String? _lastScrolledTrackId;
  int _lastScrolledLyricIndex = -1;
  final Map<int, GlobalKey> _lyricLineKeys = <int, GlobalKey>{};

  /// Індекс правої вкладки на Desktop (0: Плейлист, 1: Текст пісні, 2: Звук і EQ).
  int _desktopTab = 0;

  /// Індекс вкладки на Mobile (0: Плеєр, 1: Список, 2: Текст, 3: Звук).
  int _mobileTab = 0;

  /// Оптимістична позиція під час перетягування слайдера перемотування.
  double? _dragSeekMs;

  /// Перемикання правого таймкоду між «тривалість» та «залишилось».
  bool _showRemainingTime = false;

  /// Точка старту горизонтального свайпу на міні-плеєрі (ігноруємо краї екрана 24dp).
  double? _miniSwipeStartX;
  double _miniSwipeDelta = 0.0;

  PlayerController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _searchController.text = _c.searchQuery;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _rootFocusNode.dispose();
    _lyricsScrollController.dispose();
    super.dispose();
  }

  void _maybeAutoScrollLyrics(String trackId, int activeIdx) {
    if (trackId == _lastScrolledTrackId && activeIdx == _lastScrolledLyricIndex) {
      return;
    }
    final trackChanged = trackId != _lastScrolledTrackId;
    _lastScrolledTrackId = trackId;
    _lastScrolledLyricIndex = activeIdx;
    if (trackChanged) {
      _lyricLineKeys.clear();
    }
    if (activeIdx < 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final key = _lyricLineKeys[activeIdx];
      final ctx = key?.currentContext;
      if (ctx == null || !_lyricsScrollController.hasClients) return;
      final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.35,
        duration: disableAnim ? Duration.zero : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _showLyricsSearchDialog(BuildContext context) async {
    final track = _c.currentTrack;
    final initialQuery = track.isBuiltin
        ? track.title
        : '${track.title} ${track.artist == 'Локальний файл' ? '' : track.artist}'.trim();
    await showDialog<void>(
      context: context,
      builder: (ctx) => _LyricsSearchDialog(
        controller: _c,
        initialQuery: initialQuery,
      ),
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 150), () {
      _c.setSearchQuery(value);
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _c.setSearchQuery('');
  }

  bool get _isEditingText {
    final widget = FocusManager.instance.primaryFocus?.context?.widget;
    return widget is EditableText || _searchFocusNode.hasFocus;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final ctrl = pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight) ||
        pressed.contains(LogicalKeyboardKey.metaLeft) ||
        pressed.contains(LogicalKeyboardKey.metaRight);
    final shift = pressed.contains(LogicalKeyboardKey.shiftLeft) ||
        pressed.contains(LogicalKeyboardKey.shiftRight);
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape) {
      if (_searchController.text.isNotEmpty) {
        _clearSearch();
        _searchFocusNode.unfocus();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (ctrl) {
      if (key == LogicalKeyboardKey.keyO) {
        _c.importLocalFiles();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyF) {
        setState(() {
          _desktopTab = 0;
          _mobileTab = 1;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _searchFocusNode.requestFocus();
        });
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.digit1) {
        setState(() {
          _desktopTab = 0;
          _mobileTab = 1;
        });
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.digit2) {
        setState(() {
          _desktopTab = 1;
          _mobileTab = 2;
        });
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.digit3) {
        setState(() {
          _desktopTab = 2;
          _mobileTab = 3;
        });
        return KeyEventResult.handled;
      }
      if (shift && key == LogicalKeyboardKey.keyT) {
        _c.toggleTheme();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    // Не перехоплюємо літери, пробіл і стрілки під час введення в поле пошуку
    if (_isEditingText) {
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.space) {
      _c.togglePlayPause();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyM) {
      _c.toggleMute();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _c.seekRelative(Duration(seconds: shift ? -15 : -5));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _c.seekRelative(Duration(seconds: shift ? 15 : 5));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyS) {
      _c.toggleShuffle();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyR) {
      _c.cycleRepeatMode();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyL) {
      _c.toggleFavorite(_c.currentTrack.id);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.question ||
        (shift && key == LogicalKeyboardKey.slash)) {
      _showShortcutsDialog(context);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  bool get _isMacOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  void _showShortcutsDialog(BuildContext context) {
    final colors = context.kobzarColors;
    final mod = _isMacOS ? '⌘' : 'Ctrl + ';
    final shiftMod = _isMacOS ? '⌘⇧' : 'Ctrl + Shift + ';
    final shortcuts = <(String, String)>[
      ('Space', 'Відтворити або поставити на паузу'),
      ('M', 'Вимкнути або увімкнути звук'),
      ('← / →', 'Перемотати на ±5 секунд'),
      ('Shift + ← / →', 'Перемотати на ±15 секунд'),
      ('${mod}O', 'Відкрити локальні аудіофайли'),
      ('${mod}F', 'Перейти до пошуку в списку'),
      ('${mod}1 / 2 / 3', 'Вкладки: Плейлист / Текст / Звук і EQ'),
      ('S', 'Увімкнути або вимкнути випадковий порядок'),
      ('R', 'Змінити режим повторення'),
      ('L', 'Додати або прибрати поточний трек з улюблених'),
      ('${shiftMod}T', 'Перемкнути темну / світлу тему'),
      ('?', 'Показати цю довідку'),
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Гарячі клавіші'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: shortcuts.map((item) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.bgSurface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.borderStrong),
                        ),
                        child: Text(
                          item.$1,
                          style: KobzarTypography.sans(
                            size: 12,
                            weight: FontWeight.w600,
                            color: colors.textPrimary,
                            tabular: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item.$2,
                          style: KobzarTypography.sans(
                            size: 13,
                            weight: FontWeight.w400,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Зрозуміло'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final colors = context.kobzarColors;

        return Focus(
          focusNode: _rootFocusNode,
          autofocus: true,
          onKeyEvent: _handleKeyEvent,
          child: Scaffold(
            backgroundColor: colors.bgCanvas,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final height = constraints.maxHeight;
                  final isLandscapeCompact = width > height && height < 500;
                  final isDesktop = width >= kDesktopBreakpoint;

                  if (isLandscapeCompact) {
                    return _buildLandscapeMobile(context, width, height);
                  }
                  if (isDesktop) {
                    return _buildDesktopLayout(context, width, height);
                  }
                  return _buildMobileOrCompactLayout(context, width, height);
                },
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // DESKTOP (>= 960px)
  // ---------------------------------------------------------------------------

  Widget _buildDesktopLayout(
    BuildContext context,
    double width,
    double height,
  ) {
    final colors = context.kobzarColors;
    final horizontalPad = width >= 1200 ? 32.0 : 20.0;
    final gap = width >= 1200 ? 32.0 : 20.0;

    return Column(
      children: <Widget>[
        _buildDesktopHeader(context),
        _buildFeedbackBanners(context),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1520),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  height < 740 ? 12 : 20,
                  horizontalPad,
                  height < 740 ? 12 : 20,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Flexible(
                      flex: 46,
                      child: LayoutBuilder(
                        builder: (context, leftConstraints) =>
                            _buildDesktopPlayerStage(context, leftConstraints),
                      ),
                    ),
                    SizedBox(width: gap * 0.5),
                    VerticalDivider(width: 1, color: colors.borderSubtle),
                    SizedBox(width: gap * 0.5),
                    Flexible(
                      flex: 54,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _buildDesktopTabBar(context),
                          const SizedBox(height: 12),
                          Expanded(
                            child: switch (_desktopTab) {
                              0 => _buildPlaylistTab(context, isMobile: false),
                              1 => _buildLyricsTab(context, isMobile: false),
                              _ => _buildSoundTab(context, isMobile: false),
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopHeader(BuildContext context) {
    final colors = context.kobzarColors;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        border: Border(bottom: BorderSide(color: colors.borderSubtle)),
      ),
      child: Row(
        children: <Widget>[
          _KobzarLogoMark(color: colors.accentPrimary),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Кобзар',
              overflow: TextOverflow.ellipsis,
              style: KobzarTypography.serif(
                size: 20,
                weight: FontWeight.w600,
                color: colors.textPrimary,
                letterSpacing: 0.2,
              ),
            ),
          ),
          const Spacer(),
          if (_c.isSynthesizing) ...<Widget>[
            _SynthesizingPill(colors: colors),
            const SizedBox(width: 12),
          ],
          OutlinedButton.icon(
            onPressed: _c.importLocalFiles,
            icon: const Icon(Icons.folder_open_rounded, size: 18),
            label: const Text('Відкрити'),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Гарячі клавіші (?)',
            child: IconButton(
              onPressed: () => _showShortcutsDialog(context),
              icon: const Icon(Icons.help_outline_rounded, size: 22),
              color: colors.textSecondary,
            ),
          ),
          Tooltip(
            message: _c.isDarkTheme
                ? 'Увімкнути світлу тему (Лляний папір)'
                : 'Увімкнути темну тему (Карпатська ніч)',
            child: IconButton(
              onPressed: _c.toggleTheme,
              icon: Icon(
                _c.isDarkTheme
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                size: 22,
              ),
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTabBar(BuildContext context) {
    final colors = context.kobzarColors;
    const labels = <String>['Плейлист', 'Текст пісні', 'Звук і EQ'];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List<Widget>.generate(labels.length, (index) {
        final active = _desktopTab == index;
        return Semantics(
          button: true,
          selected: active,
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => setState(() => _desktopTab = index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: active ? colors.accentPrimarySoft : colors.bgSurface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: active ? colors.accentPrimary : colors.borderStrong,
                ),
              ),
              child: Text(
                labels[index],
                style: KobzarTypography.sans(
                  size: 14,
                  weight: active ? FontWeight.w600 : FontWeight.w500,
                  color: active ? colors.accentPrimary : colors.textSecondary,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDesktopPlayerStage(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final h = constraints.maxHeight;
    final w = constraints.maxWidth;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final isTight = h < 660 || textScale > 1.25;

    final vizHeight = h < 610 ? 62.0 : (h < 760 ? 78.0 : 96.0);
    final vGap = h < 610 ? 8.0 : (h < 760 ? 10.0 : 14.0);
    // Оцінка висоти текстового блоку, візуалізатора, seek bar, транспорту й нижнього рядка
    final reservedHeight = 355.0 + vizHeight + vGap * 4;
    final coverSize = math
        .min(
          w * 0.65,
          math.min(272.0, h - reservedHeight),
        )
        .clamp(112.0, 272.0);

    final content = Column(
      mainAxisAlignment:
          isTight ? MainAxisAlignment.start : MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Center(
          child: _AlbumArtwork(
            track: _c.currentTrack,
            size: coverSize,
            borderRadius: 16,
            isPlaying: _c.isPlaying,
            onPickCover: () => _c.pickCustomCoverForTrack(_c.currentTrack.id),
            onCycleCover: () => _c.cycleProceduralCover(_c.currentTrack.id),
            onResetCover: () => _c.resetTrackCover(_c.currentTrack.id),
          ),
        ),
        SizedBox(height: vGap),
        _buildTrackHeaderInfo(context, isMobile: false, center: true),
        SizedBox(height: vGap),
        KobzarVisualizer(
          mode: _c.visualizerMode,
          onModeChanged: _c.setVisualizerMode,
          isPlaying: _c.isPlaying,
          position: _c.position,
          synthResult: _c.currentSynth,
          isMobile: false,
          height: vizHeight,
        ),
        SizedBox(height: vGap),
        _buildSeekBar(context, isMobile: false),
        SizedBox(height: h < 610 ? 4 : 6),
        _buildTransportControls(context, isMobile: false),
        SizedBox(height: h < 610 ? 6 : 8),
        _buildBottomUtilityRow(context, isMobile: false),
      ],
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.only(right: 4, bottom: 4),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: isTight ? 0 : h - 4),
        child: content,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // MOBILE (< 640px) & COMPACT (640–959px)
  // ---------------------------------------------------------------------------

  Widget _buildMobileOrCompactLayout(
    BuildContext context,
    double width,
    double height,
  ) {
    final colors = context.kobzarColors;
    final isMobile = width < kMobileBreakpoint;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final showMiniPlayer = _mobileTab != 0 && !keyboardOpen;

    return Column(
      children: <Widget>[
        _buildMobileTopBar(context),
        _buildFeedbackBanners(context),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isMobile ? double.infinity : 680),
              child: switch (_mobileTab) {
                0 => _buildMobilePlayerTab(context, width, height),
                1 => Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: _buildPlaylistTab(context, isMobile: true),
                  ),
                2 => Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: _buildLyricsTab(context, isMobile: true),
                  ),
                _ => Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: _buildSoundTab(context, isMobile: true),
                  ),
              },
            ),
          ),
        ),
        if (showMiniPlayer) _buildMiniPlayer(context),
        Container(
          decoration: BoxDecoration(
            color: colors.bgSurface,
            border: Border(top: BorderSide(color: colors.borderSubtle)),
          ),
          child: NavigationBar(
            selectedIndex: _mobileTab,
            onDestinationSelected: (idx) => setState(() => _mobileTab = idx),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.graphic_eq_rounded),
                label: 'Плеєр',
              ),
              NavigationDestination(
                icon: Icon(Icons.queue_music_rounded),
                label: 'Список',
              ),
              NavigationDestination(
                icon: Icon(Icons.lyrics_outlined),
                selectedIcon: Icon(Icons.lyrics_rounded),
                label: 'Текст',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_rounded),
                label: 'Звук',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobileTopBar(BuildContext context) {
    final colors = context.kobzarColors;
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        border: Border(bottom: BorderSide(color: colors.borderSubtle)),
      ),
      child: Row(
        children: <Widget>[
          _KobzarLogoMark(color: colors.accentPrimary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Кобзар',
              overflow: TextOverflow.ellipsis,
              style: KobzarTypography.serif(
                size: 20,
                weight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ),
          if (_c.isSynthesizing) ...<Widget>[
            _SynthesizingPill(colors: colors, compact: true),
            const SizedBox(width: 4),
          ],
          SizedBox(
            width: kMinTouchTargetMobile,
            height: kMinTouchTargetMobile,
            child: IconButton(
              tooltip: _c.isDarkTheme
                  ? 'Світла тема'
                  : 'Темна тема',
              onPressed: _c.toggleTheme,
              icon: Icon(
                _c.isDarkTheme
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                size: 22,
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobilePlayerTab(
    BuildContext context,
    double width,
    double height,
  ) {
    final availableW = (width - 32).clamp(240.0, 480.0);
    final coverSize = math.min(availableW * 0.78, height * 0.31).clamp(132.0, 260.0);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: _AlbumArtwork(
              track: _c.currentTrack,
              size: coverSize,
              borderRadius: 20,
              isPlaying: _c.isPlaying,
              onPickCover: () => _c.pickCustomCoverForTrack(_c.currentTrack.id),
              onCycleCover: () => _c.cycleProceduralCover(_c.currentTrack.id),
              onResetCover: () => _c.resetTrackCover(_c.currentTrack.id),
            ),
          ),
          const SizedBox(height: 14),
          _buildTrackHeaderInfo(context, isMobile: true, center: false),
          const SizedBox(height: 14),
          KobzarVisualizer(
            mode: _c.visualizerMode,
            onModeChanged: _c.setVisualizerMode,
            isPlaying: _c.isPlaying,
            position: _c.position,
            synthResult: _c.currentSynth,
            isMobile: true,
            height: 70,
          ),
          const SizedBox(height: 12),
          _buildSeekBar(context, isMobile: true),
          const SizedBox(height: 6),
          _buildTransportControls(context, isMobile: true),
          const SizedBox(height: 10),
          _buildBottomUtilityRow(context, isMobile: true),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // LANDSCAPE MOBILE (height < 500 && width > height)
  // ---------------------------------------------------------------------------

  Widget _buildLandscapeMobile(
    BuildContext context,
    double width,
    double height,
  ) {
    final colors = context.kobzarColors;
    final coverSize = (height * 0.42).clamp(96.0, 148.0);

    return Row(
      children: <Widget>[
        Expanded(
          flex: 48,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _AlbumArtwork(
                      track: _c.currentTrack,
                      size: coverSize,
                      borderRadius: 12,
                      isPlaying: _c.isPlaying,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildTrackHeaderInfo(
                        context,
                        isMobile: true,
                        center: false,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildSeekBar(context, isMobile: true),
                _buildTransportControls(context, isMobile: true),
              ],
            ),
          ),
        ),
        VerticalDivider(width: 1, color: colors.borderSubtle),
        Expanded(
          flex: 52,
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            for (final (i, label) in const <(int, String)>[
                              (1, 'Список'),
                              (2, 'Текст'),
                              (3, 'Звук'),
                            ]) ...<Widget>[
                              ChoiceChip(
                                label: Text(label),
                                selected: (_mobileTab == 0 ? 1 : _mobileTab) == i,
                                onSelected: (_) => setState(() => _mobileTab = i),
                              ),
                              const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Змінити тему',
                      onPressed: _c.toggleTheme,
                      icon: Icon(
                        _c.isDarkTheme
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: switch (_mobileTab) {
                    2 => _buildLyricsTab(context, isMobile: true),
                    3 => _buildSoundTab(context, isMobile: true),
                    _ => _buildPlaylistTab(context, isMobile: true),
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // SHARED PLAYER SUB-WIDGETS
  // ---------------------------------------------------------------------------

  Widget _buildFeedbackBanners(BuildContext context) {
    final colors = context.kobzarColors;
    final error = _c.errorMessage;
    final status = _c.statusMessage;
    if (error == null && status == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        children: <Widget>[
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.errorBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.kalynaRed),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.error_outline_rounded,
                      color: colors.kalynaRed,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        error,
                        style: KobzarTypography.sans(
                          size: 13,
                          weight: FontWeight.w500,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Закрити повідомлення',
                      onPressed: _c.clearError,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: colors.kalynaRed,
                    ),
                  ],
                ),
              ),
            ),
          if (status != null)
            Semantics(
              liveRegion: true,
              child: Container(
                margin: EdgeInsets.only(top: error != null ? 8 : 0),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.successBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.success),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: colors.success,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        status,
                        style: KobzarTypography.sans(
                          size: 13,
                          weight: FontWeight.w500,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Закрити повідомлення',
                      onPressed: _c.clearStatus,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: colors.success,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTrackHeaderInfo(
    BuildContext context, {
    required bool isMobile,
    required bool center,
  }) {
    final colors = context.kobzarColors;
    final track = _c.currentTrack;
    final isFav = _c.isFavorite(track.id);

    final badges = <Widget>[
      _InfoBadge(
        text: track.isBuiltin ? '44.1 kHz · 16-bit · Stereo WAV' : track.formatLabel,
        color: colors.accentSecondarySoft,
        borderColor: colors.accentSecondary.withValues(alpha: 0.45),
        textColor: colors.isDark ? colors.accentSecondary : colors.accentSecondaryText,
      ),
      if (track.isBuiltin)
        _InfoBadge(
          text: _c.timbre.label,
          color: colors.accentPrimarySoft,
          borderColor: colors.accentPrimary.withValues(alpha: 0.55),
          textColor: colors.accentPrimary,
        ),
      if (track.bpm != null)
        _InfoBadge(
          text: '${track.bpm} BPM',
          color: colors.bgSurface,
          borderColor: colors.borderSubtle,
          textColor: colors.textMuted,
          tabular: true,
        ),
    ];

    return Column(
      crossAxisAlignment:
          center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment:
              center ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Text(
                track.title,
                textAlign: center ? TextAlign.center : TextAlign.start,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: KobzarTypography.serif(
                  size: isMobile ? 21 : 25,
                  weight: FontWeight.w600,
                  color: colors.textPrimary,
                  height: 1.2,
                ),
              ),
            ),
            if (isMobile)
              SizedBox(
                width: kMinTouchTargetMobile,
                height: kMinTouchTargetMobile,
                child: IconButton(
                  tooltip: isFav
                      ? 'Прибрати з улюблених'
                      : 'Додати в улюблені',
                  onPressed: () => _c.toggleFavorite(track.id),
                  icon: Icon(
                    isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: isFav ? colors.kalynaRed : colors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${track.artist} · ${track.album}',
          textAlign: center ? TextAlign.center : TextAlign.start,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: KobzarTypography.sans(
            size: 14,
            weight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: center ? WrapAlignment.center : WrapAlignment.start,
          spacing: 6,
          runSpacing: 6,
          children: badges,
        ),
      ],
    );
  }

  Widget _buildSeekBar(BuildContext context, {required bool isMobile}) {
    final colors = context.kobzarColors;
    final totalMs = math.max(1, _c.duration.inMilliseconds).toDouble();
    final currentMs = (_dragSeekMs ?? _c.position.inMilliseconds.toDouble())
        .clamp(0.0, totalMs);
    final currentDur = Duration(milliseconds: currentMs.round());
    final remainingDur = Duration(
      milliseconds: math.max(0, (_c.duration.inMilliseconds - currentMs.round())),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: _dragSeekMs != null ? 6 : 4,
            activeTrackColor: colors.accentPrimary,
            inactiveTrackColor: colors.trackRail,
            thumbColor: colors.accentPrimary,
            thumbShape: RoundSliderThumbShape(
              enabledThumbRadius: isMobile ? 7 : 6,
            ),
          ),
          child: SizedBox(
            height: isMobile ? kMinTouchTargetMobile - 8 : 30,
            child: Semantics(
              label: 'Позиція відтворення',
              value:
                  '${KobzarTrack.formatDuration(currentDur)} з ${KobzarTrack.formatDuration(_c.duration)}',
              child: Slider(
                value: currentMs,
                min: 0.0,
                max: totalMs,
                onChanged: (value) {
                  setState(() => _dragSeekMs = value);
                },
                onChangeEnd: (value) {
                  setState(() => _dragSeekMs = null);
                  _c.seek(Duration(milliseconds: value.round()));
                },
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                KobzarTrack.formatDuration(currentDur),
                style: KobzarTypography.sans(
                  size: 12,
                  weight: FontWeight.w500,
                  color: colors.textMuted,
                  tabular: true,
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () =>
                    setState(() => _showRemainingTime = !_showRemainingTime),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    _showRemainingTime
                        ? '-${KobzarTrack.formatDuration(remainingDur)}'
                        : KobzarTrack.formatDuration(_c.duration),
                    style: KobzarTypography.sans(
                      size: 12,
                      weight: FontWeight.w500,
                      color: colors.textMuted,
                      tabular: true,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTransportControls(BuildContext context, {required bool isMobile}) {
    final colors = context.kobzarColors;
    final btnSize = isMobile ? kMinTouchTargetMobile : 42.0;
    final playSize = isMobile ? 64.0 : 56.0;
    final repeatIcon = switch (_c.repeatMode) {
      RepeatMode.one => Icons.repeat_one_rounded,
      _ => Icons.repeat_rounded,
    };

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        SizedBox(
          width: btnSize,
          height: btnSize,
          child: IconButton(
            tooltip: _c.shuffleEnabled
                ? 'Вимкнути випадковий порядок (S)'
                : 'Увімкнути випадковий порядок (S)',
            onPressed: _c.toggleShuffle,
            icon: Icon(
              Icons.shuffle_rounded,
              size: 22,
              color: _c.shuffleEnabled
                  ? colors.accentPrimary
                  : colors.textSecondary,
            ),
          ),
        ),
        SizedBox(width: isMobile ? 8 : 6),
        SizedBox(
          width: btnSize,
          height: btnSize,
          child: IconButton(
            tooltip: 'Попередній трек',
            onPressed: _c.previousTrack,
            icon: Icon(
              Icons.skip_previous_rounded,
              size: isMobile ? 32 : 28,
              color: colors.textPrimary,
            ),
          ),
        ),
        SizedBox(width: isMobile ? 12 : 10),
        Semantics(
          button: true,
          label: _c.isPlaying ? 'Пауза' : 'Відтворити',
          child: Tooltip(
            message: _c.isPlaying ? 'Пауза (Space)' : 'Відтворити (Space)',
            child: Material(
              color: colors.accentPrimary,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _c.togglePlayPause,
                hoverColor: colors.accentPrimaryHover,
                child: SizedBox(
                  width: playSize,
                  height: playSize,
                  child: _c.isSynthesizing
                      ? Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.6,
                              color: colors.textOnAccent,
                            ),
                          ),
                        )
                      : Icon(
                          _c.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: isMobile ? 36 : 32,
                          color: colors.textOnAccent,
                        ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: isMobile ? 12 : 10),
        SizedBox(
          width: btnSize,
          height: btnSize,
          child: IconButton(
            tooltip: 'Наступний трек',
            onPressed: () => _c.nextTrack(autoPlay: _c.isPlaying),
            icon: Icon(
              Icons.skip_next_rounded,
              size: isMobile ? 32 : 28,
              color: colors.textPrimary,
            ),
          ),
        ),
        SizedBox(width: isMobile ? 8 : 6),
        SizedBox(
          width: btnSize,
          height: btnSize,
          child: IconButton(
            tooltip: 'Повтор: ${_c.repeatMode.label} (R)',
            onPressed: _c.cycleRepeatMode,
            icon: Icon(
              repeatIcon,
              size: 22,
              color: _c.repeatMode != RepeatMode.off
                  ? colors.accentPrimary
                  : colors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomUtilityRow(BuildContext context, {required bool isMobile}) {
    final colors = context.kobzarColors;
    final pct = (_c.volume * 100).round();
    final volIcon = _c.isMuted
        ? Icons.volume_off_rounded
        : (_c.volume < 0.5 ? Icons.volume_down_rounded : Icons.volume_up_rounded);

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: 160,
            maxWidth: isMobile ? 220 : 210,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: isMobile ? kMinTouchTargetMobile : 36,
                height: isMobile ? kMinTouchTargetMobile : 36,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: _c.isMuted ? 'Увімкнути звук (M)' : 'Вимкнути звук (M)',
                  onPressed: _c.toggleMute,
                  icon: Icon(volIcon, size: 20, color: colors.textSecondary),
                ),
              ),
              Expanded(
                child: Semantics(
                  label: 'Гучність',
                  value: '$pct відсотків',
                  child: Slider(
                    value: _c.volume,
                    onChanged: _c.setVolume,
                  ),
                ),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  '$pct%',
                  textAlign: TextAlign.end,
                  style: KobzarTypography.sans(
                    size: 12,
                    weight: FontWeight.w500,
                    color: colors.textMuted,
                    tabular: true,
                  ),
                ),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (!isMobile) ...<Widget>[
              Tooltip(
                message: _c.isFavorite(_c.currentTrack.id)
                    ? 'Прибрати з улюблених (L)'
                    : 'В улюблені (L)',
                child: IconButton(
                  onPressed: () => _c.toggleFavorite(_c.currentTrack.id),
                  icon: Icon(
                    _c.isFavorite(_c.currentTrack.id)
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 20,
                    color: _c.isFavorite(_c.currentTrack.id)
                        ? colors.kalynaRed
                        : colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            OutlinedButton.icon(
              onPressed: _c.currentTrack.isBuiltin && !_c.isExporting
                  ? _c.exportCurrentTrackWav
                  : null,
              icon: _c.isExporting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded, size: 18),
              label: Text(_c.isExporting ? 'Експорт…' : 'WAV'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMiniPlayer(BuildContext context) {
    final colors = context.kobzarColors;
    final track = _c.currentTrack;
    final progress = _c.duration.inMilliseconds > 0
        ? (_c.position.inMilliseconds / _c.duration.inMilliseconds)
            .clamp(0.0, 1.0)
        : 0.0;

    return GestureDetector(
      onHorizontalDragStart: (details) {
        final screenW = MediaQuery.sizeOf(context).width;
        final x = details.globalPosition.dx;
        // Ігноруємо бічні зони 24dp, щоб не конфліктувати з системним жестом «Назад» на Android
        if (x < 24 || x > screenW - 24) {
          _miniSwipeStartX = null;
          return;
        }
        _miniSwipeStartX = x;
        _miniSwipeDelta = 0.0;
      },
      onHorizontalDragUpdate: (details) {
        if (_miniSwipeStartX != null) {
          _miniSwipeDelta += details.delta.dx;
        }
      },
      onHorizontalDragEnd: (_) {
        if (_miniSwipeStartX == null) return;
        if (_miniSwipeDelta < -48) {
          HapticFeedback.selectionClick();
          _c.nextTrack(autoPlay: _c.isPlaying);
        } else if (_miniSwipeDelta > 48) {
          HapticFeedback.selectionClick();
          _c.previousTrack();
        }
        _miniSwipeStartX = null;
        _miniSwipeDelta = 0.0;
      },
      child: Material(
        color: colors.bgElevated,
        child: InkWell(
          onTap: () => setState(() => _mobileTab = 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              LinearProgressIndicator(
                value: progress,
                minHeight: 2.5,
                backgroundColor: colors.trackRail.withValues(alpha: 0.35),
                valueColor: AlwaysStoppedAnimation<Color>(colors.accentPrimary),
              ),
              Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: <Widget>[
                    KobzarCoverArt(
                      track: track,
                      size: 44,
                      borderRadius: 8,
                      showBorder: true,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KobzarTypography.sans(
                              size: 14,
                              weight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            '${track.artist} · ${KobzarTrack.formatDuration(_c.position)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KobzarTypography.sans(
                              size: 12,
                              weight: FontWeight.w400,
                              color: colors.textMuted,
                              tabular: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: kMinTouchTargetMobile,
                      height: kMinTouchTargetMobile,
                      child: IconButton(
                        tooltip: _c.isPlaying ? 'Пауза' : 'Відтворити',
                        onPressed: _c.togglePlayPause,
                        icon: Icon(
                          _c.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 28,
                          color: colors.accentPrimary,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: kMinTouchTargetMobile,
                      height: kMinTouchTargetMobile,
                      child: IconButton(
                        tooltip: 'Наступний трек',
                        onPressed: () => _c.nextTrack(autoPlay: _c.isPlaying),
                        icon: Icon(
                          Icons.skip_next_rounded,
                          size: 26,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: PLAYLIST
  // ---------------------------------------------------------------------------

  Widget _buildPlaylistTab(BuildContext context, {required bool isMobile}) {
    final colors = context.kobzarColors;
    final items = _c.filteredTracks;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Пошук за назвою, автором чи текстом…',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: colors.textMuted,
                    size: 20,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Очистити пошук',
                          onPressed: _clearSearch,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                        )
                      : (!isMobile
                          ? Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Center(
                                widthFactor: 1,
                                child: Text(
                                  _isMacOS ? '⌘F' : 'Ctrl+F',
                                  style: KobzarTypography.sans(
                                    size: 12,
                                    weight: FontWeight.w500,
                                    color: colors.textMuted,
                                    tabular: true,
                                  ),
                                ),
                              ),
                            )
                          : null),
                ),
              ),
            ),
            if (isMobile) ...<Widget>[
              const SizedBox(width: 8),
              SizedBox(
                width: kMinTouchTargetMobile,
                height: kMinTouchTargetMobile,
                child: IconButton.outlined(
                  tooltip: 'Додати аудіофайли',
                  onPressed: _c.importLocalFiles,
                  icon: const Icon(Icons.add_rounded, size: 22),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: LibraryFilter.values.map((filter) {
              final active = _c.filter == filter;
              final count = switch (filter) {
                LibraryFilter.all => _c.tracks.length,
                LibraryFilter.favorites => _c.favorites.length,
                LibraryFilter.builtin =>
                  _c.tracks.where((t) => t.isBuiltin).length,
                LibraryFilter.local =>
                  _c.tracks.where((t) => !t.isBuiltin).length,
              };
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  selected: active,
                  showCheckmark: false,
                  avatar: filter == LibraryFilter.favorites
                      ? Icon(
                          active
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 16,
                          color: active ? colors.kalynaRed : colors.textSecondary,
                        )
                      : null,
                  label: Text(
                    '${filter.label} ($count)',
                    style: KobzarTypography.sans(
                      size: 13,
                      weight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? colors.accentPrimary : colors.textSecondary,
                      tabular: true,
                    ),
                  ),
                  backgroundColor: colors.bgSurface,
                  selectedColor: colors.accentPrimarySoft,
                  side: BorderSide(
                    color: active ? colors.accentPrimary : colors.borderStrong,
                  ),
                  shape: const StadiumBorder(),
                  onSelected: (_) => _c.setFilter(filter),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 8),
        Divider(height: 1, color: colors.borderSubtle),
        Expanded(
          child: items.isEmpty
              ? _buildEmptyPlaylistState(context)
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final track = items[index];
                    final isActive = track.id == _c.currentTrack.id;
                    return KobzarTrackRow(
                      track: track,
                      isActive: isActive,
                      isPlaying: isActive && _c.isPlaying,
                      isFavorite: _c.isFavorite(track.id),
                      isMobile: isMobile,
                      onTap: () => _c.selectTrackById(track.id, autoPlay: true),
                      onToggleFavorite: () => _c.toggleFavorite(track.id),
                      onRemove: track.isBuiltin
                          ? null
                          : () => _c.removeLocalTrack(track.id),
                      onExportWav: track.isBuiltin
                          ? () async {
                              if (!isActive) {
                                await _c.selectTrackById(
                                  track.id,
                                  autoPlay: false,
                                );
                              }
                              await _c.exportCurrentTrackWav();
                            }
                          : null,
                      onPickCover: () => _c.pickCustomCoverForTrack(track.id),
                      onCycleCover: () => _c.cycleProceduralCover(track.id),
                      onResetCover: () => _c.resetTrackCover(track.id),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildEmptyPlaylistState(BuildContext context) {
    final colors = context.kobzarColors;
    final isFav = _c.filter == LibraryFilter.favorites &&
        _c.searchQuery.trim().isEmpty;
    final isLocal = _c.filter == LibraryFilter.local &&
        _c.searchQuery.trim().isEmpty;

    final title = isFav
        ? 'Немає улюблених треків'
        : (isLocal ? 'Локальних файлів ще немає' : 'Нічого не знайдено');
    final desc = isFav
        ? 'Натисніть серце біля будь-якої мелодії, щоб швидко повертатися до неї.'
        : (isLocal
            ? 'Додайте файли MP3, WAV, OGG або FLAC з вашого пристрою.'
            : 'Спробуйте змінити пошуковий запит або скинути фільтри.');

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                isFav
                    ? Icons.favorite_border_rounded
                    : (isLocal
                        ? Icons.library_music_outlined
                        : Icons.search_off_rounded),
                size: 48,
                color: colors.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: KobzarTypography.sans(
                  size: 17,
                  weight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                desc,
                textAlign: TextAlign.center,
                style: KobzarTypography.sans(
                  size: 14,
                  weight: FontWeight.w400,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              if (isLocal)
                FilledButton.icon(
                  onPressed: _c.importLocalFiles,
                  icon: const Icon(Icons.folder_open_rounded, size: 18),
                  label: const Text('Додати файли'),
                )
              else
                OutlinedButton(
                  onPressed: () {
                    _clearSearch();
                    _c.resetFilters();
                  },
                  child: Text(isFav ? 'Показати всі' : 'Скинути фільтри'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 2: LYRICS
  // ---------------------------------------------------------------------------

  Widget _buildLyricsTab(BuildContext context, {required bool isMobile}) {
    final colors = context.kobzarColors;
    final track = _c.currentTrack;
    final hasSynced = track.hasSyncedLyrics;
    final activeIdx = _c.activeLyricIndex;

    if (track.hasAnyLyrics) {
      _maybeAutoScrollLyrics(track.id, activeIdx);
    }

    final toolbar = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _InfoBadge(
          text: track.lyricsSource == LyricsSource.none
              ? 'Без тексту'
              : track.lyricsSource.label,
          color: colors.accentSecondarySoft,
          borderColor: colors.accentSecondary.withValues(alpha: 0.45),
          textColor: colors.isDark
              ? colors.accentSecondary
              : colors.accentSecondaryText,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: <Widget>[
            OutlinedButton.icon(
              onPressed: () => _showLyricsSearchDialog(context),
              icon: const Icon(Icons.travel_explore_rounded, size: 18),
              label: const Text('Знайти текст'),
            ),
            OutlinedButton.icon(
              onPressed: _c.importLyricsFile,
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Імпорт .LRC'),
            ),
          ],
        ),
      ],
    );

    if (!track.hasAnyLyrics) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          toolbar,
          const SizedBox(height: 12),
          Divider(height: 1, color: colors.borderSubtle),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.lyrics_outlined,
                        size: 48,
                        color: colors.textMuted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Для цього файлу немає тексту',
                        textAlign: TextAlign.center,
                        style: KobzarTypography.sans(
                          size: 17,
                          weight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Знайдіть синхронізований текст онлайн через LRCLIB або імпортуйте локальний файл .lrc чи .txt.',
                        textAlign: TextAlign.center,
                        style: KobzarTypography.sans(
                          size: 14,
                          weight: FontWeight.w400,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final lines = track.lyrics;
    final synced = track.syncedLyrics;
    final nonEmptyCount = lines.where((l) => l.trim().isNotEmpty).length;
    var nonEmptySeen = 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        toolbar,
        const SizedBox(height: 10),
        Divider(height: 1, color: colors.borderSubtle),
        const SizedBox(height: 8),
        Expanded(
          child: SingleChildScrollView(
            controller: _lyricsScrollController,
            padding: EdgeInsets.fromLTRB(4, 4, 4, isMobile ? 28 : 20),
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      track.title,
                      style: KobzarTypography.serif(
                        size: isMobile ? 20 : 22,
                        weight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasSynced
                          ? '${track.artist} · Синхронізовано'
                          : track.artist,
                      style: KobzarTypography.sans(
                        size: 13,
                        weight: FontWeight.w500,
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (hasSynced)
                      for (var i = 0; i < synced.length; i++)
                        Builder(
                          builder: (context) {
                            final item = synced[i];
                            final isCurrent = i == activeIdx;
                            final lineKey = _lyricLineKeys.putIfAbsent(
                              i,
                              () => GlobalKey(),
                            );
                            return InkWell(
                              key: lineKey,
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => _c.seek(item.timestamp),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: double.infinity,
                                margin: const EdgeInsets.symmetric(vertical: 2),
                                padding: EdgeInsets.fromLTRB(
                                  isCurrent ? 12 : 6,
                                  6,
                                  8,
                                  6,
                                ),
                                decoration: BoxDecoration(
                                  color: isCurrent
                                      ? colors.accentPrimarySoft.withValues(alpha: 0.45)
                                      : Colors.transparent,
                                  borderRadius: const BorderRadius.only(
                                    topRight: Radius.circular(8),
                                    bottomRight: Radius.circular(8),
                                  ),
                                  border: Border(
                                    left: BorderSide(
                                      color: isCurrent
                                          ? colors.accentPrimary
                                          : Colors.transparent,
                                      width: 3,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        item.text,
                                        style: KobzarTypography.serif(
                                          size: isCurrent
                                              ? (isMobile ? 19 : 21)
                                              : (isMobile ? 16 : 17),
                                          weight: isCurrent
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                          color: isCurrent
                                              ? colors.textPrimary
                                              : colors.textSecondary,
                                          height: 1.45,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      KobzarTrack.formatDuration(item.timestamp),
                                      style: KobzarTypography.sans(
                                        size: 12,
                                        weight: isCurrent
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: isCurrent
                                            ? colors.accentPrimary
                                            : colors.textMuted,
                                        tabular: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        )
                    else
                      for (var i = 0; i < lines.length; i++)
                        Builder(
                          builder: (context) {
                            final line = lines[i];
                            if (line.trim().isEmpty) {
                              return const SizedBox(height: 14);
                            }
                            final lineOrdinal = nonEmptySeen++;
                            final isCurrent = i == activeIdx;
                            final lineKey = _lyricLineKeys.putIfAbsent(
                              i,
                              () => GlobalKey(),
                            );
                            return InkWell(
                              key: lineKey,
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                if (_c.duration.inMilliseconds > 0 &&
                                    nonEmptyCount > 0) {
                                  final ms = (_c.duration.inMilliseconds *
                                          (lineOrdinal / nonEmptyCount))
                                      .round();
                                  _c.seek(Duration(milliseconds: ms));
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: double.infinity,
                                margin: const EdgeInsets.symmetric(vertical: 2),
                                padding: EdgeInsets.fromLTRB(
                                  isCurrent ? 12 : 4,
                                  4,
                                  8,
                                  4,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    left: BorderSide(
                                      color: isCurrent
                                          ? colors.accentPrimary
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  line,
                                  style: KobzarTypography.serif(
                                    size: isCurrent
                                        ? (isMobile ? 19 : 21)
                                        : (isMobile ? 16 : 17),
                                    weight: isCurrent
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: isCurrent
                                        ? colors.textPrimary
                                        : colors.textSecondary,
                                    height: 1.48,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 3: SOUND, TIMBRE CARDS, CALIBRATION EQ & TELEMETRY
  // ---------------------------------------------------------------------------

  Widget _buildSoundTab(BuildContext context, {required bool isMobile}) {
    final colors = context.kobzarColors;
    final eq = _c.eq;
    final synth = _c.currentSynth;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final useHorizontalEq = isMobile && textScale >= 1.5;
    final timbreChanged = _c.lastTimbreChangeLabel;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(2, 4, 2, isMobile ? 24 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 1. Картки тембрів із міні-ілюстрацією хвилі, шкалами та прев'ю
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              _SectionHeader(
                title: 'Тембр інструмента',
                subtitle: _c.timbre.description,
              ),
              if (timbreChanged != null)
                Semantics(
                  liveRegion: true,
                  child: _InfoBadge(
                    text: 'Тембр змінено: $timbreChanged',
                    color: colors.accentPrimarySoft,
                    borderColor: colors.accentPrimary,
                    textColor: colors.accentPrimary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackCards = constraints.maxWidth < 500 || textScale >= 1.4;
              if (stackCards) {
                return Column(
                  children: <Widget>[
                    for (var i = 0; i < TimbreType.values.length; i++) ...<Widget>[
                      _TimbreCard(
                        timbre: TimbreType.values[i],
                        active: _c.timbre == TimbreType.values[i],
                        onSelect: () => _c.setTimbre(TimbreType.values[i]),
                        onPreview: () =>
                            _c.playTimbrePreview(TimbreType.values[i]),
                      ),
                      if (i < TimbreType.values.length - 1)
                        const SizedBox(height: 8),
                    ],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (var i = 0; i < TimbreType.values.length; i++) ...<Widget>[
                    Expanded(
                      child: _TimbreCard(
                        timbre: TimbreType.values[i],
                        active: _c.timbre == TimbreType.values[i],
                        onSelect: () => _c.setTimbre(TimbreType.values[i]),
                        onPreview: () =>
                            _c.playTimbrePreview(TimbreType.values[i]),
                      ),
                    ),
                    if (i < TimbreType.values.length - 1)
                      const SizedBox(width: 8),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Divider(height: 1, color: colors.borderSubtle),
          const SizedBox(height: 16),

          // 2. Калібрування EQ (крива АЧХ + A/B байпас + телеметрія)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              const _SectionHeader(
                title: 'Еквалайзер і калібрування',
                subtitle: 'Biquad-фільтри 20 Гц – 20 кГц (−12…+12 дБ)',
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  FilterChip(
                    selected: eq.bypassEq,
                    showCheckmark: false,
                    avatar: Icon(
                      eq.bypassEq
                          ? Icons.hearing_disabled_rounded
                          : Icons.compare_arrows_rounded,
                      size: 16,
                      color: eq.bypassEq
                          ? colors.accentSecondaryText
                          : colors.textSecondary,
                    ),
                    label: Text(
                      'Обхід EQ (A/B)',
                      style: KobzarTypography.sans(
                        size: 13,
                        weight: eq.bypassEq ? FontWeight.w600 : FontWeight.w500,
                        color: eq.bypassEq
                            ? colors.accentSecondaryText
                            : colors.textSecondary,
                      ),
                    ),
                    backgroundColor: colors.bgSurface,
                    selectedColor: colors.accentSecondarySoft,
                    side: BorderSide(
                      color: eq.bypassEq
                          ? colors.accentSecondary
                          : colors.borderStrong,
                    ),
                    shape: const StadiumBorder(),
                    onSelected: (_) => _c.toggleEqBypass(),
                  ),
                  OutlinedButton.icon(
                    onPressed: eq.isFlat &&
                            !eq.bypassEq &&
                            (eq.reverbMix - 0.25).abs() < 0.01
                        ? null
                        : _c.resetEq,
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('Скинути'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Жива аналітична крива АЧХ
          EqCalibrationCurve(
            eq: eq,
            height: isMobile ? 136 : 154,
          ),
          const SizedBox(height: 10),

          // Компактна картка «Телеметрія / Калібрування»
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.bgSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colors.isDark
                    ? colors.borderSubtle
                    : colors.borderStrong.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    Text(
                      'Телеметрія / Калібрування',
                      style: KobzarTypography.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (synth != null)
                      _InfoBadge(
                        text: synth.limiterEngaged
                            ? "М'яке обмеження"
                            : 'Чистий сигнал',
                        color: synth.limiterEngaged
                            ? colors.warningBg
                            : colors.successBg,
                        borderColor: synth.limiterEngaged
                            ? colors.warning
                            : colors.success,
                        textColor: synth.limiterEngaged
                            ? colors.warning
                            : colors.success,
                      )
                    else
                      Text(
                        'Для локального файлу',
                        style: KobzarTypography.sans(
                          size: 12,
                          weight: FontWeight.w400,
                          color: colors.textMuted,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 18,
                  runSpacing: 8,
                  children: <Widget>[
                    _DetailItem(
                      label: 'Пік dBFS',
                      value: synth != null
                          ? '${synth.peakDbfs.toStringAsFixed(1)} дБ'
                          : '—',
                    ),
                    _DetailItem(
                      label: 'RMS dBFS',
                      value: synth != null
                          ? '${synth.rmsDbfs.toStringAsFixed(1)} дБ'
                          : '—',
                    ),
                    _DetailItem(
                      label: 'Крест-фактор',
                      value: synth != null
                          ? '${synth.crestFactorDb.toStringAsFixed(1)} дБ'
                          : '—',
                    ),
                    _DetailItem(
                      label: 'Запас до кліпінгу',
                      value: synth != null
                          ? '${synth.headroomDb.toStringAsFixed(1)} дБ'
                          : '—',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 5 пресетів
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kEqPresets.map((preset) {
              final active = eq.presetId == preset.id;
              return ChoiceChip(
                selected: active,
                showCheckmark: false,
                label: Text(
                  preset.label,
                  style: KobzarTypography.sans(
                    size: 13,
                    weight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active ? colors.accentPrimary : colors.textSecondary,
                  ),
                ),
                backgroundColor: colors.bgSurface,
                selectedColor: colors.accentPrimarySoft,
                side: BorderSide(
                  color: active ? colors.accentPrimary : colors.borderStrong,
                ),
                shape: const StadiumBorder(),
                onSelected: (_) => _c.applyEqPreset(preset),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.bgSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.isDark
                    ? colors.borderSubtle
                    : colors.borderStrong.withValues(alpha: 0.45),
              ),
            ),
            child: Opacity(
              opacity: eq.bypassEq ? 0.65 : 1.0,
              child: useHorizontalEq
                  ? Column(
                      children: <Widget>[
                        _HorizontalEqSlider(
                          label: 'Баси · 120 Гц',
                          valueDb: eq.lowDb,
                          onChanged: (v) => _c.updateEq(lowDb: v),
                        ),
                        const SizedBox(height: 8),
                        _HorizontalEqSlider(
                          label: 'Середина · 1 кГц',
                          valueDb: eq.midDb,
                          onChanged: (v) => _c.updateEq(midDb: v),
                        ),
                        const SizedBox(height: 8),
                        _HorizontalEqSlider(
                          label: 'Високі · 6 кГц',
                          valueDb: eq.highDb,
                          onChanged: (v) => _c.updateEq(highDb: v),
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: _VerticalEqBand(
                            title: 'Баси',
                            freq: '120 Гц',
                            valueDb: eq.lowDb,
                            onChanged: (v) => _c.updateEq(lowDb: v),
                          ),
                        ),
                        Expanded(
                          child: _VerticalEqBand(
                            title: 'Середина',
                            freq: '1 кГц',
                            valueDb: eq.midDb,
                            onChanged: (v) => _c.updateEq(midDb: v),
                          ),
                        ),
                        Expanded(
                          child: _VerticalEqBand(
                            title: 'Високі',
                            freq: '6 кГц',
                            valueDb: eq.highDb,
                            onChanged: (v) => _c.updateEq(highDb: v),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),

          // 3. Реверберація / Луна
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            decoration: BoxDecoration(
              color: colors.bgSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.isDark
                    ? colors.borderSubtle
                    : colors.borderStrong.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'Реверберація / Луна',
                        style: KobzarTypography.sans(
                          size: 14,
                          weight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${(eq.reverbMix * 100).round()}%',
                      style: KobzarTypography.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: colors.accentSecondaryText,
                        tabular: true,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: eq.reverbMix,
                  min: 0.0,
                  max: 1.0,
                  divisions: 20,
                  label: '${(eq.reverbMix * 100).round()}%',
                  onChanged: (v) => _c.updateEq(reverbMix: v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 4. Деталі аудіо та експорт
          const _SectionHeader(
            title: 'Деталі аудіо',
            subtitle: 'Параметри поточного сигналу',
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.bgSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.isDark
                    ? colors.borderSubtle
                    : colors.borderStrong.withValues(alpha: 0.45),
              ),
            ),
            child: Wrap(
              spacing: 20,
              runSpacing: 12,
              children: <Widget>[
                _DetailItem(
                  label: 'Формат',
                  value: _c.currentTrack.isBuiltin
                      ? '44.1 kHz · 16-bit · Stereo WAV'
                      : _c.currentTrack.formatLabel,
                ),
                if (_c.currentTrack.bpm != null)
                  _DetailItem(
                    label: 'Темп',
                    value:
                        '${_c.currentTrack.bpm} BPM (${_c.currentTrack.timeSignature ?? ''})',
                  ),
                if (_c.currentTrack.musicalKey != null)
                  _DetailItem(
                    label: 'Тональність',
                    value: _c.currentTrack.musicalKey!,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_c.currentTrack.isBuiltin)
            FilledButton.icon(
              onPressed: _c.isExporting ? null : _c.exportCurrentTrackWav,
              icon: _c.isExporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded, size: 20),
              label: Text(
                _c.isExporting
                    ? 'Підготовка WAV…'
                    : 'Експортувати поточний трек у .WAV',
              ),
            ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SMALL HELPER WIDGETS
// -----------------------------------------------------------------------------

class _KobzarLogoMark extends StatelessWidget {
  const _KobzarLogoMark({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(24, 24),
      painter: _LyrePainter(color),
    );
  }
}

class _LyrePainter extends CustomPainter {
  const _LyrePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final body = Path()
      ..moveTo(size.width * 0.22, size.height * 0.24)
      ..quadraticBezierTo(
        size.width * 0.14,
        size.height * 0.80,
        size.width * 0.50,
        size.height * 0.88,
      )
      ..quadraticBezierTo(
        size.width * 0.86,
        size.height * 0.80,
        size.width * 0.78,
        size.height * 0.24,
      );
    canvas.drawPath(body, stroke);
    canvas.drawLine(
      Offset(size.width * 0.20, size.height * 0.24),
      Offset(size.width * 0.80, size.height * 0.24),
      stroke,
    );

    final stringPaint = Paint()
      ..color = color
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (final x in <double>[0.38, 0.50, 0.62]) {
      canvas.drawLine(
        Offset(size.width * x, size.height * 0.26),
        Offset(size.width * x, size.height * 0.78),
        stringPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LyrePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SynthesizingPill extends StatelessWidget {
  const _SynthesizingPill({required this.colors, this.compact = false});

  final KobzarColors colors;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10, vertical: 4),
      decoration: BoxDecoration(
        color: colors.accentSecondarySoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.accentSecondary.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colors.accentSecondaryText,
            ),
          ),
          if (!compact) ...<Widget>[
            const SizedBox(width: 8),
            Text(
              'Підготовка звуку…',
              style: KobzarTypography.sans(
                size: 12,
                weight: FontWeight.w500,
                color: colors.accentSecondaryText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AlbumArtwork extends StatelessWidget {
  const _AlbumArtwork({
    required this.track,
    required this.size,
    required this.borderRadius,
    required this.isPlaying,
    this.onPickCover,
    this.onCycleCover,
    this.onResetCover,
  });

  final KobzarTrack track;
  final double size;
  final double borderRadius;
  final bool isPlaying;
  final VoidCallback? onPickCover;
  final VoidCallback? onCycleCover;
  final VoidCallback? onResetCover;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final targetScale = isPlaying && !disableAnim ? 1.03 : 1.0;

    return AnimatedScale(
      scale: targetScale,
      duration: disableAnim ? Duration.zero : const Duration(milliseconds: 340),
      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(
            color: colors.isDark
                ? colors.borderStrong.withValues(alpha: 0.45)
                : colors.borderSubtle,
            width: 0.9,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(
                alpha: colors.isDark
                    ? (isPlaying ? 0.28 : 0.18)
                    : (isPlaying ? 0.12 : 0.08),
              ),
              offset: Offset(0, isPlaying ? 12 : 8),
              blurRadius: isPlaying ? 30 : 22,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius - 0.9),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              AnimatedSwitcher(
                duration: disableAnim
                    ? Duration.zero
                    : const Duration(milliseconds: 280),
                child: KobzarCoverArt(
                  key: ValueKey<String>(
                    '${track.id}_${track.customCoverPath ?? ''}_${track.customCoverBytes?.length ?? 0}_${track.coverSeed}_${track.coverStyle?.id ?? 'auto'}',
                  ),
                  track: track,
                  size: size,
                  borderRadius: borderRadius - 0.9,
                  showBorder: false,
                ),
              ),
              if (!track.isBuiltin &&
                  (onPickCover != null || onCycleCover != null))
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Material(
                    color: const Color(0xFF0B0F19).withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(999),
                    child: PopupMenuButton<String>(
                      tooltip: 'Змінити обкладинку',
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: Colors.white,
                      ),
                      onSelected: (action) {
                        switch (action) {
                          case 'pick':
                            onPickCover?.call();
                          case 'regen':
                            onCycleCover?.call();
                          case 'reset':
                            onResetCover?.call();
                        }
                      },
                      itemBuilder: (_) => <PopupMenuEntry<String>>[
                        if (onPickCover != null)
                          const PopupMenuItem<String>(
                            value: 'pick',
                            child: Text('Вибрати зображення…'),
                          ),
                        if (onCycleCover != null)
                          const PopupMenuItem<String>(
                            value: 'regen',
                            child: Text('Згенерувати іншу'),
                          ),
                        if (onResetCover != null)
                          const PopupMenuItem<String>(
                            value: 'reset',
                            child: Text('Скинути'),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
    required this.text,
    required this.color,
    required this.borderColor,
    required this.textColor,
    this.tabular = false,
  });

  final String text;
  final Color color;
  final Color borderColor;
  final Color textColor;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        text,
        style: KobzarTypography.sans(
          size: 12,
          weight: FontWeight.w500,
          color: textColor,
          tabular: tabular,
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          title,
          style: KobzarTypography.sans(
            size: 15,
            weight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: KobzarTypography.sans(
            size: 12,
            weight: FontWeight.w400,
            color: colors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _VerticalEqBand extends StatelessWidget {
  const _VerticalEqBand({
    required this.title,
    required this.freq,
    required this.valueDb,
    required this.onChanged,
  });

  final String title;
  final String freq;
  final double valueDb;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    final formatted = valueDb >= 0.05
        ? '+${valueDb.toStringAsFixed(1)} дБ'
        : '${valueDb.toStringAsFixed(1)} дБ';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          formatted,
          style: KobzarTypography.sans(
            size: 12,
            weight: FontWeight.w600,
            color: valueDb.abs() < 0.05
                ? colors.textMuted
                : colors.accentSecondaryText,
            tabular: true,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 140,
          child: RotatedBox(
            quarterTurns: 3,
            child: Semantics(
              label: '$title $freq',
              value: formatted,
              child: Slider(
                value: valueDb,
                min: -12.0,
                max: 12.0,
                divisions: 48,
                onChanged: onChanged,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KobzarTypography.sans(
            size: 13,
            weight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        Text(
          freq,
          textAlign: TextAlign.center,
          style: KobzarTypography.sans(
            size: 12,
            weight: FontWeight.w500,
            color: colors.textMuted,
            tabular: true,
          ),
        ),
      ],
    );
  }
}

class _HorizontalEqSlider extends StatelessWidget {
  const _HorizontalEqSlider({
    required this.label,
    required this.valueDb,
    required this.onChanged,
  });

  final String label;
  final double valueDb;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    final formatted = valueDb >= 0.05
        ? '+${valueDb.toStringAsFixed(1)} дБ'
        : '${valueDb.toStringAsFixed(1)} дБ';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: <Widget>[
            Text(
              label,
              style: KobzarTypography.sans(
                size: 13,
                weight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            Text(
              formatted,
              style: KobzarTypography.sans(
                size: 12,
                weight: FontWeight.w600,
                color: colors.accentSecondaryText,
                tabular: true,
              ),
            ),
          ],
        ),
        Slider(
          value: valueDb,
          min: -12.0,
          max: 12.0,
          divisions: 48,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _DetailItem extends StatelessWidget {
  const _DetailItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: KobzarTypography.sans(
            size: 12,
            weight: FontWeight.w500,
            color: colors.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: KobzarTypography.sans(
            size: 13,
            weight: FontWeight.w600,
            color: colors.textPrimary,
            tabular: true,
          ),
        ),
      ],
    );
  }
}

class _TimbreCard extends StatelessWidget {
  const _TimbreCard({
    required this.timbre,
    required this.active,
    required this.onSelect,
    required this.onPreview,
  });

  final TimbreType timbre;
  final bool active;
  final VoidCallback onSelect;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    final bg = active ? colors.accentPrimarySoft : colors.bgSurface;
    final border = active
        ? colors.accentPrimary
        : (colors.isDark
            ? colors.borderSubtle
            : colors.borderStrong.withValues(alpha: 0.55));

    return Semantics(
      button: true,
      selected: active,
      label: '${timbre.label}. ${timbre.description}',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onSelect,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border, width: active ? 1.4 : 1.0),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        timbre.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KobzarTypography.sans(
                          size: 14,
                          weight: FontWeight.w700,
                          color: active
                              ? colors.accentPrimary
                              : colors.textPrimary,
                        ),
                      ),
                    ),
                    if (active)
                      Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: colors.accentPrimary,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TimbreEnvelopePreview(
                  timbre: timbre,
                  active: active,
                  width: double.infinity,
                  height: 30,
                ),
                const SizedBox(height: 8),
                Text(
                  timbre.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KobzarTypography.sans(
                    size: 12,
                    weight: FontWeight.w400,
                    color: colors.textSecondary,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 10),
                _TraitBar(label: 'Атака', value: timbre.attackLevel, active: active),
                const SizedBox(height: 4),
                _TraitBar(
                  label: 'Яскравість',
                  value: timbre.brightnessLevel,
                  active: active,
                ),
                const SizedBox(height: 4),
                _TraitBar(
                  label: 'Сустейн',
                  value: timbre.sustainLevel,
                  active: active,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                  ),
                  onPressed: onPreview,
                  icon: const Icon(Icons.volume_up_rounded, size: 16),
                  label: const Text('Послухати'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TraitBar extends StatelessWidget {
  const _TraitBar({
    required this.label,
    required this.value,
    required this.active,
  });

  final String label;
  final double value;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    return Row(
      children: <Widget>[
        SizedBox(
          width: 72,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KobzarTypography.sans(
              size: 11,
              weight: FontWeight.w500,
              color: colors.textMuted,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0),
              minHeight: 4,
              backgroundColor: colors.trackRail.withValues(alpha: 0.30),
              valueColor: AlwaysStoppedAnimation<Color>(
                active ? colors.accentPrimary : colors.accentSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LyricsSearchDialog extends StatefulWidget {
  const _LyricsSearchDialog({
    required this.controller,
    required this.initialQuery,
  });

  final PlayerController controller;
  final String initialQuery;

  @override
  State<_LyricsSearchDialog> createState() => _LyricsSearchDialogState();
}

class _LyricsSearchDialogState extends State<_LyricsSearchDialog> {
  late final TextEditingController _queryController;
  bool _loading = false;
  String? _error;
  List<LrcLibSearchResult>? _results;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final q = _queryController.text.trim();
    if (q.isEmpty) {
      setState(() => _error = 'Введіть назву пісні або виконавця.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.controller.searchOnlineLyrics(q);
      if (!mounted) return;
      setState(() {
        _results = list;
        _loading = false;
      });
    } on LyricsServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Не вдалося виконати пошук текстів. Перевірте мережу.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;

    return AlertDialog(
      title: const Text('Пошук тексту (LRCLIB)'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextField(
                controller: _queryController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _runSearch(),
                decoration: InputDecoration(
                  hintText: 'Назва пісні або виконавець…',
                  suffixIcon: IconButton(
                    tooltip: 'Шукати',
                    onPressed: _loading ? null : _runSearch,
                    icon: const Icon(Icons.search_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.errorBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.kalynaRed),
                  ),
                  child: Text(
                    _error!,
                    style: KobzarTypography.sans(
                      size: 13,
                      weight: FontWeight.w500,
                      color: colors.textPrimary,
                    ),
                  ),
                )
              else if (_results != null && _results!.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'За цим запитом текстів не знайдено. Спробуйте уточнити назву або імпортувати .LRC файл.',
                    textAlign: TextAlign.center,
                    style: KobzarTypography.sans(
                      size: 13,
                      weight: FontWeight.w400,
                      color: colors.textSecondary,
                    ),
                  ),
                )
              else if (_results != null)
                Column(
                  children: _results!.take(12).map((item) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: colors.bgSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.borderSubtle),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          final nav = Navigator.of(context);
                          await widget.controller.applyOnlineLyrics(item);
                          if (nav.canPop()) nav.pop();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                item.trackName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KobzarTypography.sans(
                                  size: 14,
                                  weight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.albumName != null && item.albumName!.isNotEmpty
                                    ? '${item.artistName} · ${item.albumName}'
                                    : item.artistName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KobzarTypography.sans(
                                  size: 12,
                                  weight: FontWeight.w400,
                                  color: colors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: <Widget>[
                                  _InfoBadge(
                                    text: item.hasSynced
                                        ? 'Синхронізований'
                                        : 'Звичайний',
                                    color: item.hasSynced
                                        ? colors.accentPrimarySoft
                                        : colors.bgElevated,
                                    borderColor: item.hasSynced
                                        ? colors.accentPrimary
                                        : colors.borderStrong,
                                    textColor: item.hasSynced
                                        ? colors.accentPrimary
                                        : colors.textSecondary,
                                  ),
                                  _InfoBadge(
                                    text: item.durationLabel,
                                    color: colors.bgElevated,
                                    borderColor: colors.borderSubtle,
                                    textColor: colors.textMuted,
                                    tabular: true,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Закрити'),
        ),
        FilledButton.icon(
          onPressed: _loading ? null : _runSearch,
          icon: const Icon(Icons.search_rounded, size: 18),
          label: const Text('Шукати'),
        ),
      ],
    );
  }
}
