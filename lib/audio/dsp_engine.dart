import 'dart:math' as math;
import 'dart:typed_data';

import '../models/track.dart';
import 'melodies.dart';

const int kSampleRate = 44100;
const int kChannels = 2;
const int kBitsPerSample = 16;
const int kBytesPerSample = kBitsPerSample ~/ 8;
const int kBlockAlign = kChannels * kBytesPerSample;
const int kByteRate = kSampleRate * kBlockAlign; // 176400

const int kSinTableSize = 4096;
const int kSinTableMask = kSinTableSize - 1;
final Float64List _sinTable = _buildSinTable();

Float64List _buildSinTable() {
  final table = Float64List(kSinTableSize);
  const step = 2.0 * math.pi / kSinTableSize;
  for (var i = 0; i < kSinTableSize; i++) {
    table[i] = math.sin(i * step);
  }
  return table;
}

@pragma('vm:prefer-inline')
double _fastSin(double phaseNormalized) {
  final idx = (phaseNormalized * kSinTableSize).floor() & kSinTableMask;
  return _sinTable[idx];
}

/// Запит на синтез треку, безпечний для передачі в `Isolate.run`.
class SynthRequest {
  const SynthRequest({
    required this.melodyId,
    required this.timbre,
    required this.lowDb,
    required this.midDb,
    required this.highDb,
    required this.reverbMix,
    this.bypassEq = false,
    this.tailSeconds = 1.6,
  });

  final String melodyId;
  final TimbreType timbre;
  final double lowDb;
  final double midDb;
  final double highDb;
  final double reverbMix;
  final bool bypassEq;
  final double tailSeconds;

  double get effectiveLowDb => bypassEq ? 0.0 : lowDb;
  double get effectiveMidDb => bypassEq ? 0.0 : midDb;
  double get effectiveHighDb => bypassEq ? 0.0 : highDb;

  String get cacheKey =>
      '$melodyId|${timbre.id}|${effectiveLowDb.toStringAsFixed(1)}|'
      '${effectiveMidDb.toStringAsFixed(1)}|${effectiveHighDb.toStringAsFixed(1)}|'
      '${reverbMix.toStringAsFixed(2)}';
}

/// Псевдонім типу результату синтезу для сумісності модулів калібрування.
typedef DspRenderResult = SynthResult;

/// Результат синтезу: WAV-байти, виміряні характеристики калібрування та кадри візуалізатора.
class SynthResult {
  const SynthResult({
    required this.wavBytes,
    required this.duration,
    required this.rms,
    required this.peak,
    required this.frameDurationMs,
    required this.spectrumFrames,
    required this.waveformFrames,
    this.limiterEngaged = false,
  });

  final Uint8List wavBytes;
  final Duration duration;
  final double rms;
  final double peak;
  final int frameDurationMs;
  final List<Float32List> spectrumFrames;
  final List<Float32List> waveformFrames;

  /// Чи спрацював м'який лімітер або захисне масштабування піку під час рендеру.
  final bool limiterEngaged;

  double get rmsDbfs =>
      rms.isFinite && rms > 1e-6 ? 20.0 * math.log(rms) / math.ln10 : -96.0;
  double get peakDbfs =>
      peak.isFinite && peak > 1e-6 ? 20.0 * math.log(peak) / math.ln10 : -96.0;

  /// Крест-фактор (`Peak - RMS`) у дБ.
  double get crestFactorDb => (peakDbfs - rmsDbfs).clamp(0.0, 96.0).toDouble();

  /// Запас до цифрового кліпінгу (`0 dBFS - Peak`) у дБ.
  double get headroomDb => math.max(0.0, -peakDbfs);

  /// Псевдоніми для зворотної сумісності.
  double get rmsDb => rmsDbfs;
  double get peakDb => peakDbfs;
}

/// Біквадратний IIR-фільтр (Direct Form II Transposed, Audio EQ Cookbook).
class BiquadFilter {
  BiquadFilter._(this._b0, this._b1, this._b2, this._a1, this._a2);

  final double _b0;
  final double _b1;
  final double _b2;
  final double _a1;
  final double _a2;

  double _z1 = 0.0;
  double _z2 = 0.0;

  static BiquadFilter _safeFromCoeffs(
    double b0,
    double b1,
    double b2,
    double a0,
    double a1,
    double a2,
  ) {
    if (!a0.isFinite || a0.abs() < 1e-12) {
      return BiquadFilter._(1.0, 0.0, 0.0, 0.0, 0.0);
    }
    final nb0 = b0 / a0;
    final nb1 = b1 / a0;
    final nb2 = b2 / a0;
    final na1 = a1 / a0;
    final na2 = a2 / a0;
    if (!nb0.isFinite ||
        !nb1.isFinite ||
        !nb2.isFinite ||
        !na1.isFinite ||
        !na2.isFinite) {
      return BiquadFilter._(1.0, 0.0, 0.0, 0.0, 0.0);
    }
    return BiquadFilter._(nb0, nb1, nb2, na1, na2);
  }

  static void _validateParams(double sampleRate, double freqHz, double q) {
    if (!sampleRate.isFinite || sampleRate <= 0.0) {
      throw ArgumentError.value(sampleRate, 'sampleRate', 'Must be finite > 0');
    }
    if (!freqHz.isFinite || freqHz <= 0.0 || freqHz >= sampleRate * 0.5) {
      throw ArgumentError.value(
        freqHz,
        'freqHz',
        'Must be finite and within (0, sampleRate / 2)',
      );
    }
    if (!q.isFinite || q <= 0.0) {
      throw ArgumentError.value(q, 'q', 'Must be finite > 0');
    }
  }

  factory BiquadFilter.lowShelf({
    required double sampleRate,
    required double freqHz,
    required double gainDb,
    double q = 0.70710678,
  }) {
    _validateParams(sampleRate, freqHz, q);
    final safeGain = gainDb.isFinite ? gainDb.clamp(-24.0, 24.0).toDouble() : 0.0;
    final a = math.pow(10.0, safeGain / 40.0).toDouble();
    final w0 = 2.0 * math.pi * freqHz / sampleRate;
    final cosW0 = math.cos(w0);
    final sinW0 = math.sin(w0);
    final alpha = sinW0 / (2.0 * q);
    final twoSqrtAAlpha = 2.0 * math.sqrt(a) * alpha;

    final b0 = a * ((a + 1.0) - (a - 1.0) * cosW0 + twoSqrtAAlpha);
    final b1 = 2.0 * a * ((a - 1.0) - (a + 1.0) * cosW0);
    final b2 = a * ((a + 1.0) - (a - 1.0) * cosW0 - twoSqrtAAlpha);
    final a0 = (a + 1.0) + (a - 1.0) * cosW0 + twoSqrtAAlpha;
    final a1 = -2.0 * ((a - 1.0) + (a + 1.0) * cosW0);
    final a2 = (a + 1.0) + (a - 1.0) * cosW0 - twoSqrtAAlpha;

    return _safeFromCoeffs(b0, b1, b2, a0, a1, a2);
  }

  factory BiquadFilter.peaking({
    required double sampleRate,
    required double freqHz,
    required double gainDb,
    double q = 1.0,
  }) {
    _validateParams(sampleRate, freqHz, q);
    final safeGain = gainDb.isFinite ? gainDb.clamp(-24.0, 24.0).toDouble() : 0.0;
    final a = math.pow(10.0, safeGain / 40.0).toDouble();
    final w0 = 2.0 * math.pi * freqHz / sampleRate;
    final cosW0 = math.cos(w0);
    final sinW0 = math.sin(w0);
    final alpha = sinW0 / (2.0 * q);

    final b0 = 1.0 + alpha * a;
    final b1 = -2.0 * cosW0;
    final b2 = 1.0 - alpha * a;
    final a0 = 1.0 + alpha / a;
    final a1 = -2.0 * cosW0;
    final a2 = 1.0 - alpha / a;

    return _safeFromCoeffs(b0, b1, b2, a0, a1, a2);
  }

  factory BiquadFilter.highShelf({
    required double sampleRate,
    required double freqHz,
    required double gainDb,
    double q = 0.70710678,
  }) {
    _validateParams(sampleRate, freqHz, q);
    final safeGain = gainDb.isFinite ? gainDb.clamp(-24.0, 24.0).toDouble() : 0.0;
    final a = math.pow(10.0, safeGain / 40.0).toDouble();
    final w0 = 2.0 * math.pi * freqHz / sampleRate;
    final cosW0 = math.cos(w0);
    final sinW0 = math.sin(w0);
    final alpha = sinW0 / (2.0 * q);
    final twoSqrtAAlpha = 2.0 * math.sqrt(a) * alpha;

    final b0 = a * ((a + 1.0) + (a - 1.0) * cosW0 + twoSqrtAAlpha);
    final b1 = -2.0 * a * ((a - 1.0) + (a + 1.0) * cosW0);
    final b2 = a * ((a + 1.0) + (a - 1.0) * cosW0 - twoSqrtAAlpha);
    final a0 = (a + 1.0) - (a - 1.0) * cosW0 + twoSqrtAAlpha;
    final a1 = 2.0 * ((a - 1.0) - (a + 1.0) * cosW0);
    final a2 = (a + 1.0) - (a - 1.0) * cosW0 - twoSqrtAAlpha;

    return _safeFromCoeffs(b0, b1, b2, a0, a1, a2);
  }

  /// Точна аналітична АЧХ `20 * log10(|H(e^{jω})|)` у дБ на частоті [freqHz].
  double magnitudeDbAt(double freqHz, {double sampleRate = 44100.0}) {
    if (!freqHz.isFinite || freqHz <= 0.0 || !sampleRate.isFinite || sampleRate <= 0.0) {
      return 0.0;
    }
    final nyquist = sampleRate * 0.5;
    final clampedFreq = freqHz.clamp(1.0, nyquist * 0.999).toDouble();
    final w = 2.0 * math.pi * clampedFreq / sampleRate;
    final cosW = math.cos(w);
    final sinW = math.sin(w);
    final cos2W = math.cos(2.0 * w);
    final sin2W = math.sin(2.0 * w);

    final numRe = _b0 + _b1 * cosW + _b2 * cos2W;
    final numIm = -_b1 * sinW - _b2 * sin2W;
    final denRe = 1.0 + _a1 * cosW + _a2 * cos2W;
    final denIm = -_a1 * sinW - _a2 * sin2W;

    final numMagSq = numRe * numRe + numIm * numIm;
    final denMagSq = denRe * denRe + denIm * denIm;
    if (!denMagSq.isFinite || denMagSq < 1e-18) {
      return 0.0;
    }
    final magSq = numMagSq / denMagSq;
    if (!magSq.isFinite || magSq < 1e-12) {
      return -120.0;
    }
    return 10.0 * math.log(magSq) / math.ln10;
  }

  @pragma('vm:prefer-inline')
  double process(double x) {
    final safeX = x.isFinite ? x : 0.0;
    final y = _b0 * safeX + _z1;
    _z1 = _b1 * safeX - _a1 * y + _z2;
    _z2 = _b2 * safeX - _a2 * y;
    return y.isFinite ? y : 0.0;
  }
}

/// Обчислює точну сумарну аналітичну АЧХ 3-смугового EQ (у дБ) на частоті [freqHz]
/// із тих самих коефіцієнтів RBJ, що й аудіообробка.
double eqMagnitudeResponseDb(
  EqSettings eq,
  double freqHz, {
  double sampleRate = 44100.0,
}) {
  if (eq.bypassEq) return 0.0;
  final safeLow = eq.lowDb.isFinite ? eq.lowDb.clamp(-12.0, 12.0).toDouble() : 0.0;
  final safeMid = eq.midDb.isFinite ? eq.midDb.clamp(-12.0, 12.0).toDouble() : 0.0;
  final safeHigh = eq.highDb.isFinite ? eq.highDb.clamp(-12.0, 12.0).toDouble() : 0.0;

  var totalDb = 0.0;
  if (safeLow.abs() >= 0.05) {
    totalDb += BiquadFilter.lowShelf(
      sampleRate: sampleRate,
      freqHz: 120.0,
      gainDb: safeLow,
    ).magnitudeDbAt(freqHz, sampleRate: sampleRate);
  }
  if (safeMid.abs() >= 0.05) {
    totalDb += BiquadFilter.peaking(
      sampleRate: sampleRate,
      freqHz: 1000.0,
      gainDb: safeMid,
      q: 1.0,
    ).magnitudeDbAt(freqHz, sampleRate: sampleRate);
  }
  if (safeHigh.abs() >= 0.05) {
    totalDb += BiquadFilter.highShelf(
      sampleRate: sampleRate,
      freqHz: 6000.0,
      gainDb: safeHigh,
    ).magnitudeDbAt(freqHz, sampleRate: sampleRate);
  }
  return totalDb.isFinite ? totalDb : 0.0;
}

class _CombFilter {
  _CombFilter(int delaySamples, this.feedback, this.damp)
    : _buffer = Float64List(delaySamples),
      _length = delaySamples;

  final Float64List _buffer;
  final int _length;
  final double feedback;
  final double damp;
  int _idx = 0;
  double _filterStore = 0.0;

  @pragma('vm:prefer-inline')
  double process(double input) {
    final output = _buffer[_idx];
    _filterStore = output * (1.0 - damp) + _filterStore * damp;
    _buffer[_idx] = input + _filterStore * feedback;
    _idx++;
    if (_idx >= _length) {
      _idx = 0;
    }
    return output;
  }
}

class _AllpassFilter {
  _AllpassFilter(int delaySamples, this.feedback)
    : _buffer = Float64List(delaySamples),
      _length = delaySamples;

  final Float64List _buffer;
  final int _length;
  final double feedback;
  int _idx = 0;

  @pragma('vm:prefer-inline')
  double process(double input) {
    final buffered = _buffer[_idx];
    final output = -input + buffered;
    _buffer[_idx] = input + buffered * feedback;
    _idx++;
    if (_idx >= _length) {
      _idx = 0;
    }
    return output;
  }
}

/// Застосовує 3-смуговий biquad EQ (120 Гц / 1 кГц / 6 кГц) до стереобуферів.
void applyThreeBandEq({
  required Float64List left,
  required Float64List right,
  required double lowDb,
  required double midDb,
  required double highDb,
  double sampleRate = 44100.0,
}) {
  if (left.length != right.length) {
    throw ArgumentError('Stereo buffers must have equal length');
  }
  final safeLow = lowDb.isFinite ? lowDb.clamp(-12.0, 12.0).toDouble() : 0.0;
  final safeMid = midDb.isFinite ? midDb.clamp(-12.0, 12.0).toDouble() : 0.0;
  final safeHigh = highDb.isFinite ? highDb.clamp(-12.0, 12.0).toDouble() : 0.0;
  final hasLow = safeLow.abs() >= 0.05;
  final hasMid = safeMid.abs() >= 0.05;
  final hasHigh = safeHigh.abs() >= 0.05;
  if (!hasLow && !hasMid && !hasHigh) {
    return;
  }

  final lowL = BiquadFilter.lowShelf(
    sampleRate: sampleRate,
    freqHz: 120.0,
    gainDb: safeLow,
  );
  final lowR = BiquadFilter.lowShelf(
    sampleRate: sampleRate,
    freqHz: 120.0,
    gainDb: safeLow,
  );
  final midL = BiquadFilter.peaking(
    sampleRate: sampleRate,
    freqHz: 1000.0,
    gainDb: safeMid,
    q: 1.0,
  );
  final midR = BiquadFilter.peaking(
    sampleRate: sampleRate,
    freqHz: 1000.0,
    gainDb: safeMid,
    q: 1.0,
  );
  final highL = BiquadFilter.highShelf(
    sampleRate: sampleRate,
    freqHz: 6000.0,
    gainDb: safeHigh,
  );
  final highR = BiquadFilter.highShelf(
    sampleRate: sampleRate,
    freqHz: 6000.0,
    gainDb: safeHigh,
  );

  final n = left.length;
  for (var i = 0; i < n; i++) {
    var l = left[i];
    var r = right[i];
    if (hasLow) {
      l = lowL.process(l);
      r = lowR.process(r);
    }
    if (hasMid) {
      l = midL.process(l);
      r = midR.process(r);
    }
    if (hasHigh) {
      l = highL.process(l);
      r = highR.process(r);
    }
    left[i] = l;
    right[i] = r;
  }
}

/// Застосовує стерео-реверберацію Шрьодера (4 comb + 2 allpass на канал).
void applyStereoReverb({
  required Float64List left,
  required Float64List right,
  required double mix,
}) {
  if (left.length != right.length) {
    throw ArgumentError('Stereo buffers must have equal length');
  }
  final wet = mix.isFinite ? mix.clamp(0.0, 1.0).toDouble() : 0.0;
  if (wet < 0.005) {
    return;
  }
  final dry = 1.0 - wet * 0.42;
  const spread = 23;

  final combsL = <_CombFilter>[
    _CombFilter(1557, 0.80, 0.22),
    _CombFilter(1617, 0.78, 0.24),
    _CombFilter(1491, 0.81, 0.21),
    _CombFilter(1422, 0.79, 0.23),
  ];
  final combsR = <_CombFilter>[
    _CombFilter(1557 + spread, 0.80, 0.22),
    _CombFilter(1617 + spread, 0.78, 0.24),
    _CombFilter(1491 + spread, 0.81, 0.21),
    _CombFilter(1422 + spread, 0.79, 0.23),
  ];
  final allpassL = <_AllpassFilter>[
    _AllpassFilter(225, 0.5),
    _AllpassFilter(556, 0.5),
  ];
  final allpassR = <_AllpassFilter>[
    _AllpassFilter(225 + spread, 0.5),
    _AllpassFilter(556 + spread, 0.5),
  ];

  final n = left.length;
  for (var i = 0; i < n; i++) {
    final inL = left[i];
    final inR = right[i];
    final mono = (inL + inR) * 0.5;

    var outL = 0.0;
    var outR = 0.0;
    for (var c = 0; c < 4; c++) {
      outL += combsL[c].process(mono * 0.26);
      outR += combsR[c].process(mono * 0.26);
    }
    for (var a = 0; a < 2; a++) {
      outL = allpassL[a].process(outL);
      outR = allpassR[a].process(outR);
    }

    left[i] = inL * dry + outL * wet * 0.58;
    right[i] = inR * dry + outR * wet * 0.58;
  }
}

/// М'який лімітер без жорсткого кліпінгу та захистом від NaN/Infinity.
@pragma('vm:prefer-inline')
double _softLimit(double sample) {
  if (!sample.isFinite) {
    return 0.0;
  }
  final absVal = sample.abs();
  if (absVal <= 0.78) {
    return sample;
  }
  const knee = 0.78;
  const headroom = 0.96 - knee;
  final excess = absVal - knee;
  final compressed = knee + headroom * (excess / (excess + headroom));
  return sample >= 0.0 ? compressed : -compressed;
}

/// Кодує стереобуфери у стандартний RIFF/WAVE 16-bit 44.1 kHz PCM.
Uint8List encodePcm16StereoWav(Float64List left, Float64List right) {
  if (left.length != right.length) {
    throw ArgumentError('Stereo buffers must have equal length');
  }
  final sampleCount = left.length;
  final dataSize = sampleCount * kBlockAlign;
  final totalSize = 44 + dataSize;
  final bytes = Uint8List(totalSize);
  final view = ByteData.sublistView(bytes);

  // RIFF header
  bytes[0] = 0x52; // R
  bytes[1] = 0x49; // I
  bytes[2] = 0x46; // F
  bytes[3] = 0x46; // F
  view.setUint32(4, 36 + dataSize, Endian.little);
  bytes[8] = 0x57; // W
  bytes[9] = 0x41; // A
  bytes[10] = 0x56; // V
  bytes[11] = 0x45; // E

  // fmt chunk
  bytes[12] = 0x66; // f
  bytes[13] = 0x6D; // m
  bytes[14] = 0x74; // t
  bytes[15] = 0x20; // ' '
  view.setUint32(16, 16, Endian.little); // PCM chunk size
  view.setUint16(20, 1, Endian.little); // AudioFormat = PCM
  view.setUint16(22, kChannels, Endian.little);
  view.setUint32(24, kSampleRate, Endian.little);
  view.setUint32(28, kByteRate, Endian.little);
  view.setUint16(32, kBlockAlign, Endian.little);
  view.setUint16(34, kBitsPerSample, Endian.little);

  // data chunk
  bytes[36] = 0x64; // d
  bytes[37] = 0x61; // a
  bytes[38] = 0x74; // t
  bytes[39] = 0x61; // a
  view.setUint32(40, dataSize, Endian.little);

  var offset = 44;
  for (var i = 0; i < sampleCount; i++) {
    final rawL = left[i];
    final rawR = right[i];
    final safeL = rawL.isFinite ? rawL.clamp(-0.999, 0.999) : 0.0;
    final safeR = rawR.isFinite ? rawR.clamp(-0.999, 0.999) : 0.0;
    final l = (safeL * 32767.0).round();
    final r = (safeR * 32767.0).round();
    view.setInt16(offset, l, Endian.little);
    view.setInt16(offset + 2, r, Endian.little);
    offset += 4;
  }

  return bytes;
}

/// Синтезує повну українську мелодію у 16-bit 44.1 kHz stereo PCM WAV.
SynthResult synthesizeMelody(SynthRequest request) {
  final score =
      kMelodyScores[request.melodyId] ?? kMelodyScores.values.first;
  final beatsToSeconds = 60.0 / score.bpm;
  final totalSeconds = score.durationSeconds + request.tailSeconds;
  final totalSamples = (totalSeconds * kSampleRate).ceil();

  final left = Float64List(totalSamples);
  final right = Float64List(totalSamples);

  final rng = math.Random(request.melodyId.hashCode ^ request.timbre.index);

  for (final event in score.events) {
    final startSec = event.startBeat * beatsToSeconds;
    final durSec = event.durationBeats * beatsToSeconds;
    final startIdx = (startSec * kSampleRate).round();
    if (startIdx >= totalSamples) {
      continue;
    }

    if (event.role == VoiceRole.perc) {
      _renderPercussion(
        left: left,
        right: right,
        startIdx: startIdx,
        velocity: event.velocity,
        isLowDrum: event.midi < 55,
        rng: rng,
      );
      continue;
    }

    _renderTonalNote(
      left: left,
      right: right,
      startIdx: startIdx,
      durSec: durSec,
      freqHz: event.frequencyHz,
      velocity: event.velocity,
      pan: event.pan,
      role: event.role,
      timbre: request.timbre,
      rng: rng,
    );
  }

  // Легке загальне підсилення перед реверберацією/EQ
  const preGain = 0.56;
  for (var i = 0; i < totalSamples; i++) {
    left[i] *= preGain;
    right[i] *= preGain;
  }

  // 1) Стерео-реверберація Шрьодера
  applyStereoReverb(left: left, right: right, mix: request.reverbMix);

  // 2) Реальний 3-смуговий biquad EQ (120 Гц / 1 кГц / 6 кГц) з підтримкою A/B байпасу
  applyThreeBandEq(
    left: left,
    right: right,
    lowDb: request.effectiveLowDb,
    midDb: request.effectiveMidDb,
    highDb: request.effectiveHighDb,
  );

  // 3) Плавний fade-out у кінці + м'який лімітер + вимірювання RMS/Peak/Limiter
  final fadeOutSamples = math.min(totalSamples ~/ 8, (kSampleRate * 0.45).round());
  final fadeInSamples = math.min(totalSamples ~/ 16, (kSampleRate * 0.025).round());

  var sumSq = 0.0;
  var peak = 0.0;
  var limiterEngaged = false;

  for (var i = 0; i < totalSamples; i++) {
    var env = 1.0;
    if (i < fadeInSamples) {
      env = i / fadeInSamples;
    } else if (i > totalSamples - fadeOutSamples) {
      env = (totalSamples - i) / fadeOutSamples;
    }
    final rawL = left[i] * env;
    final rawR = right[i] * env;
    if (rawL.abs() > 0.78 || rawR.abs() > 0.78) {
      limiterEngaged = true;
    }
    final l = _softLimit(rawL);
    final r = _softLimit(rawR);
    left[i] = l;
    right[i] = r;
    sumSq += l * l + r * r;
    final absL = l.abs();
    final absR = r.abs();
    if (absL > peak) peak = absL;
    if (absR > peak) peak = absR;
  }

  // Гарантований захист від кліпінгу (Peak <= 0.94)
  if (peak > 0.94) {
    limiterEngaged = true;
    final scale = 0.92 / peak;
    for (var i = 0; i < totalSamples; i++) {
      left[i] *= scale;
      right[i] *= scale;
    }
    sumSq *= scale * scale;
    peak = 0.92;
  }

  final rms = math.sqrt(sumSq / (totalSamples * 2.0));

  // 4) Обчислення кадрів огинаючої енергії та хвилі для візуалізатора
  const frameDurationMs = 50;
  final samplesPerFrame = (kSampleRate * frameDurationMs) ~/ 1000;
  final frameCount = (totalSamples + samplesPerFrame - 1) ~/ samplesPerFrame;
  const spectrumBands = 24;
  const waveformPoints = 32;

  final spectrumFrames = List<Float32List>.generate(
    frameCount,
    (_) => Float32List(spectrumBands),
    growable: false,
  );
  final waveformFrames = List<Float32List>.generate(
    frameCount,
    (_) => Float32List(waveformPoints),
    growable: false,
  );

  // Для реалістичної карти частот будуємо паралельні смугові огинаючі через
  // три швидкі розділювальні фільтри (low/mid/high) + енергію похідної.
  var lpLow = 0.0;
  var lpMid = 0.0;
  const alphaLow = 0.032; // ~230 Гц
  const alphaMid = 0.24; // ~2200 Гц

  for (var f = 0; f < frameCount; f++) {
    final start = f * samplesPerFrame;
    final end = math.min(start + samplesPerFrame, totalSamples);
    final count = end - start;
    if (count <= 0) {
      continue;
    }

    final wf = waveformFrames[f];
    final sp = spectrumFrames[f];

    var lowEnergy = 0.0;
    var midEnergy = 0.0;
    var highEnergy = 0.0;
    var prev = 0.0;

    for (var i = start; i < end; i++) {
      final mono = (left[i] + right[i]) * 0.5;
      lpLow += alphaLow * (mono - lpLow);
      lpMid += alphaMid * (mono - lpMid);
      final bandLow = lpLow;
      final bandMid = lpMid - lpLow;
      final bandHigh = mono - lpMid + (mono - prev) * 0.35;
      prev = mono;

      lowEnergy += bandLow * bandLow;
      midEnergy += bandMid * bandMid;
      highEnergy += bandHigh * bandHigh;
    }

    // Даунсемплінг хвилі на 32 точки
    final step = count / waveformPoints;
    for (var p = 0; p < waveformPoints; p++) {
      final idx = math.min(start + (p * step).floor(), end - 1);
      wf[p] = ((left[idx] + right[idx]) * 0.5 * 2.1).clamp(-1.0, 1.0);
    }

    final eLow = math.sqrt(lowEnergy / count);
    final eMid = math.sqrt(midEnergy / count);
    final eHigh = math.sqrt(highEnergy / count);
    final phaseSeed = f * 0.37;

    for (var b = 0; b < spectrumBands; b++) {
      final t = b / (spectrumBands - 1);
      // Плавна інтерполяція між низькими, середніми й високими смугами
      final wLow = math.max(0.0, 1.0 - t * 2.1);
      final wHigh = math.max(0.0, (t - 0.45) * 1.9);
      final wMid = math.max(0.0, 1.0 - wLow * 0.85 - wHigh * 0.85);
      final raw = (eLow * wLow * 3.1 + eMid * wMid * 3.6 + eHigh * wHigh * 4.4);
      final texture =
          0.84 + 0.16 * math.sin(phaseSeed + b * 0.85) * math.cos(b * 0.41);
      final val = (raw * texture).clamp(0.0, 1.0);
      sp[b] = val;
    }
  }

  final wavBytes = encodePcm16StereoWav(left, right);

  return SynthResult(
    wavBytes: wavBytes,
    duration: Duration(milliseconds: (totalSamples * 1000 / kSampleRate).round()),
    rms: rms,
    peak: peak,
    frameDurationMs: frameDurationMs,
    spectrumFrames: spectrumFrames,
    waveformFrames: waveformFrames,
    limiterEngaged: limiterEngaged,
  );
}

/// Швидко синтезує короткий (0.85 с) арпеджіо-акорд `Gm` у вибраному тембрі
/// для миттєвого прослуховування характеру інструмента.
Uint8List renderTimbrePreviewWav(TimbreType timbre) {
  const durationSec = 0.85;
  final totalSamples = (durationSec * kSampleRate).ceil();
  final left = Float64List(totalSamples);
  final right = Float64List(totalSamples);
  final rng = math.Random(101 + timbre.index);

  // Гарний арпеджіо-акорд Gm: G3, Bb3, D4, G4 (з підсиленням сольної верхньої ноти)
  final notes = <(double startSec, double durSec, int midi, double vel, double pan, VoiceRole role)>[
    (0.00, 0.72, 55, 0.65, -0.35, VoiceRole.bass),
    (0.11, 0.62, 58, 0.62, -0.15, VoiceRole.harmony),
    (0.22, 0.56, 62, 0.66, 0.12, VoiceRole.harmony),
    (0.33, 0.50, 67, 0.82, 0.25, VoiceRole.melody),
  ];

  for (final n in notes) {
    final freqHz = 440.0 * math.pow(2.0, (n.$3 - 69) / 12.0);
    _renderTonalNote(
      left: left,
      right: right,
      startIdx: (n.$1 * kSampleRate).round(),
      durSec: n.$2,
      freqHz: freqHz,
      velocity: n.$4,
      pan: n.$5,
      role: n.$6,
      timbre: timbre,
      rng: rng,
    );
  }

  for (var i = 0; i < totalSamples; i++) {
    left[i] *= 0.72;
    right[i] *= 0.72;
  }

  applyStereoReverb(left: left, right: right, mix: 0.22);

  final fadeInSamples = (kSampleRate * 0.015).round();
  final fadeOutSamples = (kSampleRate * 0.16).round();
  var peak = 0.0;
  for (var i = 0; i < totalSamples; i++) {
    var env = 1.0;
    if (i < fadeInSamples) {
      env = i / fadeInSamples;
    } else if (i > totalSamples - fadeOutSamples) {
      env = (totalSamples - i) / fadeOutSamples;
    }
    final l = _softLimit(left[i] * env);
    final r = _softLimit(right[i] * env);
    left[i] = l;
    right[i] = r;
    final maxAbs = math.max(l.abs(), r.abs());
    if (maxAbs > peak) peak = maxAbs;
  }
  if (peak > 0.92) {
    final scale = 0.90 / peak;
    for (var i = 0; i < totalSamples; i++) {
      left[i] *= scale;
      right[i] *= scale;
    }
  }

  return encodePcm16StereoWav(left, right);
}

void _renderTonalNote({
  required Float64List left,
  required Float64List right,
  required int startIdx,
  required double durSec,
  required double freqHz,
  required double velocity,
  required double pan,
  required VoiceRole role,
  required TimbreType timbre,
  required math.Random rng,
}) {
  final totalSamples = left.length;

  // Характеристики огинаючої й гармонік для кожного тембру
  final double attackSec;
  final double releaseSec;
  final double decayRate;
  final double gainBase;

  switch (timbre) {
    case TimbreType.bandura:
      attackSec = role == VoiceRole.bass ? 0.008 : 0.004;
      releaseSec = role == VoiceRole.bass ? 0.65 : 0.52;
      decayRate = role == VoiceRole.bass ? 2.6 : 3.4;
      gainBase = role == VoiceRole.melody ? 0.46 : (role == VoiceRole.bass ? 0.34 : 0.25);
    case TimbreType.sopilka:
      attackSec = role == VoiceRole.melody ? 0.055 : 0.018;
      releaseSec = role == VoiceRole.melody ? 0.18 : 0.35;
      decayRate = role == VoiceRole.melody ? 0.45 : 2.8;
      gainBase = role == VoiceRole.melody ? 0.44 : (role == VoiceRole.bass ? 0.30 : 0.22);
    case TimbreType.piano:
      attackSec = 0.003;
      releaseSec = 0.32;
      decayRate = role == VoiceRole.bass ? 1.9 : 2.7;
      gainBase = role == VoiceRole.melody ? 0.45 : (role == VoiceRole.bass ? 0.36 : 0.26);
  }

  final noteSamples = ((durSec + releaseSec) * kSampleRate).round();
  final endIdx = math.min(startIdx + noteSamples, totalSamples);
  final activeSamples = endIdx - startIdx;
  if (activeSamples <= 0) {
    return;
  }

  final attackSamples = math.max(1, (attackSec * kSampleRate).round());
  final sustainEndSample = (durSec * kSampleRate).round();
  final invSr = 1.0 / kSampleRate;

  // Стерео панорамування (equal-power)
  final panNorm = (pan.clamp(-1.0, 1.0) + 1.0) * 0.25 * math.pi;
  final panL = math.cos(panNorm) * velocity * gainBase;
  final panR = math.sin(panNorm) * velocity * gainBase;

  var phase = rng.nextDouble();
  final phaseDetune = rng.nextDouble();
  final detuneRatio = timbre == TimbreType.piano ? 1.0018 : 1.0026;
  var p2 = phaseDetune;

  for (var i = 0; i < activeSamples; i++) {
    final t = i * invSr;
    double env;
    if (i < attackSamples) {
      env = i / attackSamples;
    } else if (i < sustainEndSample) {
      env = math.exp(-decayRate * t);
    } else {
      final relT = (i - sustainEndSample) / (releaseSec * kSampleRate);
      final holdEnv = math.exp(-decayRate * durSec);
      env = holdEnv * math.max(0.0, 1.0 - relT) * math.max(0.0, 1.0 - relT);
    }

    double sample;
    final freqInst = (timbre == TimbreType.sopilka && role == VoiceRole.melody)
        ? freqHz * (1.0 + 0.0045 * _fastSin(t * 5.2) * math.min(1.0, t * 4.0))
        : freqHz;

    if (timbre == TimbreType.bandura) {
      // Бандура: дзвінкі щипкові обертони з швидшим затуханням верхніх гармонік
      final h2Decay = math.exp(-4.2 * t);
      final h3Decay = math.exp(-6.5 * t);
      final h4Decay = math.exp(-9.0 * t);
      final body =
          _fastSin(phase) * 0.62 +
          _fastSin(phase * 2.0) * 0.30 * h2Decay +
          _fastSin(phase * 3.0) * 0.16 * h3Decay +
          _fastSin(phase * 4.0) * 0.09 * h4Decay +
          _fastSin(p2) * 0.12 * math.exp(-2.8 * t);
      // Легкий щипок на початку
      final pluck = t < 0.012
          ? (rng.nextDouble() * 2.0 - 1.0) * (1.0 - t / 0.012) * 0.14
          : 0.0;
      sample = body + pluck;
    } else if (timbre == TimbreType.sopilka) {
      if (role == VoiceRole.melody) {
        // Сопілка: чистий дерев'яний тон + легке дихання + вібрато
        final breath = (rng.nextDouble() * 2.0 - 1.0) *
            (t < 0.08 ? 0.12 * (1.0 - t / 0.08) : 0.025);
        sample =
            _fastSin(phase) * 0.78 +
            _fastSin(phase * 2.0) * 0.14 +
            _fastSin(phase * 3.0) * 0.06 +
            breath;
      } else {
        // М'який акомпанемент під сопілку
        sample =
            _fastSin(phase) * 0.70 +
            _fastSin(phase * 2.0) * 0.20 * math.exp(-3.5 * t) +
            _fastSin(phase * 3.0) * 0.08 * math.exp(-5.0 * t);
      }
    } else {
      // Фортепіано: удар молоточка + подвійна розлаштована струна + яскраві обертони
      final brightness = math.exp(-3.8 * t);
      final hammer = t < 0.008
          ? (rng.nextDouble() * 2.0 - 1.0) * (1.0 - t / 0.008) * 0.18
          : 0.0;
      sample =
          (_fastSin(phase) + _fastSin(p2)) * 0.34 +
          _fastSin(phase * 2.0) * 0.28 * brightness +
          _fastSin(phase * 3.0) * 0.15 * math.exp(-5.2 * t) +
          _fastSin(phase * 4.0) * 0.07 * math.exp(-7.5 * t) +
          hammer;
    }

    final val = sample * env;
    final idx = startIdx + i;
    left[idx] += val * panL;
    right[idx] += val * panR;

    final inc = freqInst * invSr;
    phase += inc;
    if (phase >= 1.0) phase -= phase.floorToDouble();
    p2 += inc * detuneRatio;
    if (p2 >= 1.0) p2 -= p2.floorToDouble();
  }
}

void _renderPercussion({
  required Float64List left,
  required Float64List right,
  required int startIdx,
  required double velocity,
  required bool isLowDrum,
  required math.Random rng,
}) {
  final totalSamples = left.length;
  final durSamples = ((isLowDrum ? 0.18 : 0.09) * kSampleRate).round();
  final endIdx = math.min(startIdx + durSamples, totalSamples);
  final invSr = 1.0 / kSampleRate;

  var phase = 0.0;
  for (var i = startIdx; i < endIdx; i++) {
    final t = (i - startIdx) * invSr;
    double val;
    if (isLowDrum) {
      // М'який бубон / басовий удар
      final freq = 115.0 * math.exp(-16.0 * t) + 52.0;
      phase += freq * invSr;
      if (phase >= 1.0) phase -= phase.floorToDouble();
      val = _fastSin(phase) * math.exp(-15.0 * t) * velocity * 0.65;
    } else {
      // Легка дерев'яна перкусія / тріскачка
      final noise = rng.nextDouble() * 2.0 - 1.0;
      val = noise * math.exp(-52.0 * t) * velocity * 0.28;
    }
    left[i] += val;
    right[i] += val;
  }
}
