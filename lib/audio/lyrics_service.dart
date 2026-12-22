import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'lrc_parser.dart';

const String _kLyricsCachePrefix = 'kobzar_lyrics_v1_';
const String _kUserAgent = 'KobzarPlayer/1.1.0';
const Duration _kRequestTimeout = Duration(seconds: 8);

/// Один результат онлайн-пошуку тексту пісні у відкритому API LRCLIB.
class LrcLibSearchResult {
  const LrcLibSearchResult({
    required this.id,
    required this.trackName,
    required this.artistName,
    this.albumName,
    this.durationSeconds,
    this.syncedLyrics,
    this.plainLyrics,
    this.instrumental = false,
  });

  final int id;
  final String trackName;
  final String artistName;
  final String? albumName;
  final double? durationSeconds;
  final String? syncedLyrics;
  final String? plainLyrics;
  final bool instrumental;

  bool get hasSynced => syncedLyrics != null && syncedLyrics!.trim().isNotEmpty;
  bool get hasPlain => plainLyrics != null && plainLyrics!.trim().isNotEmpty;

  String? get bestRawLyrics => hasSynced ? syncedLyrics : (hasPlain ? plainLyrics : null);

  String get durationLabel {
    final sec = durationSeconds;
    if (sec == null || !sec.isFinite || sec <= 0) return '--:--';
    final total = sec.round();
    final m = total ~/ 60;
    final s = total % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  factory LrcLibSearchResult.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawDur = json['duration'];
    return LrcLibSearchResult(
      id: rawId is num ? rawId.toInt() : 0,
      trackName: json['trackName'] is String
          ? (json['trackName'] as String).trim()
          : (json['name'] is String ? (json['name'] as String).trim() : 'Без назви'),
      artistName: json['artistName'] is String
          ? (json['artistName'] as String).trim()
          : 'Невідомий виконавець',
      albumName: json['albumName'] is String
          ? (json['albumName'] as String).trim()
          : null,
      durationSeconds: rawDur is num ? rawDur.toDouble() : null,
      syncedLyrics: json['syncedLyrics'] is String
          ? json['syncedLyrics'] as String
          : null,
      plainLyrics: json['plainLyrics'] is String
          ? json['plainLyrics'] as String
          : null,
      instrumental: json['instrumental'] == true,
    );
  }
}

/// Закешований або завантажений із sidecar-файлу текст пісні.
class StoredLyrics {
  const StoredLyrics({
    required this.rawLrc,
    required this.source,
    required this.isSynced,
  });

  final String rawLrc;
  final LyricsSource source;
  final bool isSynced;

  ParsedLyrics parse() => parseLrc(rawLrc);

  Map<String, dynamic> toJson() => <String, dynamic>{
    'raw': rawLrc,
    'source': source.name,
    'synced': isSynced,
  };

  factory StoredLyrics.fromJson(Map<String, dynamic> json) {
    final raw = json['raw'] is String ? json['raw'] as String : '';
    final sourceName = json['source'] is String ? json['source'] as String : '';
    final source = LyricsSource.values.firstWhere(
      (s) => s.name == sourceName,
      orElse: () => LyricsSource.cache,
    );
    return StoredLyrics(
      rawLrc: raw,
      source: source,
      isSynced: json['synced'] == true,
    );
  }
}

/// Помилка сервісу текстів із зрозумілим повідомленням українською.
class LyricsServiceException implements Exception {
  const LyricsServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Сервіс локальних `.lrc` sidecar-файлів, кешу в `SharedPreferences`
/// та онлайн-пошуку текстів через відкритий **LRCLIB API** (`dart:io`).
class LyricsService {
  LyricsService({this.httpClientFactory});

  final HttpClient Function()? httpClientFactory;

  /// Шукає sidecar-файл `<track_basename>.lrc` (або `.txt`) поряд із аудіофайлом.
  Future<StoredLyrics?> loadSidecarLyrics(String audioFilePath) async {
    try {
      final dotIdx = audioFilePath.lastIndexOf('.');
      final sepIdx = audioFilePath.lastIndexOf(RegExp(r'[/\\]'));
      final basePath =
          (dotIdx > sepIdx) ? audioFilePath.substring(0, dotIdx) : audioFilePath;

      for (final ext in const <String>['.lrc', '.LRC', '.txt', '.TXT']) {
        final candidate = File('$basePath$ext');
        if (await candidate.exists()) {
          final raw = await candidate.readAsString();
          if (raw.trim().isNotEmpty) {
            final parsed = parseLrc(raw);
            return StoredLyrics(
              rawLrc: raw,
              source: LyricsSource.localLrc,
              isSynced: parsed.isSynced,
            );
          }
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Читає довільний вибраний користувачем файл `.lrc` або `.txt`.
  Future<StoredLyrics> readLyricsFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const LyricsServiceException('Обраний файл тексту не знайдено.');
    }
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        throw const LyricsServiceException('Обраний файл тексту порожній.');
      }
      final parsed = parseLrc(raw);
      return StoredLyrics(
        rawLrc: raw,
        source: LyricsSource.localLrc,
        isSynced: parsed.isSynced,
      );
    } on LyricsServiceException {
      rethrow;
    } catch (_) {
      throw const LyricsServiceException(
        'Не вдалося прочитати файл тексту (перевірте кодування UTF-8).',
      );
    }
  }

  /// Зберігає знайдений або імпортований текст у локальний кеш `SharedPreferences`.
  Future<void> saveToCache(
    SharedPreferences? prefs,
    String trackKey,
    StoredLyrics lyrics,
  ) async {
    if (prefs == null || trackKey.isEmpty) return;
    try {
      await prefs.setString(
        '$_kLyricsCachePrefix$trackKey',
        jsonEncode(lyrics.toJson()),
      );
    } catch (_) {
      // Кешування не критичне для відтворення.
    }
  }

  /// Завантажує текст із локального кешу `SharedPreferences`.
  StoredLyrics? loadFromCache(SharedPreferences? prefs, String trackKey) {
    if (prefs == null || trackKey.isEmpty) return null;
    try {
      final rawJson = prefs.getString('$_kLyricsCachePrefix$trackKey');
      if (rawJson == null || rawJson.isEmpty) return null;
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return null;
      final stored = StoredLyrics.fromJson(decoded);
      if (stored.rawLrc.trim().isEmpty) return null;
      return stored;
    } catch (_) {
      return null;
    }
  }

  /// Видаляє текст треку з кешу.
  Future<void> removeFromCache(
    SharedPreferences? prefs,
    String trackKey,
  ) async {
    if (prefs == null || trackKey.isEmpty) return;
    try {
      await prefs.remove('$_kLyricsCachePrefix$trackKey');
    } catch (_) {}
  }

  /// Онлайн-пошук через безкоштовний відкритий **LRCLIB API**.
  ///
  /// Timeout 8 с, `User-Agent: KobzarPlayer/1.1.0`. Повертає зрозумілу
  /// помилку українською, якщо немає з'єднання або сервер недоступний.
  Future<List<LrcLibSearchResult>> searchOnline(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      throw const LyricsServiceException('Введіть назву пісні або виконавця.');
    }

    final uri = Uri.https('lrclib.net', '/api/search', <String, String>{
      'q': trimmed,
    });

    final client = httpClientFactory?.call() ?? HttpClient();
    client.connectionTimeout = _kRequestTimeout;
    client.userAgent = _kUserAgent;

    try {
      final request = await client.getUrl(uri).timeout(_kRequestTimeout);
      request.headers.set(HttpHeaders.userAgentHeader, _kUserAgent);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      final response = await request.close().timeout(_kRequestTimeout);
      if (response.statusCode != 200) {
        throw LyricsServiceException(
          'Сервер LRCLIB повернув помилку (${response.statusCode}). Спробуйте пізніше.',
        );
      }

      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_kRequestTimeout);
      final decoded = jsonDecode(body);
      if (decoded is! List) {
        return const <LrcLibSearchResult>[];
      }

      final results = <LrcLibSearchResult>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final parsed = LrcLibSearchResult.fromJson(item);
          if (parsed.hasSynced || parsed.hasPlain) {
            results.add(parsed);
          }
        }
      }
      // Синхронізовані результати піднімаємо вгору.
      results.sort((a, b) {
        if (a.hasSynced != b.hasSynced) {
          return a.hasSynced ? -1 : 1;
        }
        return 0;
      });
      return results;
    } on TimeoutException {
      throw const LyricsServiceException(
        'Перевищено час очікування відповіді від LRCLIB (8 с). Перевірте інтернет-з’єднання.',
      );
    } on SocketException {
      throw const LyricsServiceException(
        'Немає з’єднання з інтернетом. Перевірте мережу або імпортуйте локальний файл .LRC.',
      );
    } on HttpException {
      throw const LyricsServiceException(
        'Помилка мережі під час запиту до LRCLIB. Спробуйте ще раз пізніше.',
      );
    } on FormatException {
      throw const LyricsServiceException(
        'Отримано некоректну відповідь від сервера текстів.',
      );
    } on LyricsServiceException {
      rethrow;
    } catch (_) {
      throw const LyricsServiceException(
        'Не вдалося виконати пошук текстів. Перевірте з’єднання з мережею.',
      );
    } finally {
      client.close(force: true);
    }
  }
}
