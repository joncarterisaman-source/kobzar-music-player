import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../audio/dsp_engine.dart';
import '../models/track.dart';
import '../theme/kobzar_theme.dart';

/// Логарифмічна крива калібрування АЧХ 3-смугового biquad EQ (20 Гц – 20 кГц, −15…+15 дБ).
///
/// Обчислює точні значення через [eqMagnitudeResponseDb] з тих самих RBJ коефіцієнтів,
/// які застосовуються під час рендеру аудіо.
class EqCalibrationCurve extends StatelessWidget {
  const EqCalibrationCurve({
    super.key,
    required this.eq,
    this.height = 148,
  });

  final EqSettings eq;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;

    return Semantics(
      label: eq.bypassEq
          ? 'Крива АЧХ еквалайзера: обхід увімкнено, 0 децибел'
          : 'Крива АЧХ еквалайзера: баси ${eq.lowDb.toStringAsFixed(1)} дБ, '
                'середина ${eq.midDb.toStringAsFixed(1)} дБ, '
                'високі ${eq.highDb.toStringAsFixed(1)} дБ',
      child: Container(
        height: height,
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 8),
        decoration: BoxDecoration(
          color: colors.bgSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: eq.bypassEq
                ? colors.borderStrong.withValues(alpha: 0.65)
                : (colors.isDark
                    ? colors.borderSubtle
                    : colors.borderStrong.withValues(alpha: 0.45)),
          ),
        ),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _EqCurvePainter(
              eq: eq,
              colors: colors,
            ),
          ),
        ),
      ),
    );
  }
}

class _EqCurvePainter extends CustomPainter {
  const _EqCurvePainter({
    required this.eq,
    required this.colors,
  });

  final EqSettings eq;
  final KobzarColors colors;

  static const double _minFreq = 20.0;
  static const double _maxFreq = 20000.0;
  static const double _minDb = -15.0;
  static const double _maxDb = 15.0;

  static double _log10(double v) => math.log(v) / math.ln10;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 32.0;
    const bottomPad = 20.0;
    const topPad = 6.0;
    const rightPad = 6.0;

    final plotW = math.max(10.0, size.width - leftPad - rightPad);
    final plotH = math.max(10.0, size.height - topPad - bottomPad);
    final plotRect = Rect.fromLTWH(leftPad, topPad, plotW, plotH);

    final logMin = _log10(_minFreq);
    final logMax = _log10(_maxFreq);

    double freqToX(double f) {
      final norm = ((_log10(f) - logMin) / (logMax - logMin)).clamp(0.0, 1.0);
      return plotRect.left + norm * plotRect.width;
    }

    double xToFreq(double x) {
      final norm = ((x - plotRect.left) / plotRect.width).clamp(0.0, 1.0);
      return math.pow(10.0, logMin + norm * (logMax - logMin)).toDouble();
    }

    double dbToY(double db) {
      final norm = ((db - _minDb) / (_maxDb - _minDb)).clamp(0.0, 1.0);
      return plotRect.bottom - norm * plotRect.height;
    }

    final gridPaint = Paint()
      ..color = colors.borderSubtle.withValues(alpha: 0.75)
      ..strokeWidth = 0.8;

    // Горизонтальні лінії сітки (-12, -6, +6, +12 дБ) і мітки.
    for (final db in const <double>[-12, -6, 0, 6, 12]) {
      final y = dbToY(db);
      if (db == 0) {
        _drawDashedLine(
          canvas,
          Offset(plotRect.left, y),
          Offset(plotRect.right, y),
          Paint()
            ..color = colors.borderStrong.withValues(alpha: 0.85)
            ..strokeWidth = 1.0,
        );
      } else {
        canvas.drawLine(
          Offset(plotRect.left, y),
          Offset(plotRect.right, y),
          gridPaint,
        );
      }

      if (db == -12 || db == 0 || db == 12) {
        final label = db > 0 ? '+${db.toInt()}' : '${db.toInt()}';
        _drawText(
          canvas,
          label,
          Offset(0, y - 6),
          maxWidth: leftPad - 4,
          align: TextAlign.right,
          style: KobzarTypography.sans(
            size: 10.5,
            weight: db == 0 ? FontWeight.w600 : FontWeight.w500,
            color: colors.textMuted,
            tabular: true,
          ),
        );
      }
    }

    // Вертикальні логарифмічні лінії (100, 1k, 10k Гц).
    const gridFreqs = <(double, String)>[
      (100, '100 Гц'),
      (1000, '1 кГц'),
      (10000, '10 кГц'),
    ];
    for (final item in gridFreqs) {
      final x = freqToX(item.$1);
      canvas.drawLine(
        Offset(x, plotRect.top),
        Offset(x, plotRect.bottom),
        gridPaint,
      );
      _drawText(
        canvas,
        item.$2,
        Offset(x - 24, plotRect.bottom + 4),
        maxWidth: 48,
        align: TextAlign.center,
        style: KobzarTypography.sans(
          size: 10.5,
          weight: FontWeight.w500,
          color: colors.textMuted,
          tabular: true,
        ),
      );
    }

    // Якщо байпас увімкнено — малюємо приглушену "привид"-криву + активну плоску 0 дБ.
    if (eq.bypassEq) {
      final ghostEq = eq.copyWith(bypassEq: false);
      final ghostPath = _buildResponsePath(plotRect, ghostEq, xToFreq, dbToY);
      canvas.drawPath(
        ghostPath,
        Paint()
          ..color = colors.textMuted.withValues(alpha: 0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );

      final zeroY = dbToY(0);
      canvas.drawLine(
        Offset(plotRect.left, zeroY),
        Offset(plotRect.right, zeroY),
        Paint()
          ..color = colors.accentSecondary
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );

      _drawText(
        canvas,
        'Обхід EQ (0 дБ)',
        Offset(plotRect.left + 8, plotRect.top + 4),
        maxWidth: 140,
        align: TextAlign.left,
        style: KobzarTypography.sans(
          size: 11,
          weight: FontWeight.w600,
          color: colors.accentSecondaryText,
        ),
      );
      return;
    }

    // Будуємо основну АЧХ криву.
    final curvePath = _buildResponsePath(plotRect, eq, xToFreq, dbToY);
    final zeroY = dbToY(0);

    final fillPath = Path.from(curvePath)
      ..lineTo(plotRect.right, zeroY)
      ..lineTo(plotRect.left, zeroY)
      ..close();

    // Заливка boost / cut.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(plotRect.left, plotRect.top, plotRect.right, zeroY));
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            colors.accentPrimary.withValues(alpha: 0.34),
            colors.accentPrimary.withValues(alpha: 0.04),
          ],
        ).createShader(Rect.fromLTRB(plotRect.left, plotRect.top, plotRect.right, zeroY)),
    );
    canvas.restore();

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(plotRect.left, zeroY, plotRect.right, plotRect.bottom));
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            colors.accentSecondary.withValues(alpha: 0.05),
            colors.accentSecondary.withValues(alpha: 0.30),
          ],
        ).createShader(Rect.fromLTRB(plotRect.left, zeroY, plotRect.right, plotRect.bottom)),
    );
    canvas.restore();

    canvas.drawPath(
      curvePath,
      Paint()
        ..color = colors.accentPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Виділені контрольні точки на 120 Гц, 1 кГц, 6 кГц.
    const bandFreqs = <double>[120.0, 1000.0, 6000.0];
    final bandLabels = const <String>['120 Гц', '1 кГц', '6 кГц'];
    for (var i = 0; i < bandFreqs.length; i++) {
      final f = bandFreqs[i];
      final x = freqToX(f);
      final db = eqMagnitudeResponseDb(eq, f);
      final y = dbToY(db);

      canvas.drawCircle(
        Offset(x, y),
        6.0,
        Paint()..color = colors.bgSurface,
      );
      canvas.drawCircle(
        Offset(x, y),
        4.2,
        Paint()..color = colors.accentPrimary,
      );
      canvas.drawCircle(
        Offset(x, y),
        2.0,
        Paint()..color = colors.textOnAccent,
      );

      final labelOffsetY = db >= 0 ? y - 16 : y + 8;
      _drawText(
        canvas,
        bandLabels[i],
        Offset(x - 24, labelOffsetY.clamp(plotRect.top, plotRect.bottom - 14)),
        maxWidth: 48,
        align: TextAlign.center,
        style: KobzarTypography.sans(
          size: 10,
          weight: FontWeight.w600,
          color: colors.textSecondary,
          tabular: true,
        ),
      );
    }
  }

  Path _buildResponsePath(
    Rect plotRect,
    EqSettings settings,
    double Function(double) xToFreq,
    double Function(double) dbToY,
  ) {
    final path = Path();
    const samples = 96;
    for (var i = 0; i <= samples; i++) {
      final x = plotRect.left + plotRect.width * i / samples;
      final f = xToFreq(x);
      final db = eqMagnitudeResponseDb(settings, f).clamp(_minDb, _maxDb);
      final y = dbToY(db);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    return path;
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const dashLen = 4.0;
    const gapLen = 4.0;
    var x = p1.dx;
    while (x < p2.dx) {
      final endX = math.min(x + dashLen, p2.dx);
      canvas.drawLine(Offset(x, p1.dy), Offset(endX, p1.dy), paint);
      x += dashLen + gapLen;
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset, {
    required double maxWidth,
    required TextAlign align,
    required TextStyle style,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: align,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(minWidth: maxWidth, maxWidth: maxWidth);
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _EqCurvePainter oldDelegate) =>
      oldDelegate.eq != eq || oldDelegate.colors != colors;
}

/// Міні-ілюстрація форми хвилі та огинаючої для картки тембру (`Бандура` / `Сопілка` / `Фортепіано`).
class TimbreEnvelopePreview extends StatelessWidget {
  const TimbreEnvelopePreview({
    super.key,
    required this.timbre,
    required this.active,
    this.width = 76,
    this.height = 30,
  });

  final TimbreType timbre;
  final bool active;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _TimbreEnvelopePainter(
          timbre: timbre,
          color: active ? colors.accentPrimary : colors.accentSecondary,
          baselineColor: colors.borderStrong.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}

class _TimbreEnvelopePainter extends CustomPainter {
  const _TimbreEnvelopePainter({
    required this.timbre,
    required this.color,
    required this.baselineColor,
  });

  final TimbreType timbre;
  final Color color;
  final Color baselineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height * 0.5;
    final maxAmp = size.height * 0.42;

    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = baselineColor
        ..strokeWidth = 0.8,
    );

    final path = Path();
    const steps = 64;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = t * size.width;
      double env;
      double wave;

      switch (timbre) {
        case TimbreType.bandura:
          // Швидкий щипок із теплим експоненційним загасанням обертонів.
          env = t < 0.06 ? t / 0.06 : math.exp(-3.4 * (t - 0.06));
          wave = math.sin(t * 28.0) * 0.72 + math.sin(t * 56.0) * 0.28 * math.exp(-2.8 * t);
        case TimbreType.sopilka:
          // М'яка співуча атака, рівний сустейн і ніжне вібрато.
          if (t < 0.20) {
            env = t / 0.20;
          } else if (t > 0.80) {
            env = (1.0 - t) / 0.20;
          } else {
            env = 0.92 + 0.08 * math.sin(t * 16.0);
          }
          wave = math.sin(t * 20.0 + 0.35 * math.sin(t * 12.0));
        case TimbreType.piano:
          // Різкий удар молоточка та глибокий довгий сустейн.
          env = t < 0.04 ? t / 0.04 : math.exp(-1.75 * (t - 0.04));
          wave = math.sin(t * 24.0) * 0.60 +
              math.sin(t * 48.0) * 0.28 * math.exp(-2.2 * t) +
              math.sin(t * 72.0) * 0.14 * math.exp(-4.0 * t);
      }

      final y = midY - wave * env * maxAmp;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TimbreEnvelopePainter oldDelegate) =>
      oldDelegate.timbre != timbre ||
      oldDelegate.color != color ||
      oldDelegate.baselineColor != baselineColor;
}
