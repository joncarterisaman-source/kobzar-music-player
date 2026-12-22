import 'package:material_ui/material_ui.dart';

import '../models/track.dart';
import '../theme/kobzar_theme.dart';

/// Плаский рядок треку з міні-еквалайзером, підтримкою улюблених і `TextScaler 2.0×`.
class KobzarTrackRow extends StatelessWidget {
  const KobzarTrackRow({
    super.key,
    required this.track,
    required this.isActive,
    required this.isPlaying,
    required this.isFavorite,
    required this.isMobile,
    required this.onTap,
    required this.onToggleFavorite,
    this.onRemove,
    this.onExportWav,
  });

  final KobzarTrack track;
  final bool isActive;
  final bool isPlaying;
  final bool isFavorite;
  final bool isMobile;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final VoidCallback? onRemove;
  final VoidCallback? onExportWav;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final compactScale = textScale >= 1.45;
    final touchSize = isMobile ? kMinTouchTargetMobile : 36.0;
    final durationLabel =
        track.duration > Duration.zero ? KobzarTrack.formatDuration(track.duration) : '--:--';

    final rowBg = isActive ? colors.bgActiveRow : Colors.transparent;
    final subtitleText = track.isBuiltin
        ? '${track.artist} · ${track.musicalKey ?? ''}'
        : track.formatLabel;

    final semanticsText =
        '${track.title}, ${track.artist}, $durationLabel${isActive ? ', активний трек' : ''}${isFavorite ? ', улюблений' : ''}';

    return Semantics(
      button: true,
      selected: isActive,
      label: semanticsText,
      child: Material(
        color: rowBg,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.bgHover,
          splashColor: colors.accentPrimary.withValues(alpha: 0.12),
          child: Container(
            constraints: BoxConstraints(minHeight: isMobile ? 68 : 60),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: colors.borderSubtle, width: 1),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 3,
                    color: isActive ? colors.accentPrimary : Colors.transparent,
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 10 : 12,
                        vertical: 8,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          _TrackThumbnail(
                            coverAsset: track.coverAsset,
                            isActive: isActive,
                            isPlaying: isPlaying,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  track.title,
                                  maxLines: compactScale ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KobzarTypography.sans(
                                    size: 14,
                                    weight: isActive
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isActive
                                        ? colors.textPrimary
                                        : colors.textPrimary,
                                    height: 1.3,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  compactScale
                                      ? '$subtitleText · $durationLabel'
                                      : subtitleText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KobzarTypography.sans(
                                    size: 13,
                                    weight: FontWeight.w400,
                                    color: colors.textSecondary,
                                    height: 1.25,
                                    tabular: compactScale,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!compactScale) ...<Widget>[
                            const SizedBox(width: 8),
                            Text(
                              durationLabel,
                              style: KobzarTypography.sans(
                                size: 12,
                                weight: FontWeight.w500,
                                color: isActive
                                    ? colors.textPrimary
                                    : colors.textMuted,
                                tabular: true,
                              ),
                            ),
                            const SizedBox(width: 4),
                            SizedBox(
                              width: touchSize,
                              height: touchSize,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                tooltip: isFavorite
                                    ? 'Прибрати з улюблених'
                                    : 'Додати в улюблені',
                                onPressed: onToggleFavorite,
                                icon: Icon(
                                  isFavorite
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 20,
                                  color: isFavorite
                                      ? colors.kalynaRed
                                      : colors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                          SizedBox(
                            width: touchSize,
                            height: touchSize,
                            child: PopupMenuButton<String>(
                              padding: EdgeInsets.zero,
                              tooltip: 'Дії з треком',
                              icon: Icon(
                                Icons.more_vert_rounded,
                                size: 20,
                                color: colors.textSecondary,
                              ),
                              onSelected: (action) {
                                switch (action) {
                                  case 'play':
                                    onTap();
                                  case 'fav':
                                    onToggleFavorite();
                                  case 'export':
                                    onExportWav?.call();
                                  case 'remove':
                                    onRemove?.call();
                                }
                              },
                              itemBuilder: (context) => <PopupMenuEntry<String>>[
                                const PopupMenuItem<String>(
                                  value: 'play',
                                  child: Row(
                                    children: <Widget>[
                                      Icon(Icons.play_arrow_rounded, size: 18),
                                      SizedBox(width: 10),
                                      Text('Відтворити'),
                                    ],
                                  ),
                                ),
                                PopupMenuItem<String>(
                                  value: 'fav',
                                  child: Row(
                                    children: <Widget>[
                                      Icon(
                                        isFavorite
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        size: 18,
                                        color: isFavorite
                                            ? colors.kalynaRed
                                            : null,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        isFavorite
                                            ? 'Прибрати з улюблених'
                                            : 'В улюблені',
                                      ),
                                    ],
                                  ),
                                ),
                                if (track.isBuiltin && onExportWav != null)
                                  const PopupMenuItem<String>(
                                    value: 'export',
                                    child: Row(
                                      children: <Widget>[
                                        Icon(Icons.download_rounded, size: 18),
                                        SizedBox(width: 10),
                                        Text('Зберегти як WAV'),
                                      ],
                                    ),
                                  ),
                                if (!track.isBuiltin && onRemove != null)
                                  PopupMenuItem<String>(
                                    value: 'remove',
                                    child: Row(
                                      children: <Widget>[
                                        Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: colors.kalynaRed,
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          'Прибрати зі списку',
                                          style: TextStyle(
                                            color: colors.kalynaRed,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackThumbnail extends StatelessWidget {
  const _TrackThumbnail({
    required this.coverAsset,
    required this.isActive,
    required this.isPlaying,
  });

  final String? coverAsset;
  final bool isActive;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (coverAsset != null)
              Image.asset(
                coverAsset!,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, _, _) => _FallbackCover(colors: colors),
              )
            else
              _FallbackCover(colors: colors),
            if (isActive)
              Container(
                color: const Color(0xFF0B0F19).withValues(alpha: 0.56),
                alignment: Alignment.center,
                child: MiniEqualizer(
                  isPlaying: isPlaying,
                  color: colors.isDark ? colors.accentPrimary : Colors.white,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FallbackCover extends StatelessWidget {
  const _FallbackCover({required this.colors});

  final KobzarColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: colors.bgElevated,
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note_rounded,
        size: 20,
        color: colors.textMuted,
      ),
    );
  }
}

/// Трьохсмуговий міні-еквалайзер (анімується лише коли грає і дозволено рух).
class MiniEqualizer extends StatefulWidget {
  const MiniEqualizer({
    super.key,
    required this.isPlaying,
    required this.color,
  });

  final bool isPlaying;
  final Color color;

  @override
  State<MiniEqualizer> createState() => _MiniEqualizerState();
}

class _MiniEqualizerState extends State<MiniEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant MiniEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final disabled = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (widget.isPlaying && !disabled) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final heights = widget.isPlaying
              ? <double>[
                  0.32 + 0.62 * t,
                  0.92 - 0.56 * t,
                  0.42 + 0.50 * ((t + 0.45) % 1.0),
                ]
              : const <double>[0.35, 0.70, 0.45];

          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List<Widget>.generate(3, (i) {
              return Container(
                width: 3,
                height: 16 * heights[i],
                margin: EdgeInsets.only(right: i < 2 ? 2 : 0),
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}
