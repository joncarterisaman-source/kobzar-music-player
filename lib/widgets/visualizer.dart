import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/dsp_engine.dart';
import '../models/track.dart';
import '../theme/kobzar_theme.dart';

/// Плавний адаптивний візуалізатор `CustomPainter` у `RepaintBoundary`.
class KobzarVisualizer extends StatefulWidget {
  const KobzarVisualizer({
    super.key,
    required this.mode,
    required this.onModeChanged,
    required this.isPlaying,
    required this.position,
    required this.synthResult,
    required this.isMobile,
    this.height = 92,
  });

  final VisualizerMode mode;
  final ValueChanged<VisualizerMode> onModeChanged;
  final bool isPlaying;
  final Duration position;
  final SynthResult? synthResult;
  final bool isMobile;
  final double height;

  @override
  State<KobzarVisualizer> createState() => _KobzarVisualizerState();
}

class _KobzarVisualizerState extends State<KobzarVisualizer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const int _maxBars = 32;
  static const int _wavePoints = 32;

  late final Ticker _ticker;
  final Float64List _bars = Float64List(_maxBars);
  final Float64List _peaks = Float64List(_maxBars);
  final Float64List _wave = Float64List(_wavePoints);
  double _animClock = 0.0;
  Duration _lastTick = Duration.zero;
  bool _appPaused = false;
  int _repaintCounter = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick);
    _syncStaticFrame();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateTickerState();
  }

  @override
  void didUpdateWidget(covariant KobzarVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.synthResult != widget.synthResult ||
        oldWidget.position != widget.position ||
        oldWidget.isPlaying != widget.isPlaying) {
      if (!widget.isPlaying) {
        _syncStaticFrame();
      }
      _updateTickerState();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appPaused = state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached;
    _updateTickerState();
  }

  bool get _animationsDisabled =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  void _updateTickerState() {
    final shouldRun = widget.isPlaying && !_animationsDisabled && !_appPaused;
    if (shouldRun && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _settleToRest();
      if (mounted) {
        setState(() => _repaintCounter++);
      }
    }
  }

  void _settleToRest() {
    final synth = widget.synthResult;
    if (synth != null && synth.spectrumFrames.isNotEmpty) {
      _syncStaticFrame();
      return;
    }
    for (var i = 0; i < _maxBars; i++) {
      _bars[i] = 0.08 + 0.05 * math.sin(i * 0.55).abs();
      _peaks[i] = _bars[i];
    }
    for (var i = 0; i < _wavePoints; i++) {
      _wave[i] = 0.0;
    }
  }

  void _syncStaticFrame() {
    final synth = widget.synthResult;
    if (synth == null || synth.spectrumFrames.isEmpty) {
      for (var i = 0; i < _maxBars; i++) {
        _bars[i] = 0.09 + 0.06 * math.sin(i * 0.48).abs();
        _peaks[i] = _bars[i];
      }
      for (var i = 0; i < _wavePoints; i++) {
        _wave[i] = 0.0;
      }
      return;
    }
    final frameIdx = (widget.position.inMilliseconds ~/ synth.frameDurationMs)
        .clamp(0, synth.spectrumFrames.length - 1);
    final sp = synth.spectrumFrames[frameIdx];
    final wf = synth.waveformFrames[frameIdx];

    for (var i = 0; i < _maxBars; i++) {
      final srcIdx = (i * (sp.length - 1) / (_maxBars - 1)).round();
      final val = sp[srcIdx].clamp(0.06, 1.0);
      _bars[i] = widget.isPlaying ? val : val * 0.35 + 0.05;
      _peaks[i] = _bars[i];
    }
    for (var i = 0; i < _wavePoints; i++) {
      final val = wf[i].clamp(-1.0, 1.0);
      _wave[i] = widget.isPlaying ? val : val * 0.22;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastTick = elapsed;
    _animClock += dt;

    final synth = widget.synthResult;
    if (synth != null && synth.spectrumFrames.isNotEmpty) {
      final frameIdx = (widget.position.inMilliseconds ~/ synth.frameDurationMs)
          .clamp(0, synth.spectrumFrames.length - 1);
      final sp = synth.spectrumFrames[frameIdx];
      final wf = synth.waveformFrames[frameIdx];

      for (var i = 0; i < _maxBars; i++) {
        final srcPos = i * (sp.length - 1) / (_maxBars - 1);
        final lo = srcPos.floor();
        final hi = math.min(lo + 1, sp.length - 1);
        final frac = srcPos - lo;
        final baseVal = sp[lo] * (1.0 - frac) + sp[hi] * frac;
        final shimmer =
            0.94 + 0.06 * math.sin(_animClock * 9.0 + i * 0.72);
        final target = (baseVal * shimmer).clamp(0.05, 1.0);

        final current = _bars[i];
        final rate = target > current ? 0.45 : 0.14;
        final next = current + (target - current) * rate;
        _bars[i] = next;
        if (next >= _peaks[i]) {
          _peaks[i] = next;
        } else {
          _peaks[i] = math.max(next, _peaks[i] - dt * 0.42);
        }
      }

      for (var i = 0; i < _wavePoints; i++) {
        final target = wf[i].clamp(-1.0, 1.0);
        _wave[i] += (target - _wave[i]) * 0.42;
      }
    } else {
      // М'яка детермінована анімація для імпортованих локальних файлів
      for (var i = 0; i < _maxBars; i++) {
        final target = (0.18 +
                0.30 * math.sin(_animClock * 4.8 + i * 0.43).abs() +
                0.18 * math.cos(_animClock * 3.1 - i * 0.29).abs())
            .clamp(0.06, 0.85);
        final current = _bars[i];
        _bars[i] = current + (target - current) * 0.22;
        _peaks[i] = math.max(_bars[i], _peaks[i] - dt * 0.35);
      }
      for (var i = 0; i < _wavePoints; i++) {
        final x = i / (_wavePoints - 1);
        final env = math.sin(x * math.pi);
        final target =
            env * 0.55 * math.sin(_animClock * 6.0 + x * 10.5);
        _wave[i] += (target - _wave[i]) * 0.32;
      }
    }

    if (mounted) {
      setState(() => _repaintCounter++);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    final synth = widget.synthResult;
    final barCount = widget.isMobile ? 22 : 30;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: <Widget>[
            _VisualizerModeBar(
              selected: widget.mode,
              onSelected: widget.onModeChanged,
              isMobile: widget.isMobile,
            ),
            if (synth != null)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  _MetricText(
                    label: 'RMS',
                    value: '${synth.rmsDb.toStringAsFixed(1)} дБ',
                    color: colors.textMuted,
                  ),
                  _MetricText(
                    label: 'Пік',
                    value: '${synth.peakDb.toStringAsFixed(1)} дБ',
                    color: colors.textMuted,
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: colors.isDark ? colors.borderSubtle : colors.borderStrong.withValues(alpha: 0.45),
            ),
          ),
          child: RepaintBoundary(
            child: ExcludeSemantics(
              child: CustomPaint(
                size: Size.infinite,
                painter: _VisualizerPainter(
                  mode: widget.mode,
                  bars: _bars,
                  peaks: _peaks,
                  wave: _wave,
                  barCount: barCount,
                  colors: colors,
                  repaintVersion: _repaintCounter,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricText extends StatelessWidget {
  const _MetricText({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label $value',
      style: KobzarTypography.sans(
        size: 12,
        weight: FontWeight.w500,
        color: color,
        tabular: true,
      ),
    );
  }
}

class _VisualizerModeBar extends StatelessWidget {
  const _VisualizerModeBar({
    required this.selected,
    required this.onSelected,
    required this.isMobile,
  });

  final VisualizerMode selected;
  final ValueChanged<VisualizerMode> onSelected;
  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    final minHeight = isMobile ? kMinTouchTargetMobile : 30.0;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: colors.bgSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colors.borderStrong.withValues(alpha: 0.55)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: VisualizerMode.values.map((mode) {
            final active = mode == selected;
            return Semantics(
              button: true,
              selected: active,
              label: 'Режим візуалізатора: ${mode.label}',
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => onSelected(mode),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minHeight, minWidth: 52),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    padding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: isMobile ? 8 : 5,
                    ),
                    decoration: BoxDecoration(
                      color: active ? colors.bgElevated : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      border: active
                          ? Border.all(color: colors.borderStrong)
                          : Border.all(color: Colors.transparent),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      mode.label,
                      style: KobzarTypography.sans(
                        size: 12,
                        weight: active ? FontWeight.w600 : FontWeight.w500,
                        color: active ? colors.textPrimary : colors.textSecondary,
                      ),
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

class _VisualizerPainter extends CustomPainter {
  _VisualizerPainter({
    required this.mode,
    required this.bars,
    required this.peaks,
    required this.wave,
    required this.barCount,
    required this.colors,
    required this.repaintVersion,
  });

  final VisualizerMode mode;
  final Float64List bars;
  final Float64List peaks;
  final Float64List wave;
  final int barCount;
  final KobzarColors colors;
  final int repaintVersion;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final showWave = mode == VisualizerMode.wave || mode == VisualizerMode.both;
    final showSpectrum =
        mode == VisualizerMode.spectrum || mode == VisualizerMode.both;

    if (showWave) {
      _paintWave(
        canvas,
        size,
        alpha: mode == VisualizerMode.both ? 0.55 : 1.0,
        fillAlpha: mode == VisualizerMode.both ? 0.12 : 0.18,
      );
    }
    if (showSpectrum) {
      _paintSpectrum(
        canvas,
        size,
        heightScale: mode == VisualizerMode.both ? 0.84 : 1.0,
      );
    }
  }

  void _paintSpectrum(Canvas canvas, Size size, {required double heightScale}) {
    final w = size.width;
    final h = size.height;
    const gap = 3.0;
    final totalGap = gap * (barCount - 1);
    final barWidth = math.max(2.0, (w - totalGap) / barCount);

    final gradient = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: <Color>[
        colors.accentPrimary,
        colors.isDark ? colors.accentPrimaryHover : const Color(0xFF3B82F6),
      ],
    ).createShader(Rect.fromLTWH(0, 0, w, h));

    final barPaint = Paint()..shader = gradient;
    final peakPaint = Paint()
      ..color = colors.isDark ? colors.textSecondary : colors.accentSecondary
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < barCount; i++) {
      final srcIdx =
          (i * (bars.length - 1) / math.max(1, barCount - 1)).round();
      final level = bars[srcIdx].clamp(0.05, 1.0);
      final peakLevel = peaks[srcIdx].clamp(level, 1.0);

      final barHeight = math.max(4.0, level * h * heightScale);
      final x = i * (barWidth + gap);
      final y = h - barHeight;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, barWidth, barHeight),
          const Radius.circular(2.5),
        ),
        barPaint,
      );

      final peakY = (h - peakLevel * h * heightScale).clamp(1.0, h - 2.0);
      canvas.drawLine(
        Offset(x, peakY),
        Offset(x + barWidth, peakY),
        peakPaint,
      );
    }
  }

  void _paintWave(
    Canvas canvas,
    Size size, {
    required double alpha,
    required double fillAlpha,
  }) {
    final w = size.width;
    final h = size.height;
    final midY = h * 0.5;
    final amp = h * 0.42;

    final path = Path();
    final fillPath = Path();
    final step = w / (wave.length - 1);

    Offset pointAt(int i) => Offset(i * step, midY - wave[i] * amp);

    final first = pointAt(0);
    path.moveTo(first.dx, first.dy);
    fillPath.moveTo(0, midY);
    fillPath.lineTo(first.dx, first.dy);

    for (var i = 1; i < wave.length; i++) {
      final prev = pointAt(i - 1);
      final curr = pointAt(i);
      final midX = (prev.dx + curr.dx) * 0.5;
      path.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      fillPath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    fillPath.lineTo(w, midY);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          colors.accentSecondary.withValues(alpha: fillAlpha),
          colors.accentSecondary.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = colors.accentSecondary.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _VisualizerPainter oldDelegate) {
    return oldDelegate.repaintVersion != repaintVersion ||
        oldDelegate.mode != mode ||
        oldDelegate.barCount != barCount ||
        oldDelegate.colors != colors;
  }
}
