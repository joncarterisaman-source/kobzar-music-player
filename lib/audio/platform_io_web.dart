import 'dart:typed_data';

/// На Web локальна файлова система (`dart:io`) недоступна.
const bool supportsLocalFileSystem = false;

Future<void> cleanupStaleTempWavs({String? excludePath}) async {}

Future<String?> writeTempWavFile(String fileName, Uint8List bytes) async => null;

Future<void> deleteTempFileQuietly(String? path) async {}

void deleteTempFilesSync(Iterable<String> paths) {}

Future<bool> localFileExists(String path) async => false;

Future<String> readLocalTextFile(String path) async {
  throw UnsupportedError('Локальна файлова система недоступна у веб-версії.');
}

Future<Uint8List?> readLocalFilePrefix(String path, int maxBytes) async => null;

Future<Uri?> saveWavFallback(
  String fileName,
  Uint8List bytes, {
  required bool useDownloadsDir,
}) async =>
    null;
