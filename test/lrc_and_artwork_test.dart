import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kobzar/audio/artwork_extractor.dart';
import 'package:kobzar/audio/lrc_parser.dart';
import 'package:kobzar/audio/melodies.dart';

Uint8List _fakeJpeg({int fillByte = 0xAA, int length = 64}) {
  final out = Uint8List(length);
  out[0] = 0xFF;
  out[1] = 0xD8;
  out[2] = 0xFF;
  out[3] = 0xE0;
  for (var i = 4; i < length - 2; i++) {
    out[i] = fillByte;
  }
  out[length - 2] = 0xFF;
  out[length - 1] = 0xD9;
  return out;
}

Uint8List _fakePng({int fillByte = 0x55, int length = 64}) {
  final out = Uint8List(length);
  out[0] = 0x89;
  out[1] = 0x50;
  out[2] = 0x4E;
  out[3] = 0x47;
  out[4] = 0x0D;
  out[5] = 0x0A;
  out[6] = 0x1A;
  out[7] = 0x0A;
  for (var i = 8; i < length; i++) {
    out[i] = fillByte;
  }
  return out;
}

Uint8List _encodeSynchsafe(int value) {
  return Uint8List.fromList(<int>[
    (value >> 21) & 0x7F,
    (value >> 14) & 0x7F,
    (value >> 7) & 0x7F,
    value & 0x7F,
  ]);
}

Uint8List _encodeUint32BE(int value) {
  return Uint8List.fromList(<int>[
    (value >> 24) & 0xFF,
    (value >> 16) & 0xFF,
    (value >> 8) & 0xFF,
    value & 0xFF,
  ]);
}

Uint8List _buildId3v2Tag({
  required int version,
  required List<({int picType, Uint8List image, String mime, bool utf16Desc})> pics,
}) {
  final framesBuilder = BytesBuilder();
  for (final pic in pics) {
    final payload = BytesBuilder();
    payload.addByte(pic.utf16Desc ? 0x01 : 0x00); // encoding
    payload.add(ascii.encode(pic.mime));
    payload.addByte(0x00); // MIME null
    payload.addByte(pic.picType);
    if (pic.utf16Desc) {
      payload.add(<int>[0xFF, 0xFE, 0x41, 0x00, 0x00, 0x00]); // "A\0" UTF-16LE
    } else {
      payload.add(ascii.encode('cover'));
      payload.addByte(0x00);
    }
    payload.add(pic.image);
    final payloadBytes = payload.takeBytes();

    framesBuilder.add(ascii.encode('APIC'));
    if (version == 4) {
      framesBuilder.add(_encodeSynchsafe(payloadBytes.length));
    } else {
      framesBuilder.add(_encodeUint32BE(payloadBytes.length));
    }
    framesBuilder.add(<int>[0x00, 0x00]); // flags
    framesBuilder.add(payloadBytes);
  }
  final framesBytes = framesBuilder.takeBytes();

  final tag = BytesBuilder();
  tag.add(ascii.encode('ID3'));
  tag.addByte(version);
  tag.addByte(0x00); // revision
  tag.addByte(0x00); // flags
  tag.add(_encodeSynchsafe(framesBytes.length));
  tag.add(framesBytes);
  return tag.takeBytes();
}

Uint8List _buildFlacWithPictures(
  List<({int picType, Uint8List image, String mime})> pics,
) {
  final out = BytesBuilder();
  out.add(ascii.encode('fLaC'));

  for (var i = 0; i < pics.length; i++) {
    final pic = pics[i];
    final mimeBytes = ascii.encode(pic.mime);
    const desc = 'cover';
    final descBytes = ascii.encode(desc);

    final block = BytesBuilder();
    block.add(_encodeUint32BE(pic.picType));
    block.add(_encodeUint32BE(mimeBytes.length));
    block.add(mimeBytes);
    block.add(_encodeUint32BE(descBytes.length));
    block.add(descBytes);
    block.add(_encodeUint32BE(300)); // width
    block.add(_encodeUint32BE(300)); // height
    block.add(_encodeUint32BE(24)); // depth
    block.add(_encodeUint32BE(0)); // colors
    block.add(_encodeUint32BE(pic.image.length));
    block.add(pic.image);

    final blockBytes = block.takeBytes();
    final isLast = i == pics.length - 1;
    out.addByte((isLast ? 0x80 : 0x00) | 6); // type 6 = PICTURE
    out.add(<int>[
      (blockBytes.length >> 16) & 0xFF,
      (blockBytes.length >> 8) & 0xFF,
      blockBytes.length & 0xFF,
    ]);
    out.add(blockBytes);
  }
  return out.takeBytes();
}

void main() {
  group('LRC Parser & Formatter', () {
    test('парсить [mm:ss.xx], [mm:ss.xxx], multi-timestamp, [ti:], [ar:] та [offset:]', () {
      const sample = '''
[ti:Щедрик]
[ar:Микола Леонтович]
[offset:+500]
[00:02.50]Щедрик, щедрик, щедрівочка,
[00:05.250][00:20.00]Прилетіла ластівочка,
[00:08.00]Стала собі щебетати
''';
      final parsed = parseLrc(sample);
      expect(parsed.isSynced, isTrue);
      expect(parsed.title, 'Щедрик');
      expect(parsed.artist, 'Микола Леонтович');
      expect(parsed.offsetMs, 500);
      // 3 рядки + дубльована мітка = 4 записи, відсортовані за часом
      expect(parsed.lines.length, 4);
      expect(parsed.lines[0].timestamp.inMilliseconds, 2000);
      expect(parsed.lines[1].timestamp.inMilliseconds, 4750);
      expect(parsed.lines[2].timestamp.inMilliseconds, 7500);
      expect(parsed.lines[3].timestamp.inMilliseconds, 19500);
      expect(parsed.lines[3].text, 'Прилетіла ластівочка,');
    });

    test('від’ємний offset зсуває рядки пізніше, а негативний результат обмежується 0', () {
      const sample = '''
[offset:-300]
[00:01.00]Перший рядок
''';
      final negOffset = parseLrc(sample);
      expect(negOffset.lines.single.timestamp.inMilliseconds, 1300);

      const clampSample = '''
[offset:+2000]
[00:00.50]Ранній рядок
''';
      final clamped = parseLrc(clampSample);
      expect(clamped.lines.single.timestamp.inMilliseconds, 0);
    });

    test('plain .txt fallback повертає isSynced = false', () {
      const plain = '''
Ніч яка місячна, зоряна, ясная,
Видно, хоч голки збирай.
''';
      final parsed = parseLrc(plain);
      expect(parsed.isSynced, isFalse);
      expect(parsed.lines.length, 2);
      expect(parsed.lines.first.timestamp, Duration.zero);
    });

    test('formatLrc формує валідний .lrc, який коректно парситься назад', () {
      const lines = <LyricLine>[
        LyricLine(timestamp: Duration(milliseconds: 1200), text: 'Рядок 1'),
        LyricLine(timestamp: Duration(milliseconds: 65430), text: 'Рядок 2'),
      ];
      final lrc = formatLrc(lines, title: 'Тест', artist: 'Кобзар');
      expect(lrc, contains('[ti:Тест]'));
      expect(lrc, contains('[ar:Кобзар]'));
      expect(lrc, contains('[00:01.20]Рядок 1'));
      expect(lrc, contains('[01:05.43]Рядок 2'));

      final reparsed = parseLrc(lrc);
      expect(reparsed.isSynced, isTrue);
      expect(reparsed.lines.length, 2);
      expect(reparsed.lines[0].timestamp.inMilliseconds, 1200);
      expect(reparsed.lines[1].timestamp.inMilliseconds, 65430);
    });

    test('усі 6 вбудованих мелодій мають унікальні обкладинки та syncedLyrics', () {
      final covers = kBuiltinTracks.map((t) => t.coverAsset).toSet();
      expect(covers.length, 6);
      expect(covers.any((c) => c!.contains('night.jpg')), isFalse);
      expect(covers.any((c) => c!.contains('steppe.jpg')), isFalse);

      for (final track in kBuiltinTracks) {
        expect(track.lyricsSource, LyricsSource.builtin, reason: track.id);
        expect(track.syncedLyrics, isNotEmpty, reason: track.id);
        for (var i = 1; i < track.syncedLyrics.length; i++) {
          expect(
            track.syncedLyrics[i].timestamp,
            greaterThan(track.syncedLyrics[i - 1].timestamp),
            reason: '${track.id} line $i must be strictly increasing',
          );
        }
        expect(
          track.syncedLyrics.last.timestamp,
          lessThan(track.duration),
          reason: '${track.id} last lyric within track duration',
        );
      }
    });
  });

  group('Artwork Extractor (pure Dart)', () {
    test('ID3v2.3 APIC витягує front cover (type 3) пріоритетно над type 0', () {
      final otherImg = _fakeJpeg(fillByte: 0x11, length: 64);
      final frontImg = _fakePng(fillByte: 0x22, length: 80);
      final mp3 = _buildId3v2Tag(
        version: 3,
        pics: <({int picType, Uint8List image, String mime, bool utf16Desc})>[
          (picType: 0, image: otherImg, mime: 'image/jpeg', utf16Desc: false),
          (picType: 3, image: frontImg, mime: 'image/png', utf16Desc: true),
        ],
      );
      final extracted = extractArtworkFromBytes(mp3);
      expect(extracted, equals(frontImg));
    });

    test('ID3v2.4 APIC із synchsafe розміром працює коректно', () {
      final frontImg = _fakeJpeg(fillByte: 0x33, length: 180);
      final mp3 = _buildId3v2Tag(
        version: 4,
        pics: <({int picType, Uint8List image, String mime, bool utf16Desc})>[
          (picType: 3, image: frontImg, mime: 'image/jpeg', utf16Desc: false),
        ],
      );
      final extracted = extractArtworkFromBytes(mp3);
      expect(extracted, equals(frontImg));
    });

    test('FLAC METADATA_BLOCK_PICTURE (type 6) витягує front cover', () {
      final backImg = _fakeJpeg(fillByte: 0x44, length: 64);
      final frontImg = _fakePng(fillByte: 0x77, length: 96);
      final flac = _buildFlacWithPictures(
        <({int picType, Uint8List image, String mime})>[
          (picType: 4, image: backImg, mime: 'image/jpeg'),
          (picType: 3, image: frontImg, mime: 'image/png'),
        ],
      );
      final extracted = extractArtworkFromBytes(flac);
      expect(extracted, equals(frontImg));
    });

    test('биті, обрізані та невідомі байти безпечно повертають null', () {
      expect(extractArtworkFromBytes(Uint8List(0)), isNull);
      expect(extractArtworkFromBytes(Uint8List.fromList([0x49, 0x44, 0x33])), isNull);
      // Обрізаний ID3 заголовок із гігантським розміром
      expect(
        extractArtworkFromBytes(
          Uint8List.fromList([
            0x49, 0x44, 0x33, 0x03, 0x00, 0x00, 0x0F, 0x7F, 0x7F, 0x7F,
            0x41, 0x50, 0x49, 0x43, 0x00, 0x00, 0x10, 0x00,
          ]),
        ),
        isNull,
      );
      // Обрізаний FLAC
      expect(
        extractArtworkFromBytes(
          Uint8List.fromList([
            0x66, 0x4C, 0x61, 0x43, 0x86, 0x01, 0x00, 0x00,
            0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x0A,
          ]),
        ),
        isNull,
      );
      // Випадкове сміття
      expect(extractArtworkFromBytes(Uint8List.fromList(List.filled(128, 0xFE))), isNull);
    });
  });
}
