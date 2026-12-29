import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/track.dart';
import '../theme/kobzar_theme.dart';
import 'cover_file_image.dart';

/// Обчислює стабільний детермінований seed від назви, виконавця та `coverSeed`.
int computeCoverSeed(KobzarTrack track) {
  final raw = '${track.title}|${track.artist}|${track.coverSeed}';
  var hash = 2166136261;
  for (var i = 0; i < raw.length; i++) {
    hash ^= raw.codeUnitAt(i);
    hash = (hash * 16777619) & 0x7FFFFFFF;
  }
  return hash;
}

/// Визначає стиль процедурної обкладинки: явно задано чи детерміновано від seed.
CoverArtStyle resolveCoverArtStyle(KobzarTrack track) {
  if (track.coverStyle != null) {
    return track.coverStyle!;
  }
  final seed = computeCoverSeed(track);
  return CoverArtStyle.values[seed % CoverArtStyle.values.length];
}

/// Формує охайну монограму з 1–2 літер назви композиції.
String extractCoverMonogram(String title) {
  final cleaned = title.replaceAll(RegExp(r'[^a-zA-Zа-яА-ЯіїєґІЇЄҐ0-9\s]'), ' ').trim();
  if (cleaned.isEmpty) return 'К';
  final parts = cleaned.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.length >= 2) {
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }
  final word = parts.first;
  if (word.length >= 2) {
    return word.substring(0, 2).toUpperCase();
  }
  return word[0].toUpperCase();
}

/// Універсальна обкладинка треку з тонким контуром `0.5–1dp` для темної та світлої тем.
///
/// Пріоритет відображення:
/// 1. Обране користувачем зображення (`customCoverBytes` або `customCoverPath`).
/// 2. Вбудований asset (`coverAsset` для 6 українських мелодій).
/// 3. Витягнутий вбудований art з MP3/FLAC (`embeddedArtwork`).
/// 4. Детермінований процедурний генератор (`ProceduralCover`).
class KobzarCoverArt extends StatelessWidget {
  const KobzarCoverArt({
    super.key,
    required this.track,
    required this.size,
    required this.borderRadius,
    this.showBorder = true,
    this.overlay,
  });

  final KobzarTrack track;
  final double size;
  final double borderRadius;
  final bool showBorder;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final colors = context.kobzarColors;
    final borderColor = colors.isDark
        ? colors.borderStrong.withValues(alpha: 0.45)
        : colors.borderSubtle;

    Widget artwork;
    final customBytes = track.customCoverBytes;
    final customPath = track.customCoverPath;
    if (customBytes != null && customBytes.isNotEmpty) {
      artwork = Image.memory(
        customBytes,
        key: ValueKey<String>('custom_mem_${track.id}_${customBytes.length}'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => _buildFallbackChain(),
      );
    } else if (customPath != null && customPath.isNotEmpty) {
      artwork = buildCustomCoverFileImage(
        key: ValueKey<String>('file_${track.id}_$customPath'),
        path: customPath,
        size: size,
        fallbackBuilder: _buildFallbackChain,
      );
    } else {
      artwork = _buildFallbackChain();
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder ? Border.all(color: borderColor, width: 0.8) : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius - (showBorder ? 0.8 : 0)),
        child: overlay == null
            ? artwork
            : Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  artwork,
                  overlay!,
                ],
              ),
      ),
    );
  }

  Widget _buildFallbackChain() {
    if (track.coverAsset != null) {
      return Image.asset(
        track.coverAsset!,
        key: ValueKey<String>('asset_${track.id}_${track.coverAsset}'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => ProceduralCover(
          track: track,
          size: size,
        ),
      );
    }
    if (track.embeddedArtwork != null && track.embeddedArtwork!.isNotEmpty) {
      return Image.memory(
        track.embeddedArtwork!,
        key: ValueKey<String>('mem_${track.id}_${track.embeddedArtwork!.length}'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => ProceduralCover(
          track: track,
          size: size,
        ),
      );
    }
    return ProceduralCover(
      key: ValueKey<String>(
        'proc_${track.id}_${track.coverSeed}_${track.coverStyle?.id ?? 'auto'}',
      ),
      track: track,
      size: size,
    );
  }
}

/// Детермінований генератор унікальних українських обкладинок (`CustomPainter`).
///
/// Підтримує 4 стилі [CoverArtStyle]: *Вишиванка*, *Карпати*, *Степ*, *Нічна хвиля*.
class ProceduralCover extends StatelessWidget {
  const ProceduralCover({
    super.key,
    required this.track,
    required this.size,
  });

  final KobzarTrack track;
  final double size;

  @override
  Widget build(BuildContext context) {
    final seed = computeCoverSeed(track);
    final style = resolveCoverArtStyle(track);
    final monogram = extractCoverMonogram(track.title);
    final showMonogram = size >= 34;

    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _ProceduralCoverPainter(
            seed: seed,
            style: style,
          ),
          child: showMonogram
              ? Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: size * 0.08,
                      vertical: size * 0.03,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0F19).withValues(alpha: 0.30),
                      borderRadius: BorderRadius.circular(size * 0.08),
                      border: Border.all(
                        color: const Color(0xFFF3F0E8).withValues(alpha: 0.28),
                        width: size >= 120 ? 1.0 : 0.6,
                      ),
                    ),
                    child: Text(
                      monogram,
                      style: KobzarTypography.serif(
                        size: (size * (monogram.length > 1 ? 0.26 : 0.32)).clamp(12.0, 72.0),
                        weight: FontWeight.w600,
                        color: const Color(0xFFF8F5EC),
                        height: 1.05,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _ProceduralCoverPainter extends CustomPainter {
  const _ProceduralCoverPainter({
    required this.seed,
    required this.style,
  });

  final int seed;
  final CoverArtStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    final rect = Offset.zero & size;

    switch (style) {
      case CoverArtStyle.vyshyvanka:
        _paintVyshyvanka(canvas, size, rect, rng);
      case CoverArtStyle.carpathians:
        _paintCarpathians(canvas, size, rect, rng);
      case CoverArtStyle.steppe:
        _paintSteppe(canvas, size, rect, rng);
      case CoverArtStyle.nightWave:
        _paintNightWave(canvas, size, rect, rng);
    }

    // Легка віньєтка для глибини й кращої читабельності монограми.
    final vignette = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.85,
        colors: <Color>[
          Colors.transparent,
          Colors.black.withValues(alpha: 0.30),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, vignette);
  }

  void _paintVyshyvanka(Canvas canvas, Size size, Rect rect, math.Random rng) {
    final palettes = <List<Color>>[
      <Color>[const Color(0xFF2B1318), const Color(0xFF5A1D24), const Color(0xFF1A0D10)],
      <Color>[const Color(0xFF161D2D), const Color(0xFF23324D), const Color(0xFF0E131F)],
      <Color>[const Color(0xFF1B241E), const Color(0xFF2B3F31), const Color(0xFF101612)],
    ];
    final colors = palettes[rng.nextInt(palettes.length)];
    final accent = rng.nextBool() ? const Color(0xFFEAB308) : const Color(0xFFDC6868);
    final lightThread = const Color(0xFFF3EFE6);

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect),
    );

    final cells = rng.nextBool() ? 6 : 8;
    final step = size.width / cells;
    final stroke = Paint()
      ..color = lightThread.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, size.width * 0.012);
    final fillAccent = Paint()..color = accent.withValues(alpha: 0.55);

    for (var y = 0; y < cells; y++) {
      for (var x = 0; x < cells; x++) {
        final cx = (x + 0.5) * step;
        final cy = (y + 0.5) * step;
        final r = step * 0.34;
        final diamond = Path()
          ..moveTo(cx, cy - r)
          ..lineTo(cx + r, cy)
          ..lineTo(cx, cy + r)
          ..lineTo(cx - r, cy)
          ..close();
        canvas.drawPath(diamond, stroke);

        if ((x + y) % 2 == 0) {
          final innerR = r * 0.38;
          final inner = Path()
            ..moveTo(cx, cy - innerR)
            ..lineTo(cx + innerR, cy)
            ..lineTo(cx, cy + innerR)
            ..lineTo(cx - innerR, cy)
            ..close();
          canvas.drawPath(inner, fillAccent);
        }
      }
    }

    // Декоративні горизонтальні смужки орнаменту.
    final bandPaint = Paint()
      ..color = accent.withValues(alpha: 0.42)
      ..strokeWidth = math.max(1.2, size.height * 0.018);
    canvas.drawLine(
      Offset(0, size.height * 0.14),
      Offset(size.width, size.height * 0.14),
      bandPaint,
    );
    canvas.drawLine(
      Offset(0, size.height * 0.86),
      Offset(size.width, size.height * 0.86),
      bandPaint,
    );
  }

  void _paintCarpathians(Canvas canvas, Size size, Rect rect, math.Random rng) {
    final palettes = <List<Color>>[
      <Color>[const Color(0xFF0E1B2A), const Color(0xFF1E3A5F), const Color(0xFF3E6178)],
      <Color>[const Color(0xFF1A1629), const Color(0xFF3A3154), const Color(0xFF7B6378)],
      <Color>[const Color(0xFF10211F), const Color(0xFF1F4540), const Color(0xFF4F7A70)],
    ];
    final sky = palettes[rng.nextInt(palettes.length)];
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky,
        ).createShader(rect),
    );

    // Місяць або вранішнє сонце.
    final moonX = size.width * (0.24 + rng.nextDouble() * 0.52);
    final moonY = size.height * (0.18 + rng.nextDouble() * 0.16);
    final moonR = size.width * 0.095;
    canvas.drawCircle(
      Offset(moonX, moonY),
      moonR * 2.1,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFFFDE68A).withValues(alpha: 0.40),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset(moonX, moonY), radius: moonR * 2.1)),
    );
    canvas.drawCircle(
      Offset(moonX, moonY),
      moonR,
      Paint()..color = const Color(0xFFF8F1DA).withValues(alpha: 0.92),
    );

    // 4 шари гірських хребтів Карпат.
    final layers = 4;
    for (var l = 0; l < layers; l++) {
      final baseT = 0.44 + l * 0.125;
      final amp = size.height * (0.13 - l * 0.015);
      final darkness = 0.18 + l * 0.19;
      final path = Path()..moveTo(0, size.height);
      final segments = 6 + rng.nextInt(3);
      for (var i = 0; i <= segments; i++) {
        final x = size.width * i / segments;
        final ridge = math.sin(i * 1.45 + l * 2.1 + rng.nextDouble() * 0.9);
        final y = size.height * baseT - ridge.abs() * amp;
        path.lineTo(x, y);
      }
      path.lineTo(size.width, size.height);
      path.close();

      final layerColor = Color.lerp(sky.last, const Color(0xFF070C14), darkness)!;
      canvas.drawPath(path, Paint()..color = layerColor);
    }

    // Дрібні зірки.
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.55);
    final starCount = size.width >= 100 ? 18 : 6;
    for (var i = 0; i < starCount; i++) {
      canvas.drawCircle(
        Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height * 0.36),
        math.max(0.7, size.width * 0.007),
        starPaint,
      );
    }
  }

  void _paintSteppe(Canvas canvas, Size size, Rect rect, math.Random rng) {
    final palettes = <List<Color>>[
      <Color>[const Color(0xFF1E3A5F), const Color(0xFF3E6C99), const Color(0xFFD99A2B), const Color(0xFF5D3A13)],
      <Color>[const Color(0xFF28203E), const Color(0xFF6B3E52), const Color(0xFFE58C45), const Color(0xFF472515)],
    ];
    final p = palettes[rng.nextInt(palettes.length)];
    final horizonY = size.height * (0.56 + rng.nextDouble() * 0.06);

    // Небо.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, horizonY + 4),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[p[0], p[1], p[2]],
        ).createShader(Rect.fromLTWH(0, 0, size.width, horizonY + 4)),
    );

    // Сонце на горизонті.
    final sunX = size.width * (0.30 + rng.nextDouble() * 0.40);
    final sunR = size.width * 0.16;
    canvas.drawCircle(
      Offset(sunX, horizonY),
      sunR,
      Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.90),
    );

    // Пологий степ і лани.
    canvas.drawRect(
      Rect.fromLTWH(0, horizonY, size.width, size.height - horizonY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[p[2].withValues(alpha: 0.88), p[3]],
        ).createShader(
          Rect.fromLTWH(0, horizonY, size.width, size.height - horizonY),
        ),
    );

    // Тонкі хвилі колосків/горизонту.
    final linePaint = Paint()
      ..color = const Color(0xFFF5C542).withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, size.width * 0.008);
    for (var i = 0; i < 4; i++) {
      final yBase = horizonY + (i + 1) * (size.height - horizonY) / 5.2;
      final wave = Path()..moveTo(0, yBase);
      wave.quadraticBezierTo(
        size.width * 0.35,
        yBase - size.height * 0.025,
        size.width * 0.68,
        yBase + size.height * 0.015,
      );
      wave.quadraticBezierTo(
        size.width * 0.88,
        yBase + size.height * 0.03,
        size.width,
        yBase - size.height * 0.01,
      );
      canvas.drawPath(wave, linePaint);
    }
  }

  void _paintNightWave(Canvas canvas, Size size, Rect rect, math.Random rng) {
    final palettes = <List<Color>>[
      <Color>[const Color(0xFF0A1020), const Color(0xFF152544), const Color(0xFF0E172A)],
      <Color>[const Color(0xFF0C1520), const Color(0xFF16324A), const Color(0xFF0A121C)],
    ];
    final bg = palettes[rng.nextInt(palettes.length)];
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bg,
        ).createShader(rect),
    );

    // Концентричні акустичні хвилі + синусоїда.
    final phase = rng.nextDouble() * math.pi * 2;
    final waveColors = <Color>[
      const Color(0xFF60A5FA).withValues(alpha: 0.45),
      const Color(0xFFEAB308).withValues(alpha: 0.55),
      const Color(0xFF93C5FD).withValues(alpha: 0.32),
    ];

    for (var l = 0; l < 3; l++) {
      final path = Path();
      final freq = 1.8 + l * 0.7;
      final amp = size.height * (0.14 - l * 0.025);
      final yCenter = size.height * (0.50 + (l - 1) * 0.08);

      for (var x = 0.0; x <= size.width; x += math.max(2.0, size.width / 48)) {
        final t = x / size.width;
        final env = math.sin(t * math.pi);
        final y = yCenter + math.sin(t * math.pi * 2 * freq + phase + l * 1.1) * amp * env;
        if (x == 0.0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = waveColors[l]
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, size.width * 0.014)
          ..strokeCap = StrokeCap.round,
      );
    }

    // Дрібні зорі-іскри.
    final dotPaint = Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.65);
    final dots = size.width >= 100 ? 14 : 5;
    for (var i = 0; i < dots; i++) {
      canvas.drawCircle(
        Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
        math.max(0.8, size.width * 0.008),
        dotPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProceduralCoverPainter oldDelegate) =>
      oldDelegate.seed != seed || oldDelegate.style != style;
}
