/// Один рядок тексту пісні з опціональною міткою часу для синхронізації.
class LyricLine {
  const LyricLine({
    required this.timestamp,
    required this.text,
  });

  final Duration timestamp;
  final String text;

  bool get isBlank => text.trim().isEmpty;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'ms': timestamp.inMilliseconds,
    'text': text,
  };

  factory LyricLine.fromJson(Map<String, dynamic> json) {
    final ms = (json['ms'] is num) ? (json['ms'] as num).round() : 0;
    final text = json['text'] is String ? json['text'] as String : '';
    return LyricLine(
      timestamp: Duration(milliseconds: ms < 0 ? 0 : ms),
      text: text,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LyricLine && timestamp == other.timestamp && text == other.text;

  @override
  int get hashCode => Object.hash(timestamp, text);

  @override
  String toString() => 'LyricLine(${timestamp.inMilliseconds}ms, "$text")';
}

/// Джерело тексту пісні для відображення бейджа у вкладці «Текст пісні».
enum LyricsSource {
  builtin('Вбудований'),
  localLrc('Файл .LRC'),
  lrclib('LRCLIB'),
  cache('Кеш'),
  none('Немає');

  const LyricsSource(this.label);

  final String label;
}

/// Результат розбору LRC або звичайного текстового файлу.
class ParsedLyrics {
  const ParsedLyrics({
    required this.lines,
    required this.isSynced,
    this.title,
    this.artist,
    this.album,
    this.offsetMs = 0,
  });

  final List<LyricLine> lines;
  final bool isSynced;
  final String? title;
  final String? artist;
  final String? album;
  final int offsetMs;
}

final RegExp _kTimestampRegex = RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');
final RegExp _kMetaTagRegex = RegExp(r'^\[(ti|ar|al|offset):(.*)\]$', caseSensitive: false);

/// Парсить рядок у форматі **LRC** (або plain `.txt` як fallback).
///
/// Підтримує:
/// - мітки `[mm:ss]`, `[mm:ss.xx]`, `[mm:ss.xxx]`;
/// - кілька міток часу в одному рядку (`[00:12.00][01:05.50]Приспів`);
/// - зміщення `[offset:+/-ms]` (додатне значення показує рядки раніше,
///   зменшуючи ефективний час спрацювання: `max(0, tagMs - offsetMs)`);
/// - метадані `[ti:]`, `[ar:]`, `[al:]`.
ParsedLyrics parseLrc(String raw) {
  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final rawLines = normalized.split('\n');

  String? title;
  String? artist;
  String? album;
  var offsetMs = 0;

  final timedEntries = <LyricLine>[];
  final plainEntries = <LyricLine>[];
  var sawAnyTimestamp = false;

  for (final rawLine in rawLines) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) {
      if (!sawAnyTimestamp && plainEntries.isNotEmpty) {
        plainEntries.add(const LyricLine(timestamp: Duration.zero, text: ''));
      }
      continue;
    }

    // Спочатку перевіряємо всі мітки часу на початку/в рядку.
    final matches = _kTimestampRegex.allMatches(trimmed).toList();
    if (matches.isNotEmpty && matches.first.start == 0) {
      sawAnyTimestamp = true;
      var textStart = 0;
      final timestamps = <int>[];

      for (final m in matches) {
        if (m.start != textStart) {
          break;
        }
        final minutes = int.tryParse(m.group(1) ?? '') ?? 0;
        final seconds = int.tryParse(m.group(2) ?? '') ?? 0;
        final fracStr = m.group(3);
        var millis = 0;
        if (fracStr != null && fracStr.isNotEmpty) {
          if (fracStr.length == 1) {
            millis = (int.tryParse(fracStr) ?? 0) * 100;
          } else if (fracStr.length == 2) {
            millis = (int.tryParse(fracStr) ?? 0) * 10;
          } else {
            millis = int.tryParse(fracStr.substring(0, 3)) ?? 0;
          }
        }
        timestamps.add((minutes * 60 + seconds) * 1000 + millis);
        textStart = m.end;
      }

      final lyricText = trimmed.substring(textStart).trim();
      for (final ts in timestamps) {
        timedEntries.add(
          LyricLine(
            timestamp: Duration(milliseconds: ts),
            text: lyricText,
          ),
        );
      }
      continue;
    }

    // Перевіряємо метадані [ti:], [ar:], [al:], [offset:].
    final metaMatch = _kMetaTagRegex.firstMatch(trimmed);
    if (metaMatch != null) {
      final key = (metaMatch.group(1) ?? '').toLowerCase();
      final val = (metaMatch.group(2) ?? '').trim();
      switch (key) {
        case 'ti':
          if (val.isNotEmpty) title = val;
        case 'ar':
          if (val.isNotEmpty) artist = val;
        case 'al':
          if (val.isNotEmpty) album = val;
        case 'offset':
          final parsed = int.tryParse(val.replaceAll(' ', ''));
          if (parsed != null) offsetMs = parsed;
      }
      continue;
    }

    // Інші службові теги виду [by:...], [re:...], [length:...] ігноруємо.
    if (RegExp(r'^\[[a-zA-Z]{2,8}:.*\]$').hasMatch(trimmed)) {
      continue;
    }

    plainEntries.add(LyricLine(timestamp: Duration.zero, text: trimmed));
  }

  if (sawAnyTimestamp && timedEntries.isNotEmpty) {
    final adjusted = timedEntries
        .map((line) {
          final shiftedMs = (line.timestamp.inMilliseconds - offsetMs).clamp(
            0,
            86400000,
          );
          return LyricLine(
            timestamp: Duration(milliseconds: shiftedMs),
            text: line.text,
          );
        })
        .where((line) => line.text.isNotEmpty)
        .toList();

    adjusted.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    return ParsedLyrics(
      lines: adjusted,
      isSynced: true,
      title: title,
      artist: artist,
      album: album,
      offsetMs: offsetMs,
    );
  }

  // Fallback для звичайного тексту (.txt).
  // Прибираємо зайві порожні рядки на початку/в кінці.
  while (plainEntries.isNotEmpty && plainEntries.first.isBlank) {
    plainEntries.removeAt(0);
  }
  while (plainEntries.isNotEmpty && plainEntries.last.isBlank) {
    plainEntries.removeLast();
  }

  return ParsedLyrics(
    lines: plainEntries,
    isSynced: false,
    title: title,
    artist: artist,
    album: album,
    offsetMs: offsetMs,
  );
}

/// Форматує список рядків назад у стандартний текст `.lrc`.
String formatLrc(
  List<LyricLine> lines, {
  String? title,
  String? artist,
  String? album,
  int offsetMs = 0,
}) {
  final buffer = StringBuffer();
  if (title != null && title.trim().isNotEmpty) {
    buffer.writeln('[ti:${title.trim()}]');
  }
  if (artist != null && artist.trim().isNotEmpty) {
    buffer.writeln('[ar:${artist.trim()}]');
  }
  if (album != null && album.trim().isNotEmpty) {
    buffer.writeln('[al:${album.trim()}]');
  }
  if (offsetMs != 0) {
    final sign = offsetMs > 0 ? '+' : '';
    buffer.writeln('[offset:$sign$offsetMs]');
  }

  for (final line in lines) {
    final totalMs = line.timestamp.inMilliseconds < 0
        ? 0
        : line.timestamp.inMilliseconds;
    final minutes = totalMs ~/ 60000;
    final seconds = (totalMs % 60000) ~/ 1000;
    final centis = (totalMs % 1000) ~/ 10;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    final xx = centis.toString().padLeft(2, '0');
    buffer.writeln('[$mm:$ss.$xx]${line.text}');
  }
  return buffer.toString().trimRight();
}
