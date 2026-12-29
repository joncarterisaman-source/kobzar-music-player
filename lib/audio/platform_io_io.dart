import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Чи доступна локальна файлова система (`dart:io`).
const bool supportsLocalFileSystem = true;

/// Очищає старі тимчасові WAV-файли `kobzar_*.wav`.
Future<void> cleanupStaleTempWavs({String? excludePath}) async {
  try {
    final tempDir = await getTemporaryDirectory();
    if (!await tempDir.exists()) return;
    await for (final entity in tempDir.list(followLinks: false)) {
      if (entity is File) {
        final name = entity.uri.pathSegments.isNotEmpty
            ? entity.uri.pathSegments.last
            : '';
        if (name.startsWith('kobzar_') &&
            name.endsWith('.wav') &&
            entity.path != excludePath) {
          await deleteTempFileQuietly(entity.path);
        }
      }
    }
  } catch (_) {
    // Очищення залишків кешу не повинно блокувати запуск плеєра.
  }
}

/// Записує тимчасовий WAV-файл у системну теку кешу та повертає шлях.
Future<String?> writeTempWavFile(String fileName, Uint8List bytes) async {
  final tempDir = await getTemporaryDirectory();
  final candidatePath = '${tempDir.path}/$fileName';
  await File(candidatePath).writeAsBytes(bytes, flush: true);
  return candidatePath;
}

/// Тихо видаляє тимчасовий файл, якщо він існує.
Future<void> deleteTempFileQuietly(String? path) async {
  if (path == null || path.isEmpty) return;
  try {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {}
}

/// Синхронно та безпечно видаляє перелік тимчасових файлів під час `dispose()`.
void deleteTempFilesSync(Iterable<String> paths) {
  for (final path in paths) {
    try {
      final f = File(path);
      if (f.existsSync()) {
        f.deleteSync();
      }
    } catch (_) {}
  }
}

/// Перевіряє існування локального файлу.
Future<bool> localFileExists(String path) async {
  try {
    return await File(path).exists();
  } catch (_) {
    return false;
  }
}

/// Читає текстовий локальний файл як UTF-8 (або кидає виняток при помилці читання).
Future<String> readLocalTextFile(String path) async {
  return File(path).readAsString();
}

/// Безпечно читає перші `maxBytes` байтів локального файлу (наприклад, для ID3/FLAC artwork).
Future<Uint8List?> readLocalFilePrefix(String path, int maxBytes) async {
  try {
    final file = File(path);
    if (!await file.exists()) {
      return null;
    }
    final raf = await file.open(mode: FileMode.read);
    try {
      final fileLen = await raf.length();
      if (fileLen < 16) return null;
      final readLen = fileLen < maxBytes ? fileLen : maxBytes;
      return await raf.read(readLen);
    } finally {
      await raf.close();
    }
  } catch (_) {
    return null;
  }
}

/// Fallback-збереження WAV у теку «Завантаження» (Desktop) або документи додатку.
Future<Uri?> saveWavFallback(
  String fileName,
  Uint8List bytes, {
  required bool useDownloadsDir,
}) async {
  Directory? dir;
  if (useDownloadsDir) {
    try {
      dir = await getDownloadsDirectory();
    } catch (_) {
      dir = null;
    }
  }
  dir ??= await getApplicationDocumentsDirectory();
  await dir.create(recursive: true);
  final outPath = '${dir.path}/$fileName';
  await File(outPath).writeAsBytes(bytes, flush: true);
  return Uri.file(outPath);
}
