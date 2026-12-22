import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kobzar/audio/dsp_engine.dart';
import 'package:kobzar/audio/melodies.dart';
import 'package:kobzar/models/track.dart';

String _readAscii(Uint8List bytes, int offset, int length) {
  return String.fromCharCodes(bytes.sublist(offset, offset + length));
}

double _measureSineRmsAfterFilter({
  required double freqHz,
  required double lowDb,
  required double midDb,
  required double highDb,
}) {
  const n = 22050; // 0.5 с
  final left = Float64List(n);
  final right = Float64List(n);
  for (var i = 0; i < n; i++) {
    final s = 0.25 * math.sin(2.0 * math.pi * freqHz * i / kSampleRate);
    left[i] = s;
    right[i] = s;
  }
  applyThreeBandEq(
    left: left,
    right: right,
    lowDb: lowDb,
    midDb: midDb,
    highDb: highDb,
  );
  // Пропускаємо перші 4000 семплів перехідного процесу
  var sumSq = 0.0;
  var count = 0;
  for (var i = 4000; i < n; i++) {
    sumSq += left[i] * left[i];
    count++;
  }
  return math.sqrt(sumSq / count);
}

void main() {
  group('DSP Engine', () {
    test('всі 6 українських мелодій дають валідний PCM WAV без кліпінгу', () {
      expect(kBuiltinTracks.length, 6);
      expect(kMelodyScores.length, 6);

      for (final track in kBuiltinTracks) {
        final result = synthesizeMelody(
          SynthRequest(
            melodyId: track.melodyId!,
            timbre: TimbreType.bandura,
            lowDb: 0.0,
            midDb: 0.0,
            highDb: 0.0,
            reverbMix: 0.2,
          ),
        );

        final bytes = result.wavBytes;
        expect(bytes.length, greaterThan(44), reason: track.title);

        final view = ByteData.sublistView(bytes);
        expect(_readAscii(bytes, 0, 4), 'RIFF', reason: track.title);
        expect(
          view.getUint32(4, Endian.little),
          bytes.length - 8,
          reason: 'RIFF chunk size для ${track.title}',
        );
        expect(_readAscii(bytes, 8, 4), 'WAVE', reason: track.title);
        expect(_readAscii(bytes, 12, 4), 'fmt ', reason: track.title);
        expect(_readAscii(bytes, 36, 4), 'data', reason: track.title);

        final audioFormat = view.getUint16(20, Endian.little);
        final channels = view.getUint16(22, Endian.little);
        final sampleRate = view.getUint32(24, Endian.little);
        final byteRate = view.getUint32(28, Endian.little);
        final blockAlign = view.getUint16(32, Endian.little);
        final bitsPerSample = view.getUint16(34, Endian.little);
        final dataSize = view.getUint32(40, Endian.little);

        expect(audioFormat, 1, reason: 'PCM format для ${track.title}');
        expect(channels, 2, reason: 'Stereo для ${track.title}');
        expect(sampleRate, 44100, reason: '44.1 kHz для ${track.title}');
        expect(bitsPerSample, 16, reason: '16-bit для ${track.title}');
        expect(byteRate, 176400, reason: 'byteRate для ${track.title}');
        expect(blockAlign, 4, reason: 'blockAlign для ${track.title}');
        expect(dataSize, bytes.length - 44, reason: 'dataSize для ${track.title}');

        expect(result.rms, greaterThan(0.02), reason: 'RMS для ${track.title}');
        expect(result.peak, lessThan(1.0), reason: 'Peak < 1.0 для ${track.title}');
        expect(result.spectrumFrames, isNotEmpty, reason: track.title);
        expect(result.waveformFrames, isNotEmpty, reason: track.title);
      }
    });

    test('3 тембри реально змінюють синтезований сигнал', () {
      final bandura = synthesizeMelody(
        const SynthRequest(
          melodyId: 'shchedryk',
          timbre: TimbreType.bandura,
          lowDb: 0,
          midDb: 0,
          highDb: 0,
          reverbMix: 0,
          tailSeconds: 0.4,
        ),
      );
      final sopilka = synthesizeMelody(
        const SynthRequest(
          melodyId: 'shchedryk',
          timbre: TimbreType.sopilka,
          lowDb: 0,
          midDb: 0,
          highDb: 0,
          reverbMix: 0,
          tailSeconds: 0.4,
        ),
      );
      final piano = synthesizeMelody(
        const SynthRequest(
          melodyId: 'shchedryk',
          timbre: TimbreType.piano,
          lowDb: 0,
          midDb: 0,
          highDb: 0,
          reverbMix: 0,
          tailSeconds: 0.4,
        ),
      );

      double diffRms(Uint8List a, Uint8List b) {
        final va = ByteData.sublistView(a);
        final vb = ByteData.sublistView(b);
        var sumSq = 0.0;
        var count = 0;
        for (var i = 44; i + 1 < a.length && i + 1 < b.length; i += 64) {
          final da = va.getInt16(i, Endian.little) / 32768.0;
          final db = vb.getInt16(i, Endian.little) / 32768.0;
          final d = da - db;
          sumSq += d * d;
          count++;
        }
        return math.sqrt(sumSq / count);
      }

      expect(diffRms(bandura.wavBytes, sopilka.wavBytes), greaterThan(0.03));
      expect(diffRms(bandura.wavBytes, piano.wavBytes), greaterThan(0.03));
      expect(diffRms(sopilka.wavBytes, piano.wavBytes), greaterThan(0.03));
    });

    test('3-смуговий biquad EQ реально підсилює та послаблює всі смуги', () {
      // Баси (120 Гц lowshelf)
      final flatLow = _measureSineRmsAfterFilter(
        freqHz: 80,
        lowDb: 0,
        midDb: 0,
        highDb: 0,
      );
      final boostLow = _measureSineRmsAfterFilter(
        freqHz: 80,
        lowDb: 12,
        midDb: 0,
        highDb: 0,
      );
      final cutLow = _measureSineRmsAfterFilter(
        freqHz: 80,
        lowDb: -12,
        midDb: 0,
        highDb: 0,
      );
      expect(boostLow, greaterThan(flatLow * 2.2));
      expect(cutLow, lessThan(flatLow * 0.5));

      // Середина (1 кГц peaking)
      final flatMid = _measureSineRmsAfterFilter(
        freqHz: 1000,
        lowDb: 0,
        midDb: 0,
        highDb: 0,
      );
      final boostMid = _measureSineRmsAfterFilter(
        freqHz: 1000,
        lowDb: 0,
        midDb: 12,
        highDb: 0,
      );
      final cutMid = _measureSineRmsAfterFilter(
        freqHz: 1000,
        lowDb: 0,
        midDb: -12,
        highDb: 0,
      );
      expect(boostMid, greaterThan(flatMid * 3.0));
      expect(cutMid, lessThan(flatMid * 0.4));

      // Високі (6 кГц highshelf)
      final flatHigh = _measureSineRmsAfterFilter(
        freqHz: 9000,
        lowDb: 0,
        midDb: 0,
        highDb: 0,
      );
      final boostHigh = _measureSineRmsAfterFilter(
        freqHz: 9000,
        lowDb: 0,
        midDb: 0,
        highDb: 12,
      );
      final cutHigh = _measureSineRmsAfterFilter(
        freqHz: 9000,
        lowDb: 0,
        midDb: 0,
        highDb: -12,
      );
      expect(boostHigh, greaterThan(flatHigh * 2.2));
      expect(cutHigh, lessThan(flatHigh * 0.5));
    });

    test('екстремуми (+12/+12/+12 дБ, reverb: 1.0) безпечні для всіх мелодій і тембрів', () {
      for (final track in kBuiltinTracks) {
        for (final timbre in TimbreType.values) {
          final result = synthesizeMelody(
            SynthRequest(
              melodyId: track.melodyId!,
              timbre: timbre,
              lowDb: 12.0,
              midDb: 12.0,
              highDb: 12.0,
              reverbMix: 1.0,
              tailSeconds: 0.4,
            ),
          );
          expect(result.rms.isFinite, isTrue, reason: '${track.id}/${timbre.id}');
          expect(result.peak.isFinite, isTrue, reason: '${track.id}/${timbre.id}');
          expect(result.peak, lessThanOrEqualTo(0.94), reason: '${track.id}/${timbre.id}');
          expect(result.rms, greaterThan(0.02), reason: '${track.id}/${timbre.id}');
        }
      }
    });

    test('захист від NaN/Infinity і некоректних аргументів DSP та EqSettings', () {
      // EqSettings санітизує NaN/Infinity
      const base = EqSettings();
      final sanitized = base.copyWith(
        lowDb: double.nan,
        midDb: double.infinity,
        highDb: double.negativeInfinity,
        reverbMix: double.nan,
      );
      expect(sanitized.lowDb, 0.0);
      expect(sanitized.midDb, 0.0);
      expect(sanitized.highDb, 0.0);
      expect(sanitized.reverbMix, 0.25);

      // encodePcm16StereoWav не кидає UnsupportedError на NaN/Inf
      final left = Float64List.fromList([double.nan, double.infinity, -0.5, 0.5]);
      final right = Float64List.fromList([double.negativeInfinity, double.nan, 0.25, -0.25]);
      final wav = encodePcm16StereoWav(left, right);
      final view = ByteData.sublistView(wav);
      expect(view.getInt16(44, Endian.little), 0);
      expect(view.getInt16(46, Endian.little), 0);
      expect(view.getInt16(48, Endian.little), 0);
      expect(view.getInt16(50, Endian.little), 0);

      // Нерівні буфери відхиляються ArgumentError
      expect(
        () => encodePcm16StereoWav(Float64List(4), Float64List(3)),
        throwsArgumentError,
      );
      expect(
        () => applyThreeBandEq(
          left: Float64List(4),
          right: Float64List(3),
          lowDb: 6,
          midDb: 0,
          highDb: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => applyStereoReverb(
          left: Float64List(4),
          right: Float64List(3),
          mix: 0.5,
        ),
        throwsArgumentError,
      );

      // BiquadFilter відхиляє некоректну частоту дискретизації або частоту >= Nyquist
      expect(
        () => BiquadFilter.lowShelf(sampleRate: 0, freqHz: 120, gainDb: 3),
        throwsArgumentError,
      );
      expect(
        () => BiquadFilter.peaking(sampleRate: 44100, freqHz: 23000, gainDb: 3),
        throwsArgumentError,
      );
      expect(
        () => BiquadFilter.highShelf(sampleRate: 44100, freqHz: 6000, gainDb: 3, q: 0),
        throwsArgumentError,
      );
    });

    test('синтез детермінований для однакових параметрів', () {
      const req = SynthRequest(
        melodyId: 'kozak',
        timbre: TimbreType.piano,
        lowDb: 2.0,
        midDb: -1.0,
        highDb: 3.0,
        reverbMix: 0.35,
        tailSeconds: 0.3,
      );
      final a = synthesizeMelody(req);
      final b = synthesizeMelody(req);
      expect(a.wavBytes, equals(b.wavBytes));
      expect(a.rms, equals(b.rms));
      expect(a.peak, equals(b.peak));
    });

    test('стерео-реверберація Шрьодера реально додає хвіст після імпульсу', () {
      const n = 22050;
      final dryL = Float64List(n);
      final dryR = Float64List(n);
      final wetL = Float64List(n);
      final wetR = Float64List(n);
      dryL[100] = 0.9;
      dryR[100] = 0.9;
      wetL[100] = 0.9;
      wetR[100] = 0.9;

      applyStereoReverb(left: dryL, right: dryR, mix: 0.0);
      applyStereoReverb(left: wetL, right: wetR, mix: 0.8);

      var dryTail = 0.0;
      var wetTail = 0.0;
      for (var i = 2000; i < n; i++) {
        dryTail += dryL[i] * dryL[i] + dryR[i] * dryR[i];
        wetTail += wetL[i] * wetL[i] + wetR[i] * wetR[i];
      }
      expect(dryTail, equals(0.0));
      expect(wetTail, greaterThan(0.01));
    });

    test('аналітична АЧХ magnitudeDbAt та eqMagnitudeResponseDb збігаються з RBJ-фільтрами', () {
      final lowBoost = BiquadFilter.lowShelf(
        sampleRate: 44100,
        freqHz: 120,
        gainDb: 9.0,
      );
      expect(lowBoost.magnitudeDbAt(30), closeTo(9.0, 0.35));
      expect(lowBoost.magnitudeDbAt(10000), closeTo(0.0, 0.15));

      final midPeak = BiquadFilter.peaking(
        sampleRate: 44100,
        freqHz: 1000,
        gainDb: -6.0,
        q: 1.0,
      );
      expect(midPeak.magnitudeDbAt(1000), closeTo(-6.0, 0.05));
      expect(midPeak.magnitudeDbAt(60), closeTo(0.0, 0.15));

      final highShelf = BiquadFilter.highShelf(
        sampleRate: 44100,
        freqHz: 6000,
        gainDb: 6.0,
      );
      expect(highShelf.magnitudeDbAt(16000), closeTo(6.0, 0.35));
      expect(highShelf.magnitudeDbAt(120), closeTo(0.0, 0.1));

      const eq = EqSettings(lowDb: 7.0, midDb: -1.0, highDb: 3.0);
      expect(eqMagnitudeResponseDb(eq, 40), greaterThan(5.5));
      expect(eqMagnitudeResponseDb(eq, 1000), lessThan(0.0));
      expect(eqMagnitudeResponseDb(eq, 15000), greaterThan(2.0));

      // A/B обхід EQ дає рівно 0 дБ по всьому спектру
      final bypassed = eq.copyWith(bypassEq: true);
      expect(eqMagnitudeResponseDb(bypassed, 40), equals(0.0));
      expect(eqMagnitudeResponseDb(bypassed, 1000), equals(0.0));
      expect(eqMagnitudeResponseDb(bypassed, 15000), equals(0.0));
      // Положення повзунків зберігається
      expect(bypassed.lowDb, equals(7.0));
      expect(bypassed.midDb, equals(-1.0));
      expect(bypassed.highDb, equals(3.0));
    });

    test('телеметрія калібрування (peakDbfs, rmsDbfs, crestFactor, headroom, limiter)', () {
      final clean = synthesizeMelody(
        const SynthRequest(
          melodyId: 'nich',
          timbre: TimbreType.sopilka,
          lowDb: 0,
          midDb: 0,
          highDb: 0,
          reverbMix: 0.15,
          tailSeconds: 0.3,
        ),
      );
      expect(clean.peakDbfs, lessThan(0.0));
      expect(clean.rmsDbfs, lessThan(clean.peakDbfs));
      expect(
        clean.crestFactorDb,
        closeTo(clean.peakDbfs - clean.rmsDbfs, 0.01),
      );
      expect(clean.headroomDb, closeTo(-clean.peakDbfs, 0.01));

      // З екстремальним +12/+12/+12 дБ підсиленням запас до кліпінгу лишається безпечним,
      // а RMS реально зростає порівняно з плоским сигналом
      final flatCheck = synthesizeMelody(
        const SynthRequest(
          melodyId: 'kalyna',
          timbre: TimbreType.piano,
          lowDb: 0,
          midDb: 0,
          highDb: 0,
          reverbMix: 0.2,
          tailSeconds: 0.2,
        ),
      );
      final boostedCheck = synthesizeMelody(
        const SynthRequest(
          melodyId: 'kalyna',
          timbre: TimbreType.piano,
          lowDb: 12,
          midDb: 12,
          highDb: 12,
          reverbMix: 0.2,
          tailSeconds: 0.2,
        ),
      );
      expect(boostedCheck.headroomDb, greaterThan(0.4));
      expect(boostedCheck.peakDbfs, lessThanOrEqualTo(-0.4));
      expect(boostedCheck.rmsDbfs, greaterThan(flatCheck.rmsDbfs + 2.0));
      expect(boostedCheck.limiterEngaged, equals(boostedCheck.peak > 0.78));

      // bypassEq у SynthRequest дає точно такий самий WAV, як плоский EQ
      final flat = synthesizeMelody(
        const SynthRequest(
          melodyId: 'shchedryk',
          timbre: TimbreType.bandura,
          lowDb: 0,
          midDb: 0,
          highDb: 0,
          reverbMix: 0.2,
          tailSeconds: 0.2,
        ),
      );
      final bypassed = synthesizeMelody(
        const SynthRequest(
          melodyId: 'shchedryk',
          timbre: TimbreType.bandura,
          lowDb: 12,
          midDb: -12,
          highDb: 9,
          reverbMix: 0.2,
          bypassEq: true,
          tailSeconds: 0.2,
        ),
      );
      expect(bypassed.wavBytes, equals(flat.wavBytes));
    });

    test('renderTimbrePreviewWav генерує валідний 0.85с WAV, різний для 3 тембрів', () {
      final b = renderTimbrePreviewWav(TimbreType.bandura);
      final s = renderTimbrePreviewWav(TimbreType.sopilka);
      final p = renderTimbrePreviewWav(TimbreType.piano);

      for (final wav in <Uint8List>[b, s, p]) {
        expect(_readAscii(wav, 0, 4), 'RIFF');
        expect(_readAscii(wav, 8, 4), 'WAVE');
        final view = ByteData.sublistView(wav);
        expect(view.getUint16(22, Endian.little), 2);
        expect(view.getUint32(24, Endian.little), 44100);
        expect(view.getUint16(34, Endian.little), 16);
        final dataSize = view.getUint32(40, Endian.little);
        final seconds = dataSize / 176400.0;
        expect(seconds, closeTo(0.85, 0.02));
      }
      expect(b, isNot(equals(s)));
      expect(b, isNot(equals(p)));
      expect(s, isNot(equals(p)));
    });
  });
}
