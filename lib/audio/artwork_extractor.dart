import 'dart:io';
import 'dart:typed_data';

/// Максимальний обсяг заголовка файлу, який читаємо для пошуку обкладинки (4 МБ).
const int kMaxArtworkScanBytes = 4 * 1024 * 1024;

/// Максимальний допустимий розмір витягнутої обкладинки (3.5 МБ).
const int kMaxExtractedArtworkBytes = 3600000;

/// Мінімальний розумний розмір зображення, щоб відкинути порожні/биті фрейми.
const int kMinExtractedArtworkBytes = 32;

/// Безпечно витягує вбудовану обкладинку з локального MP3 (ID3v2.3/2.4 `APIC`)
/// або FLAC (`METADATA_BLOCK_PICTURE`, тип 6).
///
/// Читає не більше перших 4 МБ файлу. У разі помилки чи пошкоджених даних
/// повертає `null`.
Future<Uint8List?> extractEmbeddedArtwork(String filePath) async {
  try {
    final file = File(filePath);
    if (!await file.exists()) {
      return null;
    }
    final raf = await file.open(mode: FileMode.read);
    try {
      final fileLen = await raf.length();
      if (fileLen < 16) return null;
      final readLen = fileLen < kMaxArtworkScanBytes
          ? fileLen
          : kMaxArtworkScanBytes;
      final bytes = await raf.read(readLen);
      return extractArtworkFromBytes(bytes);
    } finally {
      await raf.close();
    }
  } catch (_) {
    return null;
  }
}

/// Pure-Dart екстрактор вбудованої обкладинки з байтів файлу (перші ~4 МБ).
///
/// Підтримує:
/// - **MP3**: ID3v2.3 та ID3v2.4 фрейми `APIC` (пріоритет: type 3 Front Cover).
/// - **FLAC**: блок метаданих `METADATA_BLOCK_PICTURE` (type 6, пріоритет: type 3).
Uint8List? extractArtworkFromBytes(Uint8List bytes) {
  try {
    if (bytes.length < 16) return null;

    // ID3v2 header: "ID3"
    if (bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33) {
      return _extractFromId3v2(bytes);
    }

    // FLAC header: "fLaC"
    if (bytes[0] == 0x66 &&
        bytes[1] == 0x4C &&
        bytes[2] == 0x61 &&
        bytes[3] == 0x43) {
      return _extractFromFlac(bytes);
    }

    return null;
  } catch (_) {
    return null;
  }
}

int _readSynchsafeInt(Uint8List b, int offset) {
  if (offset + 3 >= b.length) return -1;
  final b0 = b[offset];
  final b1 = b[offset + 1];
  final b2 = b[offset + 2];
  final b3 = b[offset + 3];
  if ((b0 | b1 | b2 | b3) & 0x80 != 0) {
    return -1;
  }
  return (b0 << 21) | (b1 << 14) | (b2 << 7) | b3;
}

int _readUint32BE(Uint8List b, int offset) {
  if (offset + 3 >= b.length) return -1;
  return ((b[offset] << 24) |
          (b[offset + 1] << 16) |
          (b[offset + 2] << 8) |
          b[offset + 3]) &
      0xFFFFFFFF;
}

int _readUint24BE(Uint8List b, int offset) {
  if (offset + 2 >= b.length) return -1;
  return (b[offset] << 16) | (b[offset + 1] << 8) | b[offset + 2];
}

Uint8List _removeUnsynchronization(Uint8List src) {
  final out = BytesBuilder(copy: false);
  for (var i = 0; i < src.length; i++) {
    final byte = src[i];
    out.addByte(byte);
    if (byte == 0xFF && i + 1 < src.length && src[i + 1] == 0x00) {
      i++;
    }
  }
  return out.takeBytes();
}

bool _looksLikeImageData(Uint8List data) {
  if (data.length < kMinExtractedArtworkBytes ||
      data.length > kMaxExtractedArtworkBytes) {
    return false;
  }
  // Перевіряємо відомі сигнатури (JPEG, PNG, GIF, WEBP, BMP).
  if (data[0] == 0xFF && data[1] == 0xD8 && data[2] == 0xFF) return true; // JPEG
  if (data[0] == 0x89 &&
      data[1] == 0x50 &&
      data[2] == 0x4E &&
      data[3] == 0x47) {
    return true; // PNG
  }
  if (data[0] == 0x47 && data[1] == 0x49 && data[2] == 0x46) return true; // GIF
  if (data.length >= 12 &&
      data[0] == 0x52 &&
      data[1] == 0x49 &&
      data[2] == 0x46 &&
      data[3] == 0x46 &&
      data[8] == 0x57 &&
      data[9] == 0x45 &&
      data[10] == 0x42 &&
      data[11] == 0x50) {
    return true; // WEBP
  }
  if (data[0] == 0x42 && data[1] == 0x4D) return true; // BMP
  return false;
}

Uint8List? _extractFromId3v2(Uint8List bytes) {
  if (bytes.length < 10) return null;
  final majorVersion = bytes[3];
  if (majorVersion != 3 && majorVersion != 4) {
    return null;
  }
  final flags = bytes[5];
  final tagUnsync = (flags & 0x80) != 0;
  final hasExtendedHeader = (flags & 0x40) != 0;

  final tagSize = _readSynchsafeInt(bytes, 6);
  if (tagSize <= 0) return null;

  final tagEnd = (10 + tagSize) <= bytes.length ? 10 + tagSize : bytes.length;
  var pos = 10;

  if (hasExtendedHeader) {
    if (pos + 4 > tagEnd) return null;
    if (majorVersion == 4) {
      final extSize = _readSynchsafeInt(bytes, pos);
      if (extSize < 6 || pos + extSize > tagEnd) return null;
      pos += extSize;
    } else {
      final extSize = _readUint32BE(bytes, pos);
      if (extSize < 0 || pos + 4 + extSize > tagEnd) return null;
      pos += 4 + extSize;
    }
  }

  Uint8List? fallbackImage;

  while (pos + 10 <= tagEnd) {
    // Padding begins with zero bytes
    if (bytes[pos] == 0) break;

    final id0 = bytes[pos];
    final id1 = bytes[pos + 1];
    final id2 = bytes[pos + 2];
    final id3 = bytes[pos + 3];
    // Validate frame ID ASCII A-Z / 0-9
    final validId =
        _isId3Char(id0) && _isId3Char(id1) && _isId3Char(id2) && _isId3Char(id3);
    if (!validId) break;

    final frameSize = majorVersion == 4
        ? _readSynchsafeInt(bytes, pos + 4)
        : _readUint32BE(bytes, pos + 4);
    if (frameSize <= 0) break;

    final frameFlagsLow = bytes[pos + 9];
    final frameStart = pos + 10;
    final frameEnd = frameStart + frameSize;
    if (frameEnd > tagEnd) {
      break;
    }

    final isApic =
        id0 == 0x41 && id1 == 0x50 && id2 == 0x49 && id3 == 0x43; // "APIC"
    if (isApic) {
      // Перевіряємо compressed/encrypted фрейми — пропускаємо їх безпечно
      final isCompressedOrEncrypted = majorVersion == 3
          ? (frameFlagsLow & 0xC0) != 0
          : (frameFlagsLow & 0x0C) != 0;
      if (!isCompressedOrEncrypted) {
        final hasDataLenIndicator =
            majorVersion == 4 && (frameFlagsLow & 0x01) != 0;
        final frameUnsync =
            tagUnsync || (majorVersion == 4 && (frameFlagsLow & 0x02) != 0);

        final payloadStart = frameStart + (hasDataLenIndicator ? 4 : 0);
        if (payloadStart < frameEnd) {
          var payload = Uint8List.sublistView(bytes, payloadStart, frameEnd);
          if (frameUnsync) {
            payload = _removeUnsynchronization(payload);
          }
          final parsed = _parseApicPayload(payload);
          if (parsed != null) {
            if (parsed.pictureType == 3) {
              return parsed.imageBytes; // Front cover — ідеальний вибір
            }
            fallbackImage ??= parsed.imageBytes;
          }
        }
      }
    }

    pos = frameEnd;
  }

  return fallbackImage;
}

bool _isId3Char(int c) =>
    (c >= 0x41 && c <= 0x5A) || (c >= 0x30 && c <= 0x39);

({int pictureType, Uint8List imageBytes})? _parseApicPayload(Uint8List data) {
  if (data.length < 4) return null;

  final textEncoding = data[0];
  var cursor = 1;

  // MIME type: null-terminated ISO-8859-1 string
  final mimeEnd = _indexOfByte(data, 0x00, cursor);
  if (mimeEnd < 0 || mimeEnd + 2 >= data.length) return null;
  cursor = mimeEnd + 1;

  // Picture type (1 byte)
  final pictureType = data[cursor];
  cursor += 1;

  // Description: null-terminated according to text encoding
  final bool isUtf16 = textEncoding == 1 || textEncoding == 2;
  if (isUtf16) {
    final descEnd = _indexOfUtf16Null(data, cursor);
    if (descEnd < 0) return null;
    cursor = descEnd + 2;
  } else {
    final descEnd = _indexOfByte(data, 0x00, cursor);
    if (descEnd < 0) return null;
    cursor = descEnd + 1;
  }

  if (cursor >= data.length) return null;
  final imgBytes = Uint8List.fromList(data.sublist(cursor));
  if (!_looksLikeImageData(imgBytes)) return null;

  return (pictureType: pictureType, imageBytes: imgBytes);
}

int _indexOfByte(Uint8List data, int target, int start) {
  for (var i = start; i < data.length; i++) {
    if (data[i] == target) return i;
  }
  return -1;
}

int _indexOfUtf16Null(Uint8List data, int start) {
  for (var i = start; i + 1 < data.length; i += 2) {
    if (data[i] == 0x00 && data[i + 1] == 0x00) return i;
  }
  return -1;
}

Uint8List? _extractFromFlac(Uint8List bytes) {
  var pos = 4; // Skip "fLaC"
  Uint8List? fallbackImage;

  while (pos + 4 <= bytes.length) {
    final headerByte = bytes[pos];
    final isLast = (headerByte & 0x80) != 0;
    final blockType = headerByte & 0x7F;
    final blockLen = _readUint24BE(bytes, pos + 1);
    if (blockLen < 0) break;

    final blockStart = pos + 4;
    final blockEnd = blockStart + blockLen;
    if (blockEnd > bytes.length) {
      break;
    }

    // Type 6 = METADATA_BLOCK_PICTURE
    if (blockType == 6) {
      final parsed = _parseFlacPictureBlock(
        Uint8List.sublistView(bytes, blockStart, blockEnd),
      );
      if (parsed != null) {
        if (parsed.pictureType == 3) {
          return parsed.imageBytes;
        }
        fallbackImage ??= parsed.imageBytes;
      }
    }

    pos = blockEnd;
    if (isLast) break;
  }

  return fallbackImage;
}

({int pictureType, Uint8List imageBytes})? _parseFlacPictureBlock(
  Uint8List block,
) {
  // Мінімальна довжина: type(4) + mimeLen(4) + descLen(4) + w/h/d/c(16) + dataLen(4) = 32
  if (block.length < 32) return null;

  var offset = 0;
  final pictureType = _readUint32BE(block, offset);
  offset += 4;

  final mimeLen = _readUint32BE(block, offset);
  offset += 4;
  if (mimeLen < 0 || offset + mimeLen + 4 > block.length) return null;
  offset += mimeLen;

  final descLen = _readUint32BE(block, offset);
  offset += 4;
  if (descLen < 0 || offset + descLen + 20 > block.length) return null;
  offset += descLen;

  // Skip width(4), height(4), colorDepth(4), indexedColors(4)
  offset += 16;

  final dataLen = _readUint32BE(block, offset);
  offset += 4;
  if (dataLen < kMinExtractedArtworkBytes ||
      dataLen > kMaxExtractedArtworkBytes ||
      offset + dataLen > block.length) {
    return null;
  }

  final imgBytes = Uint8List.fromList(block.sublist(offset, offset + dataLen));
  if (!_looksLikeImageData(imgBytes)) return null;

  return (pictureType: pictureType, imageBytes: imgBytes);
}
