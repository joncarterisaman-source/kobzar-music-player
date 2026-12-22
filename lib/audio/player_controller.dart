import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track.dart';
import 'dsp_engine.dart';
import 'melodies.dart';

const String _kPrefThemeDark = 'kobzar_theme_dark';
const String _kPrefTimbre = 'kobzar_timbre';
const String _kPrefLowDb = 'kobzar_eq_low';
const String _kPrefMidDb = 'kobzar_eq_mid';
const String _kPrefHighDb = 'kobzar_eq_high';
const String _kPrefReverb = 'kobzar_reverb_mix';
const String _kPrefVolume = 'kobzar_volume';
const String _kPrefFavorites = 'kobzar_favorites';
const String _kPrefVisualizerMode = 'kobzar_visualizer_mode';

/// Центральний контролер стану плеєра «Кобзар».
class PlayerController extends ChangeNotifier {
  PlayerController({this.enableAudioBackend = true}) {
    _tracks = List<KobzarTrack>.from(kBuiltinTracks);
    if (enableAudioBackend) {
      _player = AudioPlayer();
      _setupPlayerListeners();
    }
  }

  final bool enableAudioBackend;
  AudioPlayer? _player;
  SharedPreferences? _prefs;

  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];
  final Map<String, SynthResult> _synthCache = <String, SynthResult>{};
  final math.Random _rng = math.Random();

  List<KobzarTrack> _tracks = <KobzarTrack>[];
  List<KobzarTrack> get tracks => List<KobzarTrack>.unmodifiable(_tracks);

  int _currentIndex = 0;
  int get currentIndex => _currentIndex;
  KobzarTrack get currentTrack => _tracks[_currentIndex];

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  bool _isSynthesizing = false;
  bool get isSynthesizing => _isSynthesizing;

  bool _isExporting = false;
  bool get isExporting => _isExporting;

  Duration _position = Duration.zero;
  Duration get position => _position;

  Duration _duration = kBuiltinTracks.first.duration;
  Duration get duration => _duration;

  double _volume = 0.80;
  double get volume => _volume;
  double _volumeBeforeMute = 0.80;
  bool get isMuted => _volume <= 0.001;

  bool _shuffleEnabled = false;
  bool get shuffleEnabled => _shuffleEnabled;

  RepeatMode _repeatMode = RepeatMode.all;
  RepeatMode get repeatMode => _repeatMode;

  bool _isDarkTheme = true;
  bool get isDarkTheme => _isDarkTheme;
  ThemeMode get themeMode => _isDarkTheme ? ThemeMode.dark : ThemeMode.light;
  final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.dark);

  TimbreType _timbre = TimbreType.bandura;
  TimbreType get timbre => _timbre;

  EqSettings _eq = const EqSettings();
  EqSettings get eq => _eq;

  VisualizerMode _visualizerMode = VisualizerMode.both;
  VisualizerMode get visualizerMode => _visualizerMode;

  final Set<String> _favorites = <String>{};
  Set<String> get favorites => Set<String>.unmodifiable(_favorites);
  bool isFavorite(String trackId) => _favorites.contains(trackId);

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  LibraryFilter _filter = LibraryFilter.all;
  LibraryFilter get filter => _filter;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  SynthResult? _currentSynth;
  SynthResult? get currentSynth => _currentSynth;

  String? _activeTempWavPath;
  final Set<String> _ownedTempWavPaths = <String>{};
  int _synthGeneration = 0;
  Timer? _eqDebounceTimer;
  Timer? _statusClearTimer;
  bool _disposed = false;
  bool _initialized = false;
  bool get initialized => _initialized;

  /// Відфільтрований список треків з урахуванням пошуку та активного фільтра.
  List<KobzarTrack> get filteredTracks {
    final q = _searchQuery.trim().toLowerCase();
    return _tracks.where((track) {
      switch (_filter) {
        case LibraryFilter.all:
          break;
        case LibraryFilter.favorites:
          if (!_favorites.contains(track.id)) return false;
        case LibraryFilter.builtin:
          if (!track.isBuiltin) return false;
        case LibraryFilter.local:
          if (track.isBuiltin) return false;
      }
      if (q.isEmpty) return true;
      final inTitle = track.title.toLowerCase().contains(q);
      final inArtist = track.artist.toLowerCase().contains(q);
      final inAlbum = track.album.toLowerCase().contains(q);
      final inLyrics = track.lyrics.any((line) => line.toLowerCase().contains(q));
      return inTitle || inArtist || inAlbum || inLyrics;
    }).toList();
  }

  /// Індекс активного рядка тексту пісні (синхронізовано з позицією відтворення).
  int get activeLyricIndex {
    final lines = currentTrack.lyrics;
    if (lines.isEmpty || _duration.inMilliseconds <= 0) {
      return -1;
    }
    final nonEmptyIndices = <int>[];
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].trim().isNotEmpty) {
        nonEmptyIndices.add(i);
      }
    }
    if (nonEmptyIndices.isEmpty) return -1;
    final progress = (_position.inMilliseconds / _duration.inMilliseconds)
        .clamp(0.0, 0.9999);
    final pos = (progress * nonEmptyIndices.length).floor();
    return nonEmptyIndices[pos.clamp(0, nonEmptyIndices.length - 1)];
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      _prefs = await SharedPreferences.getInstance();
      _isDarkTheme = _prefs?.getBool(_kPrefThemeDark) ?? true;
      themeModeNotifier.value = themeMode;
      _timbre = TimbreType.fromId(_prefs?.getString(_kPrefTimbre));
      _visualizerMode =
          VisualizerMode.fromId(_prefs?.getString(_kPrefVisualizerMode));
      _volume = (_prefs?.getDouble(_kPrefVolume) ?? 0.80).clamp(0.0, 1.0);
      if (_volume > 0.05) _volumeBeforeMute = _volume;

      final low = _prefs?.getDouble(_kPrefLowDb) ?? 0.0;
      final mid = _prefs?.getDouble(_kPrefMidDb) ?? 0.0;
      final high = _prefs?.getDouble(_kPrefHighDb) ?? 0.0;
      final reverb = _prefs?.getDouble(_kPrefReverb) ?? 0.25;
      _eq = const EqSettings().copyWith(
        lowDb: low,
        midDb: mid,
        highDb: high,
        reverbMix: reverb,
      );

      final favList = _prefs?.getStringList(_kPrefFavorites) ?? const <String>[];
      _favorites
        ..clear()
        ..addAll(favList);
    } catch (_) {
      // Якщо сховище налаштувань недоступне, працюємо зі значеннями за замовчуванням.
    }

    if (enableAudioBackend) {
      unawaited(_cleanupStaleTempWavs());
    }

    if (enableAudioBackend && _player != null) {
      try {
        await _player!.setVolume(_volume);
        await _player!.setReleaseMode(ReleaseMode.stop);
      } catch (e) {
        if (!_disposed) {
          _setError('Не вдалося ініціалізувати аудіорушій: $e');
        }
      }
    }
    _safeNotify();
  }

  Future<void> _cleanupStaleTempWavs() async {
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
              entity.path != _activeTempWavPath) {
            await _deleteTempFileQuietly(entity.path);
          }
        }
      }
    } catch (_) {
      // Очищення залишків кешу не повинно блокувати запуск плеєра.
    }
  }

  Future<void> _deleteTempFileQuietly(String? path) async {
    if (path == null || path.isEmpty) return;
    _ownedTempWavPaths.remove(path);
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  void _setupPlayerListeners() {
    final player = _player;
    if (player == null) return;

    _subscriptions.add(
      player.onPlayerStateChanged.listen(
        (state) {
          final playing = state == PlayerState.playing;
          if (_isPlaying != playing) {
            _isPlaying = playing;
            _safeNotify();
          }
        },
        onError: (Object error) {
          _setError('Помилка відтворення: $error');
        },
      ),
    );

    _subscriptions.add(
      player.onPositionChanged.listen((pos) {
        _position = pos;
        _safeNotify();
      }),
    );

    _subscriptions.add(
      player.onDurationChanged.listen((dur) {
        if (dur > Duration.zero) {
          _duration = dur;
          _safeNotify();
        }
      }),
    );

    _subscriptions.add(
      player.onPlayerComplete.listen((_) {
        _handleTrackCompleted();
      }),
    );
  }

  Future<void> _handleTrackCompleted() async {
    if (_repeatMode == RepeatMode.one) {
      await seek(Duration.zero);
      await _resumeBackend();
      return;
    }
    if (_tracks.isEmpty) return;
    if (_currentIndex == _tracks.length - 1 &&
        _repeatMode == RepeatMode.off &&
        !_shuffleEnabled) {
      _isPlaying = false;
      _position = Duration.zero;
      _safeNotify();
      return;
    }
    await nextTrack(autoPlay: true);
  }

  void toggleTheme() {
    _isDarkTheme = !_isDarkTheme;
    themeModeNotifier.value = themeMode;
    _prefs?.setBool(_kPrefThemeDark, _isDarkTheme);
    _safeNotify();
  }

  void setVisualizerMode(VisualizerMode mode) {
    if (_visualizerMode == mode) return;
    _visualizerMode = mode;
    _prefs?.setString(_kPrefVisualizerMode, mode.id);
    _safeNotify();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _safeNotify();
  }

  void setFilter(LibraryFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    _safeNotify();
  }

  void resetFilters() {
    _searchQuery = '';
    _filter = LibraryFilter.all;
    _safeNotify();
  }

  void toggleFavorite(String trackId) {
    if (_favorites.contains(trackId)) {
      _favorites.remove(trackId);
    } else {
      _favorites.add(trackId);
    }
    _prefs?.setStringList(_kPrefFavorites, _favorites.toList());
    _safeNotify();
  }

  void toggleShuffle() {
    _shuffleEnabled = !_shuffleEnabled;
    _safeNotify();
  }

  void cycleRepeatMode() {
    _repeatMode = _repeatMode.next();
    _safeNotify();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _safeNotify();
  }

  void clearStatus() {
    if (_statusMessage == null) return;
    _statusMessage = null;
    _safeNotify();
  }

  Future<void> setVolume(double value) async {
    final next = value.clamp(0.0, 1.0);
    _volume = next;
    if (next > 0.02) {
      _volumeBeforeMute = next;
    }
    _prefs?.setDouble(_kPrefVolume, next);
    if (enableAudioBackend && _player != null) {
      try {
        await _player!.setVolume(next);
      } catch (_) {}
    }
    _safeNotify();
  }

  Future<void> toggleMute() async {
    if (isMuted) {
      await setVolume(_volumeBeforeMute > 0.05 ? _volumeBeforeMute : 0.75);
    } else {
      _volumeBeforeMute = _volume;
      await setVolume(0.0);
    }
  }

  void setTimbre(TimbreType timbre) {
    if (_timbre == timbre) return;
    _timbre = timbre;
    _prefs?.setString(_kPrefTimbre, timbre.id);
    _safeNotify();
    if (currentTrack.isBuiltin) {
      _scheduleResynth(immediate: true);
    }
  }

  void updateEq({
    double? lowDb,
    double? midDb,
    double? highDb,
    double? reverbMix,
    String? presetId,
  }) {
    _eq = _eq.copyWith(
      lowDb: lowDb,
      midDb: midDb,
      highDb: highDb,
      reverbMix: reverbMix,
      presetId: presetId,
    );
    _saveEqPrefs();
    _safeNotify();
    if (currentTrack.isBuiltin) {
      _scheduleResynth(immediate: false);
    }
  }

  void applyEqPreset(EqPreset preset) {
    _eq = _eq.applyPreset(preset);
    _saveEqPrefs();
    _safeNotify();
    if (currentTrack.isBuiltin) {
      _scheduleResynth(immediate: true);
    }
  }

  void resetEq() {
    _eq = const EqSettings(
      lowDb: 0.0,
      midDb: 0.0,
      highDb: 0.0,
      reverbMix: 0.25,
      presetId: 'flat',
    );
    _saveEqPrefs();
    _safeNotify();
    if (currentTrack.isBuiltin) {
      _scheduleResynth(immediate: true);
    }
  }

  void _saveEqPrefs() {
    _prefs?.setDouble(_kPrefLowDb, _eq.lowDb);
    _prefs?.setDouble(_kPrefMidDb, _eq.midDb);
    _prefs?.setDouble(_kPrefHighDb, _eq.highDb);
    _prefs?.setDouble(_kPrefReverb, _eq.reverbMix);
  }

  void _scheduleResynth({required bool immediate}) {
    _eqDebounceTimer?.cancel();
    if (!enableAudioBackend && _currentSynth == null) {
      return;
    }
    if (immediate) {
      unawaited(_prepareAndPlayCurrent(autoPlay: _isPlaying, preservePosition: true));
      return;
    }
    // Debounce 280 мс, щоб не запускати Isolate.run на кожен піксель слайдера
    _eqDebounceTimer = Timer(const Duration(milliseconds: 280), () {
      unawaited(_prepareAndPlayCurrent(autoPlay: _isPlaying, preservePosition: true));
    });
  }

  Future<void> selectTrackById(String trackId, {bool autoPlay = true}) async {
    final idx = _tracks.indexWhere((t) => t.id == trackId);
    if (idx < 0) return;
    await selectTrack(idx, autoPlay: autoPlay);
  }

  Future<void> selectTrack(int index, {bool autoPlay = true}) async {
    if (index < 0 || index >= _tracks.length) return;
    _currentIndex = index;
    _position = Duration.zero;
    _duration = currentTrack.duration;
    _errorMessage = null;
    _safeNotify();

    await _prepareAndPlayCurrent(autoPlay: autoPlay, preservePosition: false);
  }

  Future<void> togglePlayPause() async {
    if (_tracks.isEmpty) return;
    _errorMessage = null;

    if (!enableAudioBackend) {
      _isPlaying = !_isPlaying;
      _safeNotify();
      return;
    }

    if (_isPlaying) {
      await _pauseBackend();
      return;
    }

    // Якщо звук ще не завантажено або змінився трек — готуємо джерело
    if (_player?.source == null || (currentTrack.isBuiltin && _currentSynth == null)) {
      await _prepareAndPlayCurrent(autoPlay: true, preservePosition: true);
    } else {
      await _resumeBackend();
    }
  }

  Future<void> previousTrack() async {
    if (_tracks.isEmpty) return;
    if (_position.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    final nextIdx = (_currentIndex - 1 + _tracks.length) % _tracks.length;
    await selectTrack(nextIdx, autoPlay: _isPlaying);
  }

  Future<void> nextTrack({bool autoPlay = true}) async {
    if (_tracks.isEmpty) return;
    int nextIdx;
    if (_shuffleEnabled && _tracks.length > 1) {
      do {
        nextIdx = _rng.nextInt(_tracks.length);
      } while (nextIdx == _currentIndex);
    } else {
      nextIdx = (_currentIndex + 1) % _tracks.length;
    }
    await selectTrack(nextIdx, autoPlay: autoPlay);
  }

  Future<void> seek(Duration position) async {
    final maxMs = _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 0;
    final clamped = Duration(milliseconds: position.inMilliseconds.clamp(0, maxMs));
    _position = clamped;
    _safeNotify();

    if (enableAudioBackend && _player != null && _player!.source != null) {
      try {
        await _player!.seek(clamped);
      } catch (e) {
        _setError('Не вдалося перемотати трек: $e');
      }
    }
  }

  Future<void> seekRelative(Duration delta) async {
    await seek(_position + delta);
  }

  Future<void> _pauseBackend() async {
    try {
      await _player?.pause();
      _isPlaying = false;
      _safeNotify();
    } catch (e) {
      _setError('Не вдалося поставити на паузу: $e');
    }
  }

  Future<void> _resumeBackend() async {
    try {
      await _player?.resume();
      _isPlaying = true;
      _safeNotify();
    } catch (e) {
      _setError('Не вдалося продовжити відтворення: $e');
    }
  }

  Future<SynthResult> _getOrSynthesize(KobzarTrack track) async {
    final melodyId = track.melodyId ?? track.id;
    final req = SynthRequest(
      melodyId: melodyId,
      timbre: _timbre,
      lowDb: _eq.lowDb,
      midDb: _eq.midDb,
      highDb: _eq.highDb,
      reverbMix: _eq.reverbMix,
    );
    final cached = _synthCache[req.cacheKey];
    if (cached != null) {
      return cached;
    }
    final result = await Isolate.run(() => synthesizeMelody(req));
    // Обмежуємо кеш, щоб не тримати зайву пам'ять
    if (_synthCache.length >= 12) {
      _synthCache.remove(_synthCache.keys.first);
    }
    _synthCache[req.cacheKey] = result;
    return result;
  }

  Future<void> _prepareAndPlayCurrent({
    required bool autoPlay,
    required bool preservePosition,
  }) async {
    if (_disposed || _tracks.isEmpty) return;
    final track = currentTrack;
    final gen = ++_synthGeneration;
    final savedPos = preservePosition ? _position : Duration.zero;
    bool isStale() => _disposed || gen != _synthGeneration;

    if (!track.isBuiltin) {
      _currentSynth = null;
      _isSynthesizing = false;
      _safeNotify();

      final path = track.filePath;
      if (path == null || !await File(path).exists()) {
        if (isStale()) return;
        _setError('Файл «${track.title}» не знайдено або його переміщено.');
        _isPlaying = false;
        _safeNotify();
        return;
      }
      if (isStale()) return;
      if (!enableAudioBackend || _player == null) {
        _isPlaying = autoPlay;
        _safeNotify();
        return;
      }
      try {
        final previousTemp = _activeTempWavPath;
        await _player!.stop();
        if (isStale()) return;
        _activeTempWavPath = null;
        if (previousTemp != null) {
          unawaited(_deleteTempFileQuietly(previousTemp));
        }

        await _player!.setVolume(_volume);
        if (isStale()) return;

        if (autoPlay) {
          await _player!.play(DeviceFileSource(path));
          if (isStale()) return;
          _isPlaying = true;
        } else {
          await _player!.setSource(DeviceFileSource(path));
          if (isStale()) return;
          _isPlaying = false;
        }
        _safeNotify();
      } catch (e) {
        if (isStale()) return;
        _isPlaying = false;
        _setError(
          'Не вдалося відкрити «${track.title}»: непідтримуваний формат або помилка кодека.',
        );
      }
      return;
    }

    // Вбудована мелодія: синтез через Isolate.run у 16-bit 44.1 kHz stereo WAV
    _isSynthesizing = true;
    _safeNotify();

    String? writtenWavPath;
    try {
      final result = await _getOrSynthesize(track);
      if (isStale()) {
        return;
      }

      _currentSynth = result;
      _duration = result.duration;
      final trackIdx = _tracks.indexWhere((t) => t.id == track.id);
      if (trackIdx >= 0) {
        _tracks[trackIdx] = _tracks[trackIdx].copyWith(duration: result.duration);
      }
      _isSynthesizing = false;
      _safeNotify();

      if (!enableAudioBackend || _player == null) {
        _isPlaying = autoPlay;
        _safeNotify();
        return;
      }

      // Запис тимчасового WAV-файлу забезпечує стабільне відтворення на Linux GStreamer і Android
      final tempDir = await getTemporaryDirectory();
      if (isStale()) {
        return;
      }
      final wavPath =
          '${tempDir.path}/kobzar_${track.id}_${_timbre.id}_${gen}_${DateTime.now().millisecondsSinceEpoch}.wav';
      final file = File(wavPath);
      await file.writeAsBytes(result.wavBytes, flush: true);
      writtenWavPath = wavPath;
      _ownedTempWavPaths.add(wavPath);

      if (isStale()) {
        unawaited(_deleteTempFileQuietly(wavPath));
        return;
      }

      final previousTemp = _activeTempWavPath;
      await _player!.stop();
      if (isStale()) {
        unawaited(_deleteTempFileQuietly(wavPath));
        return;
      }

      await _player!.setVolume(_volume);
      if (isStale()) {
        unawaited(_deleteTempFileQuietly(wavPath));
        return;
      }

      _activeTempWavPath = wavPath;
      if (previousTemp != null && previousTemp != wavPath) {
        unawaited(_deleteTempFileQuietly(previousTemp));
      }

      if (autoPlay) {
        await _player!.play(
          DeviceFileSource(wavPath),
          position: preservePosition && savedPos < result.duration ? savedPos : null,
        );
        if (isStale()) return;
        _isPlaying = true;
      } else {
        await _player!.setSource(DeviceFileSource(wavPath));
        if (isStale()) return;
        if (preservePosition && savedPos < result.duration && savedPos > Duration.zero) {
          await _player!.seek(savedPos);
          if (isStale()) return;
        }
        _isPlaying = false;
      }
      _safeNotify();
    } catch (e) {
      if (writtenWavPath != null && writtenWavPath != _activeTempWavPath) {
        unawaited(_deleteTempFileQuietly(writtenWavPath));
      }
      if (isStale()) return;
      _isSynthesizing = false;
      _isPlaying = false;
      _setError('Не вдалося підготувати звук для «${track.title}»: $e');
    }
  }

  /// Імпорт локальних аудіофайлів (`MP3`, `WAV`, `OGG`, `FLAC`, `M4A`).
  Future<void> importLocalFiles() async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Оберіть аудіофайли',
        type: FileType.custom,
        allowedExtensions: const <String>['mp3', 'wav', 'ogg', 'flac', 'm4a'],
      );
      if (files.isEmpty) {
        return;
      }

      var added = 0;
      String? lastAddedId;
      for (final file in files) {
        final path = file.path;
        if (path == null || path.isEmpty) continue;
        final existing = _tracks.any((t) => t.filePath == path);
        if (existing) continue;

        final ext = (file.extension ?? 'audio').toUpperCase();
        final cleanTitle = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
        final id = 'local_${path.hashCode}';
        _tracks.add(
          KobzarTrack(
            id: id,
            title: cleanTitle,
            artist: 'Локальний файл',
            album: 'Імпортовано з пристрою',
            duration: Duration.zero,
            isBuiltin: false,
            formatLabel: '$ext · Локальний файл',
            filePath: path,
            description: path,
          ),
        );
        added++;
        lastAddedId = id;
      }

      if (added > 0) {
        _setStatus(
          added == 1
              ? 'Додано 1 локальний файл до списку.'
              : 'Додано локальних файлів: $added.',
        );
        if (lastAddedId != null) {
          await selectTrackById(lastAddedId, autoPlay: true);
        }
      } else {
        _setStatus('Обрані файли вже є у списку.');
      }
      _safeNotify();
    } catch (e) {
      _setError('Не вдалося імпортувати файли: $e');
    }
  }

  /// Видаляє локально доданий файл із плейлиста.
  void removeLocalTrack(String trackId) {
    final idx = _tracks.indexWhere((t) => t.id == trackId && !t.isBuiltin);
    if (idx < 0) return;

    final removingCurrent = idx == _currentIndex;
    _tracks.removeAt(idx);
    _favorites.remove(trackId);
    _prefs?.setStringList(_kPrefFavorites, _favorites.toList());

    if (_tracks.isEmpty) return;
    if (idx < _currentIndex) {
      _currentIndex--;
    } else if (removingCurrent) {
      _currentIndex = _currentIndex.clamp(0, _tracks.length - 1);
      _position = Duration.zero;
      _duration = currentTrack.duration;
      _isPlaying = false;
      unawaited(_prepareAndPlayCurrent(autoPlay: false, preservePosition: false));
    }
    _safeNotify();
  }

  /// Реальний експорт поточного треку у файл `.WAV` (44.1 kHz · 16-bit · Stereo).
  Future<void> exportCurrentTrackWav() async {
    final track = currentTrack;
    if (!track.isBuiltin) {
      _setError('Експорт WAV доступний для вбудованих синтезованих мелодій.');
      return;
    }
    if (_isExporting) return;

    final timbreSnapshot = _timbre;
    _isExporting = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final result = await _getOrSynthesize(track);
      final safeName = track.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final fileName = 'kobzar_${safeName}_${timbreSnapshot.id}.wav';

      Uri? savedUri;
      try {
        savedUri = await FilePicker.saveFile(
          fileName: fileName,
          bytes: result.wavBytes,
          mimeType: 'audio/wav',
          dialogTitle: 'Зберегти мелодію як WAV',
          linuxOptions: const LinuxOptions(saveExtensions: <String>['wav']),
          windowsOptions: const WindowsOptions(saveExtensions: <String>['wav']),
        );
      } catch (_) {
        // Fallback: на Android/iOS getDownloadsDirectory() кидає UnsupportedError
        Directory? dir;
        if (!Platform.isAndroid && !Platform.isIOS) {
          try {
            dir = await getDownloadsDirectory();
          } catch (_) {
            dir = null;
          }
        }
        dir ??= await getApplicationDocumentsDirectory();
        await dir.create(recursive: true);
        final outPath = '${dir.path}/$fileName';
        await File(outPath).writeAsBytes(result.wavBytes, flush: true);
        savedUri = Uri.file(outPath);
      }

      if (savedUri == null) {
        // Користувач скасував діалог збереження
        _isExporting = false;
        _safeNotify();
        return;
      }

      final displayPath =
          savedUri.scheme == 'file' ? savedUri.toFilePath() : savedUri.toString();
      _setStatus('Збережено WAV: $displayPath');
    } catch (e) {
      _setError('Не вдалося зберегти WAV-файл: $e');
    } finally {
      _isExporting = false;
      _safeNotify();
    }
  }

  void _setError(String message) {
    _errorMessage = message;
    _safeNotify();
  }

  void _setStatus(String message) {
    _statusMessage = message;
    _statusClearTimer?.cancel();
    _statusClearTimer = Timer(const Duration(seconds: 6), () {
      _statusMessage = null;
      _safeNotify();
    });
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _synthGeneration++;
    _eqDebounceTimer?.cancel();
    _statusClearTimer?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _player?.dispose();
    themeModeNotifier.dispose();
    final pathsToClean = <String>{
      ..._ownedTempWavPaths,
      ?_activeTempWavPath,
    };
    _activeTempWavPath = null;
    _ownedTempWavPaths.clear();
    for (final path in pathsToClean) {
      try {
        final f = File(path);
        if (f.existsSync()) {
          f.deleteSync();
        }
      } catch (_) {}
    }
    super.dispose();
  }
}
