/// Доступні тембри pure-Dart DSP-синтезатора.
enum TimbreType {
  bandura('bandura', 'Бандура', 'Щипкові обертони і теплий дерев’яний резонанс'),
  sopilka('sopilka', 'Сопілка', 'Співочий дерев’яний тон із легким диханням'),
  piano('piano', 'Фортепіано', 'Ясний удар молоточка та глибокий сустейн');

  const TimbreType(this.id, this.label, this.description);

  final String id;
  final String label;
  final String description;

  static TimbreType fromId(String? value) {
    for (final timbre in values) {
      if (timbre.id == value) {
        return timbre;
      }
    }
    return TimbreType.bandura;
  }
}

/// Режим повторення відтворення.
enum RepeatMode {
  off('Вимкнено'),
  all('Повторювати список'),
  one('Повторювати трек');

  const RepeatMode(this.label);

  final String label;

  RepeatMode next() {
    return switch (this) {
      RepeatMode.off => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.off,
    };
  }
}

/// Режим візуалізатора `CustomPainter`.
enum VisualizerMode {
  spectrum('spectrum', 'Спектр'),
  wave('wave', 'Хвиля'),
  both('both', 'Обидва');

  const VisualizerMode(this.id, this.label);

  final String id;
  final String label;

  static VisualizerMode fromId(String? value) {
    for (final mode in values) {
      if (mode.id == value) {
        return mode;
      }
    }
    return VisualizerMode.both;
  }
}

/// Фільтр бібліотеки треків.
enum LibraryFilter {
  all('Усі'),
  favorites('Улюблені'),
  builtin('Народні'),
  local('Локальні');

  const LibraryFilter(this.label);

  final String label;
}

/// Пресет 3-смугового biquad еквалайзера.
class EqPreset {
  const EqPreset({
    required this.id,
    required this.label,
    required this.lowDb,
    required this.midDb,
    required this.highDb,
  });

  final String id;
  final String label;
  final double lowDb;
  final double midDb;
  final double highDb;
}

/// П'ять базових пресетів еквалайзера.
const List<EqPreset> kEqPresets = <EqPreset>[
  EqPreset(id: 'flat', label: 'Плоский', lowDb: 0, midDb: 0, highDb: 0),
  EqPreset(id: 'bandura', label: 'Бандура', lowDb: 2.0, midDb: 1.5, highDb: 4.0),
  EqPreset(
    id: 'deep_bass',
    label: 'Глибокий бас',
    lowDb: 7.0,
    midDb: -1.0,
    highDb: 1.0,
  ),
  EqPreset(id: 'vocal', label: 'Вокал', lowDb: -2.0, midDb: 5.0, highDb: 2.0),
  EqPreset(
    id: 'acoustic',
    label: 'Акустика',
    lowDb: 3.0,
    midDb: 0.5,
    highDb: 3.5,
  ),
];

/// Параметри 3-смугового biquad EQ (120 Гц, 1 кГц, 6 кГц) та реверберації.
class EqSettings {
  const EqSettings({
    this.lowDb = 0.0,
    this.midDb = 0.0,
    this.highDb = 0.0,
    this.reverbMix = 0.25,
    this.presetId = 'flat',
  });

  final double lowDb;
  final double midDb;
  final double highDb;
  final double reverbMix;
  final String presetId;

  bool get isFlat =>
      lowDb.abs() < 0.05 && midDb.abs() < 0.05 && highDb.abs() < 0.05;

  String get cacheKey =>
      '${lowDb.toStringAsFixed(1)}_${midDb.toStringAsFixed(1)}_'
      '${highDb.toStringAsFixed(1)}_${reverbMix.toStringAsFixed(2)}';

  static double _finiteClamp(
    double value,
    double min,
    double max, {
    double fallback = 0.0,
  }) {
    if (!value.isFinite) return fallback;
    return value.clamp(min, max).toDouble();
  }

  EqSettings copyWith({
    double? lowDb,
    double? midDb,
    double? highDb,
    double? reverbMix,
    String? presetId,
  }) {
    final nextLow = _finiteClamp(lowDb ?? this.lowDb, -12.0, 12.0);
    final nextMid = _finiteClamp(midDb ?? this.midDb, -12.0, 12.0);
    final nextHigh = _finiteClamp(highDb ?? this.highDb, -12.0, 12.0);
    final nextReverb = _finiteClamp(
      reverbMix ?? this.reverbMix,
      0.0,
      1.0,
      fallback: 0.25,
    );
    final resolvedPreset = presetId ?? _matchPreset(nextLow, nextMid, nextHigh);
    return EqSettings(
      lowDb: nextLow,
      midDb: nextMid,
      highDb: nextHigh,
      reverbMix: nextReverb,
      presetId: resolvedPreset,
    );
  }

  EqSettings applyPreset(EqPreset preset) {
    return EqSettings(
      lowDb: preset.lowDb,
      midDb: preset.midDb,
      highDb: preset.highDb,
      reverbMix: reverbMix,
      presetId: preset.id,
    );
  }

  static String _matchPreset(double low, double mid, double high) {
    for (final preset in kEqPresets) {
      if ((preset.lowDb - low).abs() < 0.05 &&
          (preset.midDb - mid).abs() < 0.05 &&
          (preset.highDb - high).abs() < 0.05) {
        return preset.id;
      }
    }
    return 'custom';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EqSettings &&
          lowDb == other.lowDb &&
          midDb == other.midDb &&
          highDb == other.highDb &&
          reverbMix == other.reverbMix &&
          presetId == other.presetId;

  @override
  int get hashCode => Object.hash(lowDb, midDb, highDb, reverbMix, presetId);
}

/// Модель композиції (вбудованої української мелодії або локального файлу).
class KobzarTrack {
  const KobzarTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    required this.isBuiltin,
    required this.formatLabel,
    this.coverAsset,
    this.filePath,
    this.melodyId,
    this.bpm,
    this.timeSignature,
    this.musicalKey,
    this.lyrics = const <String>[],
    this.description,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final Duration duration;
  final bool isBuiltin;
  final String formatLabel;
  final String? coverAsset;
  final String? filePath;
  final String? melodyId;
  final int? bpm;
  final String? timeSignature;
  final String? musicalKey;
  final List<String> lyrics;
  final String? description;

  /// Форматує тривалість у вигляд `MM:SS`.
  static String formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds.clamp(0, 359999);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  KobzarTrack copyWith({Duration? duration}) {
    return KobzarTrack(
      id: id,
      title: title,
      artist: artist,
      album: album,
      duration: duration ?? this.duration,
      isBuiltin: isBuiltin,
      formatLabel: formatLabel,
      coverAsset: coverAsset,
      filePath: filePath,
      melodyId: melodyId,
      bpm: bpm,
      timeSignature: timeSignature,
      musicalKey: musicalKey,
      lyrics: lyrics,
      description: description,
    );
  }
}
